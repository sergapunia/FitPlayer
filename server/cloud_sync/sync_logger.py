from __future__ import annotations

import logging
from datetime import datetime, timezone
from pathlib import Path


class SyncLogger:
    """Пишет и в stdout, и в txt-файл сессии + status.txt."""

    def __init__(
        self,
        log_dir: Path,
        session_name: str | None = None,
        *,
        track_status: bool = True,
    ) -> None:
        log_dir.mkdir(parents=True, exist_ok=True)
        stamp = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
        name = session_name or f"yandex_to_mail_{stamp}"
        self.path = log_dir / f"{name}.txt"
        self.status_path = log_dir / "status.txt"
        self.latest_path = log_dir / "latest.txt"
        self._track_status = track_status
        self._logger = logging.getLogger(f"cloud_sync.{name}")
        self._logger.setLevel(logging.INFO)
        self._logger.handlers.clear()
        self._logger.propagate = False

        fmt = logging.Formatter(
            "%(asctime)s | %(levelname)s | %(message)s",
            datefmt="%Y-%m-%d %H:%M:%S",
        )
        fh = logging.FileHandler(self.path, encoding="utf-8")
        fh.setFormatter(fmt)
        sh = logging.StreamHandler()
        sh.setFormatter(fmt)
        self._logger.addHandler(fh)
        self._logger.addHandler(sh)

        self.info(f"Log file: {self.path}")
        if track_status:
            self.set_status("starting", detail=f"session={name}")

    def info(self, msg: str) -> None:
        self._logger.info(msg)

    def warning(self, msg: str) -> None:
        self._logger.warning(msg)

    def error(self, msg: str) -> None:
        self._logger.error(msg)

    def section(self, title: str) -> None:
        line = "=" * 72
        self.info(line)
        self.info(title)
        self.info(line)

    def set_status(self, state: str, detail: str = "") -> None:
        if not self._track_status:
            return
        now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
        body = (
            f"updated_at={now}\n"
            f"state={state}\n"
            f"detail={detail}\n"
            f"log_file={self.path}\n"
        )
        self.status_path.write_text(body, encoding="utf-8")
        try:
            if self.latest_path.exists() or self.latest_path.is_symlink():
                self.latest_path.unlink()
            self.latest_path.symlink_to(self.path.name)
        except OSError:
            # Windows / FS без symlink — просто копируем путь в текстовый указатель.
            self.latest_path.write_text(str(self.path), encoding="utf-8")
