from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Iterator

import httpx

from cloud_sync.config import CloudSyncConfig
from cloud_sync.sync_logger import SyncLogger


@dataclass(frozen=True)
class YandexNode:
    path: str  # disk:/LM2/BODY/file.mp4
    name: str
    type: str  # file | dir
    size: int

    @property
    def relative_from_disk(self) -> str:
        """disk:/LM2/a/b → LM2/a/b"""
        p = self.path
        if p.startswith("disk:/"):
            p = p[len("disk:/") :]
        return p.strip("/")


class YandexClient:
    def __init__(self, config: CloudSyncConfig, log: SyncLogger) -> None:
        self._cfg = config
        self._log = log
        self._client = httpx.Client(
            timeout=httpx.Timeout(
                config.request_timeout_sec,
                connect=30.0,
            ),
            headers={
                "Authorization": f"OAuth {config.yandex_token}",
                "Accept": "application/json",
            },
            follow_redirects=True,
        )

    def close(self) -> None:
        self._client.close()

    def list_children(self, disk_path: str) -> list[YandexNode]:
        """Плоский листинг одной папки с пагинацией."""
        items: list[YandexNode] = []
        offset = 0
        while True:
            params = {
                "path": disk_path,
                "limit": str(self._cfg.list_limit),
                "offset": str(offset),
            }
            url = f"{self._cfg.yandex_api_base}/resources"
            response = self._client.get(url, params=params)
            if response.status_code == 404:
                self._log.warning(f"Yandex path not found: {disk_path}")
                return []
            response.raise_for_status()
            data = response.json()
            embedded = data.get("_embedded") or {}
            batch = embedded.get("items") or []
            total = int(embedded.get("total") or 0)
            for raw in batch:
                if not isinstance(raw, dict):
                    continue
                items.append(
                    YandexNode(
                        path=str(raw.get("path") or ""),
                        name=str(raw.get("name") or ""),
                        type=str(raw.get("type") or "file"),
                        size=int(raw.get("size") or 0),
                    )
                )
            offset += len(batch)
            if not batch or offset >= total:
                break
        return items

    def walk_files(self, root_folder: str) -> Iterator[YandexNode]:
        """Рекурсивный обход файлов под disk:/{root_folder}/."""
        root = f"disk:/{root_folder.strip('/')}"
        stack = [root]
        seen_dirs: set[str] = set()

        while stack:
            current = stack.pop()
            key = current.rstrip("/")
            if key in seen_dirs:
                continue
            seen_dirs.add(key)
            try:
                children = self.list_children(current)
            except Exception as exc:  # noqa: BLE001
                self._log.error(f"Yandex list failed {current}: {exc}")
                continue

            dirs = [c for c in children if c.type == "dir"]
            files = [c for c in children if c.type != "dir"]
            self._log.info(
                f"Yandex list {current}: dirs={len(dirs)} files={len(files)}"
            )
            for d in sorted(dirs, key=lambda n: n.name.lower(), reverse=True):
                stack.append(d.path if d.path.endswith("/") else f"{d.path}/")
            for f in sorted(files, key=lambda n: n.name.lower()):
                yield f

    def get_download_url(self, disk_path: str) -> str:
        url = f"{self._cfg.yandex_api_base}/resources/download"
        response = self._client.get(url, params={"path": disk_path})
        response.raise_for_status()
        href = (response.json() or {}).get("href")
        if not href:
            raise RuntimeError(f"Empty download href for {disk_path}")
        return str(href)

    def get_file_meta(self, disk_path: str) -> YandexNode | None:
        url = f"{self._cfg.yandex_api_base}/resources"
        response = self._client.get(url, params={"path": disk_path})
        if response.status_code == 404:
            return None
        response.raise_for_status()
        raw = response.json() or {}
        if str(raw.get("type") or "") == "dir":
            return None
        return YandexNode(
            path=str(raw.get("path") or disk_path),
            name=str(raw.get("name") or Path(disk_path).name),
            type=str(raw.get("type") or "file"),
            size=int(raw.get("size") or 0),
        )

    def download_to_file(self, disk_path: str, dest: Path, expected_size: int) -> int:
        """Скачивает файл целиком на диск, возвращает фактический размер."""
        href = self.get_download_url(disk_path)
        dest.parent.mkdir(parents=True, exist_ok=True)
        tmp = dest.with_suffix(dest.suffix + ".part")
        if tmp.exists():
            tmp.unlink()

        written = 0
        with httpx.Client(
            timeout=httpx.Timeout(self._cfg.download_timeout_sec, connect=60.0),
            follow_redirects=True,
        ) as dl:
            with dl.stream("GET", href) as response:
                if response.status_code >= 400:
                    body = response.read()
                    raise RuntimeError(
                        f"Yandex download HTTP {response.status_code}: "
                        f"{body[:300]!r}"
                    )
                with tmp.open("wb") as out:
                    for chunk in response.iter_bytes(chunk_size=1024 * 512):
                        if not chunk:
                            continue
                        out.write(chunk)
                        written += len(chunk)

        if expected_size > 0 and written != expected_size:
            tmp.unlink(missing_ok=True)
            raise RuntimeError(
                f"Yandex size mismatch {disk_path}: "
                f"got={written} expected={expected_size}"
            )
        tmp.replace(dest)
        return written
