from __future__ import annotations

import base64
import subprocess
import time
from pathlib import Path
from typing import BinaryIO, Iterator
from urllib.parse import quote

import httpx

from cloud_sync.config import CloudSyncConfig
from cloud_sync.sync_logger import SyncLogger

_PROPFIND_BODY = (
    '<?xml version="1.0" encoding="utf-8"?>'
    '<d:propfind xmlns:d="DAV:">'
    "<d:prop>"
    "<d:displayname/>"
    "<d:resourcetype/>"
    "<d:getcontentlength/>"
    "</d:prop>"
    "</d:propfind>"
)


class MailWebDavClient:
    def __init__(self, config: CloudSyncConfig, log: SyncLogger) -> None:
        self._cfg = config
        self._log = log
        raw = f"{config.mail_email}:{config.mail_app_password}".encode("utf-8")
        token = base64.b64encode(raw).decode("ascii")
        self._auth = f"Basic {token}"
        self._email = config.mail_email
        self._password = config.mail_app_password
        self._base = config.mail_webdav_base.rstrip("/")
        self._client = httpx.Client(
            base_url=self._base,
            timeout=httpx.Timeout(
                config.upload_timeout_sec,
                connect=60.0,
                write=config.upload_timeout_sec,
                read=config.upload_timeout_sec,
            ),
            headers={
                "Authorization": self._auth,
                "Connection": "close",
            },
            follow_redirects=True,
            http2=False,
        )
        self._ensured_dirs: set[str] = set()

    def close(self) -> None:
        self._client.close()

    @staticmethod
    def _encode_path(path: str) -> str:
        parts = [p for p in path.strip("/").split("/") if p]
        return "/" + "/".join(quote(p, safe="") for p in parts)

    def exists_with_size(self, relative_path: str, expected_size: int) -> bool:
        size = self.get_size(relative_path)
        return size is not None and size == int(expected_size)

    def get_size(self, relative_path: str) -> int | None:
        encoded = self._encode_path(relative_path)
        try:
            response = self._client.request(
                "PROPFIND",
                encoded,
                headers={
                    "Depth": "0",
                    "Content-Type": "application/xml; charset=utf-8",
                },
                content=_PROPFIND_BODY,
            )
        except Exception as exc:  # noqa: BLE001
            self._log.warning(f"Mail PROPFIND failed {relative_path}: {exc}")
            return None

        if response.status_code == 404:
            return None
        if response.status_code not in (200, 207):
            return None

        text = response.text.lower()
        marker = "getcontentlength"
        idx = text.find(marker)
        if idx < 0:
            return None
        start = text.find(">", idx)
        end = text.find("<", start + 1)
        if start < 0 or end < 0:
            return None
        try:
            return int(text[start + 1 : end].strip())
        except ValueError:
            return None

    def delete(self, relative_path: str) -> None:
        encoded = self._encode_path(relative_path)
        try:
            response = self._client.delete(encoded)
            if response.status_code not in (200, 204, 404):
                self._log.warning(
                    f"Mail DELETE {relative_path}: HTTP {response.status_code}"
                )
        except Exception as exc:  # noqa: BLE001
            self._log.warning(f"Mail DELETE failed {relative_path}: {exc}")

    def move(self, src: str, dst: str) -> None:
        src_enc = self._encode_path(src)
        dst_enc = self._encode_path(dst)
        destination = f"{self._base}{dst_enc}"
        response = self._client.request(
            "MOVE",
            src_enc,
            headers={
                "Destination": destination,
                "Overwrite": "T",
            },
        )
        if response.status_code not in (201, 204, 200):
            raise RuntimeError(
                f"MOVE failed {src} → {dst}: "
                f"HTTP {response.status_code} {response.text[:200]!r}"
            )

    def ensure_dir(self, relative_dir: str) -> None:
        parts = [p for p in relative_dir.strip("/").split("/") if p]
        current = ""
        for part in parts:
            current = f"{current}/{part}" if current else part
            if current in self._ensured_dirs:
                continue
            encoded = self._encode_path(current)
            url = encoded if encoded.endswith("/") else f"{encoded}/"
            response = self._client.request("MKCOL", url)
            if response.status_code in (200, 201, 405, 409, 301, 302):
                self._ensured_dirs.add(current)
                continue
            check = self._client.request(
                "PROPFIND",
                url,
                headers={
                    "Depth": "0",
                    "Content-Type": "application/xml; charset=utf-8",
                },
                content=_PROPFIND_BODY,
            )
            if check.status_code in (200, 207):
                self._ensured_dirs.add(current)
                continue
            raise RuntimeError(
                f"MKCOL failed for /{current}: "
                f"HTTP {response.status_code} {response.text[:200]!r}"
            )

    def upload_file(self, relative_path: str, local_file: Path) -> None:
        size = int(local_file.stat().st_size)
        parent = "/".join(relative_path.strip("/").split("/")[:-1])
        if parent:
            self.ensure_dir(parent)

        existing = self.get_size(relative_path)
        if existing is not None and existing != size:
            self._log.warning(
                f"Mail mismatch {relative_path}: {existing}!={size}, delete"
            )
            self.delete(relative_path)
            time.sleep(1.0)

        # 1) прямой PUT через httpx
        try:
            self._put_httpx(relative_path, local_file, size)
            self._verify_size(relative_path, size)
            return
        except Exception as exc:  # noqa: BLE001
            self._log.warning(f"httpx PUT failed, try curl: {exc}")

        # 2) curl HTTP/1.1 — часто стабильнее на больших файлах
        try:
            self._put_curl(relative_path, local_file)
            self._verify_size(relative_path, size)
            return
        except Exception as exc:  # noqa: BLE001
            self._log.warning(f"curl PUT failed, try temp+MOVE: {exc}")

        # 3) заливаем во временное имя, потом MOVE
        tmp_name = relative_path + ".__uploading"
        self.delete(tmp_name)
        self._put_curl(tmp_name, local_file)
        self._verify_size(tmp_name, size)
        self.delete(relative_path)
        self.move(tmp_name, relative_path)
        self._verify_size(relative_path, size)

    def _verify_size(self, relative_path: str, size: int) -> None:
        time.sleep(0.8)
        got = self.get_size(relative_path)
        if got is None:
            raise RuntimeError(f"After upload missing: {relative_path}")
        if got != size:
            self.delete(relative_path)
            raise RuntimeError(
                f"Size mismatch {relative_path}: got={got} expected={size}"
            )

    def _put_httpx(self, relative_path: str, local_file: Path, size: int) -> None:
        encoded = self._encode_path(relative_path)
        headers = {
            "Content-Type": "application/octet-stream",
            "Content-Length": str(size),
            "Expect": "",
        }
        with local_file.open("rb") as fh:
            response = self._client.put(encoded, headers=headers, content=fh)
        if response.status_code not in (200, 201, 204):
            raise RuntimeError(
                f"PUT failed {relative_path}: "
                f"HTTP {response.status_code} {response.text[:300]!r}"
            )

    def _put_curl(self, relative_path: str, local_file: Path) -> None:
        encoded = self._encode_path(relative_path)
        url = f"{self._base}{encoded}"
        cmd = [
            "curl",
            "-sS",
            "--http1.1",
            "--fail-with-body",
            "-u",
            f"{self._email}:{self._password}",
            "-T",
            str(local_file),
            "-H",
            "Content-Type: application/octet-stream",
            "-H",
            "Expect:",
            "-o",
            "/tmp/mail_put_body.txt",
            "-w",
            "%{http_code}",
            "--connect-timeout",
            "60",
            "--max-time",
            str(int(self._cfg.upload_timeout_sec)),
            url,
        ]
        proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
        code_txt = (proc.stdout or "").strip()
        try:
            code = int(code_txt)
        except ValueError:
            raise RuntimeError(
                f"curl PUT bad status {code_txt!r} stderr={proc.stderr[:300]!r}"
            ) from None
        if code not in (200, 201, 204):
            body = ""
            try:
                body = Path("/tmp/mail_put_body.txt").read_text(errors="ignore")[:300]
            except OSError:
                body = ""
            raise RuntimeError(
                f"curl PUT failed {relative_path}: HTTP {code} {body!r}"
            )

    def upload_stream(
        self,
        relative_path: str,
        size: int,
        stream: Iterator[bytes] | BinaryIO,
    ) -> None:
        parent = "/".join(relative_path.strip("/").split("/")[:-1])
        if parent:
            self.ensure_dir(parent)
        encoded = self._encode_path(relative_path)
        headers = {
            "Content-Type": "application/octet-stream",
            "Content-Length": str(int(size)),
            "Expect": "",
        }
        response = self._client.put(encoded, headers=headers, content=stream)
        if response.status_code not in (200, 201, 204):
            raise RuntimeError(
                f"PUT failed {relative_path}: "
                f"HTTP {response.status_code} {response.text[:300]!r}"
            )
