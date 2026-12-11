from __future__ import annotations

import hashlib
import re
from pathlib import Path

import httpx

from cloud_sync.config import CloudSyncConfig
from cloud_sync.sync_logger import SyncLogger


class MailCloudApiClient:
    """Upload через Cloud API v2 (нужен обычный пароль аккаунта, не app-password)."""

    def __init__(self, config: CloudSyncConfig, log: SyncLogger) -> None:
        self._cfg = config
        self._log = log
        self._password = (config.mail_account_password or "").strip()
        self._client = httpx.Client(follow_redirects=True, timeout=120.0)
        self._csrf: str | None = None
        self._upload_url: str | None = None

    @property
    def available(self) -> bool:
        return bool(self._password)

    def close(self) -> None:
        self._client.close()

    def ensure_session(self) -> None:
        if self._csrf:
            return
        if not self._password:
            raise RuntimeError("MAIL_CLOUD_PASSWORD не задан")
        email = self._cfg.mail_email
        r = self._client.post(
            "https://auth.mail.ru/cgi-bin/auth",
            data={"Login": email, "Password": self._password, "Domain": "mail.ru"},
        )
        if r.status_code >= 400:
            raise RuntimeError(f"Mail auth HTTP {r.status_code}")
        # csrf
        csrf = self._client.get("https://cloud.mail.ru/api/v2/tokens/csrf")
        if csrf.status_code != 200:
            raise RuntimeError(f"csrf HTTP {csrf.status_code}: {csrf.text[:200]}")
        body = csrf.json() or {}
        token = (body.get("body") or {}).get("token") if isinstance(body.get("body"), dict) else None
        token = token or body.get("token")
        if not token:
            # иногда token прямо в html страницы
            page = self._client.get("https://cloud.mail.ru/")
            m = re.search(r'"csrf"|"token"\s*:\s*"([^"]+)"', page.text)
            if not m:
                raise RuntimeError(f"csrf token missing: {csrf.text[:200]}")
            token = m.group(1)
        self._csrf = str(token)
        disp = self._client.get(
            "https://cloud.mail.ru/api/v2/dispatcher",
            params={"token": self._csrf},
        )
        disp.raise_for_status()
        dbody = (disp.json() or {}).get("body") or {}
        uploaders = dbody.get("upload") or []
        if not uploaders:
            raise RuntimeError(f"No uploaders in dispatcher: {disp.text[:300]}")
        self._upload_url = uploaders[0].get("url")
        if not self._upload_url:
            raise RuntimeError("Empty uploader url")
        self._log.info(f"Mail Cloud API session ok, uploader={self._upload_url}")

    def upload_file(self, relative_path: str, local_file: Path) -> None:
        self.ensure_session()
        assert self._upload_url and self._csrf
        size = local_file.stat().st_size
        # Mail hash: sha1 of file (rclone uses special hash; API upload returns hash)
        with local_file.open("rb") as fh:
            put = self._client.put(
                self._upload_url,
                content=fh,
                headers={"Content-Type": "application/octet-stream"},
                timeout=httpx.Timeout(self._cfg.upload_timeout_sec, connect=60.0),
            )
        if put.status_code >= 400:
            raise RuntimeError(
                f"Cloud API PUT failed: HTTP {put.status_code} {put.text[:200]!r}"
            )
        file_hash = put.text.strip().strip('"')
        if not file_hash or len(file_hash) < 20:
            # fallback local sha1 — иногда API ждёт его
            file_hash = hashlib.sha1(local_file.read_bytes()).hexdigest()
        home = "/" + relative_path.strip("/")
        add = self._client.post(
            "https://cloud.mail.ru/api/v2/file/add",
            data={
                "home": home,
                "hash": file_hash,
                "size": str(size),
                "conflict": "strict",
                "token": self._csrf,
            },
        )
        if add.status_code >= 400 or (add.json() or {}).get("status") not in (None, 200):
            status = (add.json() or {}).get("status")
            if status != 200:
                raise RuntimeError(
                    f"Cloud API file/add failed: HTTP {add.status_code} "
                    f"status={status} {add.text[:300]!r}"
                )
        self._log.info(f"Cloud API uploaded {home}")
