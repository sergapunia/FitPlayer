from __future__ import annotations

import hmac

from fastapi import HTTPException, Request

APP_KEY_HEADER = "X-FitPlayer-App-Key"
REPORT_KEY_HEADER = "X-FitPlayer-Report-Key"


def expected_app_key() -> str:
    from config.settings import settings

    return settings.effective_app_key


def extract_app_key(request: Request) -> str:
    return (
        request.headers.get(APP_KEY_HEADER)
        or request.headers.get(REPORT_KEY_HEADER)
        or ""
    ).strip()


def keys_match(provided: str, expected: str) -> bool:
    if not provided or not expected:
        return False
    left = provided.encode("utf-8")
    right = expected.encode("utf-8")
    if len(left) != len(right):
        return False
    return hmac.compare_digest(left, right)


async def require_app_key(request: Request) -> None:
    expected = expected_app_key()
    provided = extract_app_key(request)
    if not keys_match(provided, expected):
        raise HTTPException(
            status_code=401,
            detail={
                "errorCode": "UNAUTHORIZED",
                "message": "Неверный ключ приложения",
            },
        )
