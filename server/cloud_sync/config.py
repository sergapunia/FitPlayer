from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path

SERVER_DIR = Path(__file__).resolve().parent.parent
DEFAULT_LOG_DIR = SERVER_DIR / "cloud_sync" / "logs"
DEFAULT_STATE_DIR = SERVER_DIR / "cloud_sync" / "state"
DEFAULT_TEMP_DIR = SERVER_DIR / "cloud_sync" / "tmp"


@dataclass(frozen=True)
class CloudSyncConfig:
    yandex_token: str = field(
        default_factory=lambda: os.getenv(
            "YANDEX_DISK_TOKEN",
            "y0__xD38uWWARienjgg3unRuRN1P24dtXS1yJ-GXDCTtx97tGBCaQ",
        ).strip()
    )
    mail_email: str = field(
        default_factory=lambda: os.getenv(
            "MAIL_CLOUD_EMAIL",
            "dance_man@mail.ru",
        ).strip()
    )
    mail_app_password: str = field(
        default_factory=lambda: os.getenv(
            "MAIL_CLOUD_APP_PASSWORD",
            "ZlrOkHITspn0EscHt3ms",
        ).strip()
    )
    # Обычный пароль аккаунта (не app-password) — для Cloud API крупных файлов.
    mail_account_password: str = field(
        default_factory=lambda: os.getenv("MAIL_CLOUD_PASSWORD", "").strip()
    )
    roots: tuple[str, ...] = ("LM1", "LM2")
    root_mail_map: dict[str, str] = field(
        default_factory=lambda: {"LM1": "LM", "LM2": "LM2"}
    )
    yandex_api_base: str = "https://cloud-api.yandex.net/v1/disk"
    mail_webdav_base: str = "https://webdav.cloud.mail.ru"
    list_limit: int = 200
    request_timeout_sec: float = 120.0
    download_timeout_sec: float = 3600.0
    upload_timeout_sec: float = 3600.0
    max_retries: int = 6
    retry_sleep_sec: float = 5.0
    # Файлы >= порога качаем во временный файл, затем PUT (надёжнее стрима).
    temp_upload_min_bytes: int = 8 * 1024 * 1024
    # WebDAV nginx часто рвёт PUT ~3 мин; выше порога сразу пробуем Cloud API / меньше ретраев.
    webdav_soft_limit_bytes: int = 1200 * 1024 * 1024
    log_dir: Path = field(default_factory=lambda: Path(
        os.getenv("CLOUD_SYNC_LOG_DIR", str(DEFAULT_LOG_DIR))
    ))
    state_dir: Path = field(default_factory=lambda: Path(
        os.getenv("CLOUD_SYNC_STATE_DIR", str(DEFAULT_STATE_DIR))
    ))
    temp_dir: Path = field(default_factory=lambda: Path(
        os.getenv("CLOUD_SYNC_TEMP_DIR", str(DEFAULT_TEMP_DIR))
    ))
    dry_run: bool = field(
        default_factory=lambda: os.getenv("CLOUD_SYNC_DRY_RUN", "").lower()
        in {"1", "true", "yes"}
    )
    retry_failed_only: bool = False

    def validate(self) -> None:
        if not self.yandex_token:
            raise ValueError("YANDEX_DISK_TOKEN пустой")
        if not self.mail_email or not self.mail_app_password:
            raise ValueError("MAIL_CLOUD_EMAIL / MAIL_CLOUD_APP_PASSWORD пустые")
