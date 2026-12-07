from __future__ import annotations

from functools import lru_cache
from pathlib import Path
import json
import logging
import os

from pydantic_settings import BaseSettings, SettingsConfigDict

SERVER_DIR = Path(__file__).resolve().parent.parent
logger = logging.getLogger(__name__)


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=SERVER_DIR / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    firebase_credentials_path: str = "secrets/firebase-service-account.json"
    tinkoff_terminals_path: str = "secrets/tinkoff_terminals.json"

    host: str = "0.0.0.0"
    port: int = 8000
    # Раз в сутки: полный scan Users дорогой по квоте Firestore.
    subscription_cleanup_interval_sec: int = 86400

    tinkoff_base_url: str = "https://securepay.tinkoff.ru/v2"
    # Публичный URL API для NotificationURL Tinkoff (T-Pay / СБП).
    # Пример: http://179.66.187.247:8000
    public_base_url: str = "http://179.66.187.247:8000"
    # Общий ключ приложения: X-FitPlayer-App-Key на платежных роутах
    # и /support/report. Пустое значение закрывает защищённые роуты.
    app_api_key: str = "fp-report-k7m3q1"
    # Алиас для старого заголовка X-FitPlayer-Report-Key.
    support_report_key: str = "fp-report-k7m3q1"

    @property
    def effective_app_key(self) -> str:
        return (self.app_api_key or self.support_report_key or "").strip()

    @property
    def firebase_credentials_abs_path(self) -> Path:
        return self._resolve_path(self.firebase_credentials_path)

    @property
    def tinkoff_terminals_abs_path(self) -> Path:
        return self._resolve_path(self.tinkoff_terminals_path)

    def _resolve_path(self, relative_or_abs: str) -> Path:
        path = Path(relative_or_abs)
        if not path.is_absolute():
            path = SERVER_DIR / path
        return path

    @property
    def reload(self) -> bool:
        """Локальный hot-reload uvicorn. Терминал Tinkoff этим не управляется."""
        raw = os.getenv("RELOAD", "false")
        return raw.strip().lower() in {"1", "true", "yes", "y"}

    def load_tinkoff_terminal(self, *, is_debug: bool = False) -> tuple[str, str]:
        path = self.tinkoff_terminals_abs_path
        if not path.exists():
            raise FileNotFoundError(
                f"Tinkoff terminals secrets не найдены: {path}. "
                "Создайте secrets/tinkoff_terminals.json с ключами test/prod."
            )
        data = json.loads(path.read_text(encoding="utf-8"))
        mode = "test" if is_debug else "prod"
        terminal = data.get(mode)
        if not isinstance(terminal, dict):
            raise ValueError(f"В {path} отсутствует секция '{mode}'")
        key = str(terminal.get("terminalKey", "")).strip()
        password = str(terminal.get("password", "")).strip()
        if not key or not password:
            raise ValueError(f"В {path} пустые terminalKey/password для '{mode}'")
        return key, password


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
