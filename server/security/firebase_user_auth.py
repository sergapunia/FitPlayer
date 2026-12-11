from __future__ import annotations

from fastapi import HTTPException, Request


def extract_bearer_token(request: Request) -> str:
    header = (request.headers.get("Authorization") or "").strip()
    if header.lower().startswith("bearer "):
        return header[7:].strip()
    return ""


def verify_firebase_uid(id_token: str) -> str:
    from firebase_admin import auth as firebase_auth

    decoded = firebase_auth.verify_id_token(id_token)
    uid = str(decoded.get("uid") or "").strip()
    if not uid:
        raise ValueError("empty uid")
    return uid


async def require_firebase_uid(request: Request) -> str:
    token = extract_bearer_token(request)
    if not token:
        raise HTTPException(
            status_code=401,
            detail={
                "errorCode": "UNAUTHORIZED",
                "message": "Нет Firebase ID token",
            },
        )
    try:
        return verify_firebase_uid(token)
    except Exception:  # noqa: BLE001
        raise HTTPException(
            status_code=401,
            detail={
                "errorCode": "UNAUTHORIZED",
                "message": "Неверный Firebase ID token",
            },
        ) from None


def require_matching_uid(path_user_id: str, token_uid: str) -> None:
    if path_user_id != token_uid:
        raise HTTPException(
            status_code=403,
            detail={
                "errorCode": "FORBIDDEN",
                "message": "userId не совпадает с токеном",
            },
        )
