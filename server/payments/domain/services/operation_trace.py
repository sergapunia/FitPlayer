from __future__ import annotations

import logging
import time
from typing import Any, Optional

from payments.domain.models.schemas import TraceLogEntry

logger = logging.getLogger("payments.trace")

_SENSITIVE_KEYS = {
    "password",
    "token",
    "Password",
    "Token",
    "secret",
    "private_key",
}


def _sanitize(value: Any) -> Any:
    if isinstance(value, dict):
        result = {}
        for key, item in value.items():
            if str(key).lower() in {k.lower() for k in _SENSITIVE_KEYS}:
                result[key] = "***"
            else:
                result[key] = _sanitize(item)
        return result
    if isinstance(value, list):
        return [_sanitize(item) for item in value]
    if isinstance(value, str) and len(value) > 2000:
        return value[:2000] + "...(truncated)"
    return value


class OperationTrace:
    """Сбор пошаговых логов операции для сервера и ответа фронтенду."""

    def __init__(self, operation: str, **initial_details: Any) -> None:
        self.operation = operation
        self.logs: list[TraceLogEntry] = []
        self.details: dict[str, Any] = {
            "operation": operation,
            **_sanitize(initial_details),
        }
        self.info("start", f"Старт операции {operation}", **initial_details)

    def set_detail(self, key: str, value: Any) -> None:
        self.details[key] = _sanitize(value)

    def update_details(self, **kwargs: Any) -> None:
        for key, value in kwargs.items():
            self.details[key] = _sanitize(value)

    def _append(
        self,
        level: str,
        step: str,
        message: str,
        data: Optional[dict[str, Any]] = None,
    ) -> None:
        entry = TraceLogEntry(
            level=level,
            step=step,
            message=message,
            timestampMs=int(time.time() * 1000),
            data=_sanitize(data) if data else None,
        )
        self.logs.append(entry)
        log_fn = {
            "info": logger.info,
            "warning": logger.warning,
            "error": logger.error,
        }.get(level, logger.info)
        extra = f" | data={entry.data}" if entry.data else ""
        log_fn("[%s/%s] %s%s", self.operation, step, message, extra)

    def info(self, step: str, message: str, **data: Any) -> None:
        self._append("info", step, message, data or None)

    def warning(self, step: str, message: str, **data: Any) -> None:
        self._append("warning", step, message, data or None)

    def error(self, step: str, message: str, **data: Any) -> None:
        self._append("error", step, message, data or None)

    def finish(self, message: str = "Операция завершена", **data: Any) -> None:
        self.info("finish", message, **data)
