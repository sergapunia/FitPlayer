from __future__ import annotations

import hashlib
import time
from dataclasses import dataclass, field
from pathlib import Path

from cloud_sync.config import CloudSyncConfig
from cloud_sync.mail_cloud_api import MailCloudApiClient
from cloud_sync.mail_webdav_client import MailWebDavClient
from cloud_sync.path_sanitize import sanitize_mail_path
from cloud_sync.state_store import StateStore
from cloud_sync.sync_logger import SyncLogger
from cloud_sync.yandex_client import YandexClient, YandexNode


@dataclass
class SyncStats:
    scanned: int = 0
    skipped_state: int = 0
    skipped_mail: int = 0
    uploaded: int = 0
    failed: int = 0
    bytes_uploaded: int = 0
    errors: list[str] = field(default_factory=list)


class SyncService:
    """Зеркалирует disk:/LM1|LM2 → Mail WebDAV /LM|/LM2."""

    def __init__(
        self,
        config: CloudSyncConfig,
        log: SyncLogger,
        yandex: YandexClient,
        mail: MailWebDavClient,
        state: StateStore,
    ) -> None:
        self._cfg = config
        self._log = log
        self._yandex = yandex
        self._mail = mail
        self._mail_api = MailCloudApiClient(config, log)
        self._state = state
        self.stats = SyncStats()
        self._cfg.temp_dir.mkdir(parents=True, exist_ok=True)

    def run(self) -> SyncStats:
        if self._cfg.retry_failed_only:
            return self.run_retry_failed()

        self._log.section("START Yandex → Mail sync")
        self._log.info(f"roots={self._cfg.roots} dry_run={self._cfg.dry_run}")
        self._log.info(
            f"state completed={self._state.completed_count()} "
            f"failed_cached={len(self._state.failed_items())}"
        )
        self._log.set_status("running", detail=f"roots={','.join(self._cfg.roots)}")

        for root in self._cfg.roots:
            self._log.section(f"ROOT {root}")
            self._log.set_status("running", detail=f"root={root}")
            self._sync_root(root)

        return self._finish()

    def run_retry_failed(self) -> SyncStats:
        failed_paths = self._state.take_failed_paths()
        self._log.section("RETRY FAILED ONLY")
        self._log.info(f"failed_to_retry={len(failed_paths)}")
        self._log.info(
            f"mail_cloud_api={'yes' if self._mail_api.available else 'no (set MAIL_CLOUD_PASSWORD)'}"
        )
        self._log.set_status("retry_failed", detail=f"count={len(failed_paths)}")

        prepared: list[tuple[int, str, YandexNode]] = []
        for mail_path in failed_paths:
            yandex_rel = self._yandex_relative_from_mail(mail_path)
            disk_path = f"disk:/{yandex_rel}"
            try:
                node = self._yandex.get_file_meta(disk_path)
            except Exception as exc:  # noqa: BLE001
                self.stats.scanned += 1
                self._fail(mail_path, f"Yandex meta failed: {exc}")
                continue
            if node is None:
                self.stats.scanned += 1
                self._fail(mail_path, f"Yandex file missing: {disk_path}")
                continue
            prepared.append((int(node.size), mail_path, node))

        # Сначала мелкие — успевают до nginx timeout WebDAV.
        prepared.sort(key=lambda x: x[0])
        self._log.info(
            f"retry_order sizes: "
            f"min={prepared[0][0] if prepared else 0} "
            f"max={prepared[-1][0] if prepared else 0}"
        )

        for size, mail_path, node in prepared:
            self.stats.scanned += 1
            self._sync_file(node, mail_path)

        return self._finish()

    def _finish(self) -> SyncStats:
        self._write_summary()
        state = "done_with_errors" if self.stats.failed else "done"
        self._log.set_status(
            state,
            detail=(
                f"scanned={self.stats.scanned} uploaded={self.stats.uploaded} "
                f"failed={self.stats.failed}"
            ),
        )
        return self.stats

    def _yandex_relative_from_mail(self, mail_relative: str) -> str:
        """Mail LM/... → Yandex LM1/... ; LM2 остаётся LM2."""
        parts = mail_relative.strip("/").split("/", 1)
        root = parts[0]
        rest = parts[1] if len(parts) > 1 else ""
        inv = {v: k for k, v in self._cfg.root_mail_map.items()}
        yandex_root = inv.get(root, root)
        return f"{yandex_root}/{rest}" if rest else yandex_root

    def _mail_relative(self, yandex_relative: str, yandex_root: str) -> str:
        mail_root = self._cfg.root_mail_map.get(yandex_root, yandex_root)
        if yandex_relative == yandex_root:
            return mail_root
        prefix = f"{yandex_root}/"
        if yandex_relative.startswith(prefix):
            return f"{mail_root}/{yandex_relative[len(prefix):]}"
        return yandex_relative

    def _sync_root(self, root: str) -> None:
        mail_root = self._cfg.root_mail_map.get(root, root)
        self._log.info(f"map Yandex /{root} → Mail /{mail_root}")
        try:
            if not self._cfg.dry_run:
                self._mail.ensure_dir(sanitize_mail_path(mail_root))
        except Exception as exc:  # noqa: BLE001
            self._log.error(f"Не удалось создать корень Mail /{mail_root}: {exc}")
            self.stats.failed += 1
            self.stats.errors.append(f"root {mail_root}: {exc}")
            return

        for node in self._yandex.walk_files(root):
            self.stats.scanned += 1
            yandex_relative = node.relative_from_disk
            if not yandex_relative.startswith(f"{root}/") and yandex_relative != root:
                self._log.warning(f"Skip out-of-root path: {yandex_relative}")
                continue
            mail_relative = self._mail_relative(yandex_relative, root)
            self._sync_file(node, mail_relative)

    def _sync_file(self, node: YandexNode, relative: str) -> None:
        size = int(node.size)
        mail_path = sanitize_mail_path(relative)
        if mail_path != relative:
            self._log.warning(f"Sanitize path: {relative!r} → {mail_path!r}")
            # Старый ключ failed с «грязным» путём больше не актуален.
            self._state.clear_failed(relative)

        label = f"{mail_path} ({size} bytes)"

        if self._state.is_completed(mail_path, size):
            self.stats.skipped_state += 1
            if self.stats.scanned % 50 == 0:
                self._log.info(f"SKIP state: {label}")
            return

        try:
            if self._mail.exists_with_size(mail_path, size):
                self._state.mark_completed(mail_path, size)
                self.stats.skipped_mail += 1
                self._log.info(f"SKIP mail exists: {label}")
                return
        except Exception as exc:  # noqa: BLE001
            self._log.warning(f"Mail exists check failed {mail_path}: {exc}")

        if self._cfg.dry_run:
            self._log.info(f"DRY-RUN would upload: {label}")
            return

        ok = False
        last_error = ""
        local_tmp = self._temp_path_for(mail_path)
        keep_temp = size >= self._cfg.temp_upload_min_bytes or self._cfg.retry_failed_only
        try:
            for attempt in range(1, self._cfg.max_retries + 1):
                try:
                    self._log.info(
                        f"UPLOAD attempt {attempt}/{self._cfg.max_retries}: {label}"
                    )
                    self._log.set_status(
                        "uploading",
                        detail=f"attempt={attempt} file={mail_path} size={size}",
                    )
                    self._transfer(
                        node.path,
                        mail_path,
                        size,
                        local_tmp=local_tmp if keep_temp else None,
                    )
                    self._state.mark_completed(mail_path, size)
                    self.stats.uploaded += 1
                    self.stats.bytes_uploaded += size
                    self._log.info(f"OK uploaded: {label}")
                    ok = True
                    break
                except Exception as exc:  # noqa: BLE001
                    last_error = str(exc)
                    self._log.error(f"FAIL attempt {attempt} {mail_path}: {exc}")
                    sleep_for = self._cfg.retry_sleep_sec * attempt
                    if any(
                        code in last_error
                        for code in ("HTTP 500", "HTTP 502", "HTTP 404")
                    ):
                        sleep_for = max(sleep_for, 20.0 * attempt)
                    time.sleep(sleep_for)
        finally:
            if local_tmp.exists():
                local_tmp.unlink(missing_ok=True)
            part = local_tmp.with_suffix(local_tmp.suffix + ".part")
            if part.exists():
                part.unlink(missing_ok=True)

        if not ok:
            self._fail(mail_path, last_error)

    def _fail(self, relative: str, error: str) -> None:
        self.stats.failed += 1
        self.stats.errors.append(f"{relative}: {error}")
        self._state.mark_failed(relative, error)

    def _temp_path_for(self, mail_path: str) -> Path:
        digest = hashlib.sha1(mail_path.encode("utf-8")).hexdigest()[:16]
        suffix = Path(mail_path).suffix or ".bin"
        return self._cfg.temp_dir / f"{digest}{suffix}"

    def _transfer(
        self,
        yandex_path: str,
        mail_path: str,
        size: int,
        local_tmp: Path | None = None,
    ) -> None:
        """Крупные файлы — через temp; мелкие можно стримом."""
        use_temp = (
            local_tmp is not None
            or size >= self._cfg.temp_upload_min_bytes
            or self._cfg.retry_failed_only
        )
        if use_temp:
            self._transfer_via_temp(
                yandex_path,
                mail_path,
                size,
                local=local_tmp or self._temp_path_for(mail_path),
            )
        else:
            self._transfer_stream(yandex_path, mail_path, size)

    def _transfer_via_temp(
        self,
        yandex_path: str,
        mail_path: str,
        size: int,
        local: Path,
    ) -> None:
        # Не качаем повторно, если temp уже полный.
        if local.exists() and local.stat().st_size == size:
            self._log.info(f"TEMP reuse {local.name} ({size} bytes)")
        else:
            self._log.info(f"TEMP download → {local.name}")
            self._yandex.download_to_file(yandex_path, local, size)
        actual = local.stat().st_size
        # Крупные файлы: Cloud API (если есть пароль), иначе WebDAV.
        prefer_api = (
            self._mail_api.available
            and actual >= self._cfg.webdav_soft_limit_bytes
        )
        if prefer_api:
            self._log.info(f"TEMP upload via Cloud API {actual} bytes → Mail")
            try:
                self._mail_api.upload_file(mail_path, local)
                return
            except Exception as exc:  # noqa: BLE001
                self._log.warning(f"Cloud API failed, fallback WebDAV: {exc}")

        self._log.info(f"TEMP upload via WebDAV {actual} bytes → Mail")
        try:
            self._mail.upload_file(mail_path, local)
        except Exception as exc:
            # Для «средних» тоже пробуем API после фейла WebDAV.
            if self._mail_api.available:
                self._log.warning(f"WebDAV failed, try Cloud API: {exc}")
                self._mail_api.upload_file(mail_path, local)
            else:
                raise

    def _transfer_stream(
        self,
        yandex_path: str,
        mail_path: str,
        size: int,
    ) -> None:
        import httpx

        href = self._yandex.get_download_url(yandex_path)
        with httpx.Client(
            timeout=httpx.Timeout(self._cfg.download_timeout_sec, connect=30.0),
            follow_redirects=True,
        ) as dl:
            with dl.stream("GET", href) as response:
                if response.status_code >= 400:
                    body = response.read()
                    raise RuntimeError(
                        f"Yandex download HTTP {response.status_code}: "
                        f"{body[:300]!r}"
                    )
                hdr_len = response.headers.get("content-length")
                upload_size = int(hdr_len) if hdr_len and hdr_len.isdigit() else size

                def byte_iter():
                    for chunk in response.iter_bytes(chunk_size=1024 * 256):
                        if chunk:
                            yield chunk

                self._mail.upload_stream(mail_path, upload_size, byte_iter())

    def _write_summary(self) -> None:
        s = self.stats
        self._log.section("SUMMARY")
        self._log.info(f"scanned={s.scanned}")
        self._log.info(f"skipped_state={s.skipped_state}")
        self._log.info(f"skipped_mail={s.skipped_mail}")
        self._log.info(f"uploaded={s.uploaded}")
        self._log.info(f"failed={s.failed}")
        self._log.info(f"bytes_uploaded={s.bytes_uploaded}")
        failed_state = self._state.failed_items()
        if failed_state:
            self._log.warning(f"failed in state file: {len(failed_state)}")
            for path, meta in list(failed_state.items())[:50]:
                self._log.warning(f"  FAIL {path}: {meta}")
        if s.errors:
            self._log.warning("errors this run:")
            for err in s.errors[:100]:
                self._log.warning(f"  {err}")
        self._log.info(f"Log file: {self._log.path}")
        self._log.info(f"State file: {self._state.path}")
