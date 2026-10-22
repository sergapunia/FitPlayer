from __future__ import annotations

import logging
import tempfile
from pathlib import Path

from fastapi import APIRouter, Depends, File, Form, Header, HTTPException, Request, UploadFile

from config.settings import settings
from log_bot.domain.services.report_guard import validate_report
from log_bot.domain.services.telegram_bot_service import get_bot_service
from security.app_auth import require_app_key

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/support", tags=["support"])


@router.post("/report")
async def report_problem(
    request: Request,
    comment: str = Form(""),
    telegram: str = Form(""),
    user_id: str = Form(""),
    email: str = Form(""),
    phone: str = Form(""),
    platform: str = Form(""),
    app_version: str = Form(""),
    subscription_info: str = Form(""),
    log_file: UploadFile = File(...),
    x_fitplayer_report_key: str = Header("", alias="X-FitPlayer-Report-Key"),
    x_fitplayer_app_key: str = Header("", alias="X-FitPlayer-App-Key"),
) -> dict:
    bot = get_bot_service()
    raw = await log_file.read()
    if not raw:
        raise HTTPException(
            status_code=400,
            detail={"errorCode": "EMPTY_LOG", "message": "Пустой файл логов"},
        )
    try:
        log_text = raw.decode("utf-8", errors="replace")
    except Exception:  # noqa: BLE001
        log_text = ""

    client_ip = request.client.host if request.client else ""
    verdict = validate_report(
        user_id=user_id,
        email=email,
        comment=comment,
        platform=platform,
        app_version=app_version,
        log_text=log_text,
        report_key=(x_fitplayer_app_key or x_fitplayer_report_key).strip(),
        expected_key=settings.effective_app_key,
        client_ip=client_ip,
    )
    if not verdict.ok:
        logger.warning(
            "Support report rejected code=%s uid=%s email=%s ip=%s",
            verdict.code,
            user_id,
            email,
            client_ip,
        )
        raise HTTPException(
            status_code=400 if verdict.code != "RATE_LIMIT" else 429,
            detail={"errorCode": verdict.code, "message": verdict.message},
        )

    tg = telegram.strip()
    if tg and not tg.startswith("@"):
        tg = f"@{tg}"

    text_lines = [
        "🆘 Новый отчёт о проблеме",
        "",
        f"👤 Firebase UID: {user_id or '—'}",
        f"✉️ Email: {email or '—'}",
        f"📱 Телефон: {phone or 'не указан'}",
        f"✈️ Telegram: {tg or 'не указан'}",
        f"📱 Платформа: {platform or '—'}",
        f"📦 Версия: {app_version or '—'}",
        f"⭐ Подписка: {subscription_info or '—'}",
        "",
        "💬 Комментарий:",
        comment.strip() or "—",
    ]
    caption_text = "\n".join(text_lines)

    suffix = Path(log_file.filename or "session_logs.txt").suffix or ".txt"
    try:
        with tempfile.NamedTemporaryFile(
            delete=False,
            suffix=suffix,
            prefix="fitplayer_session_",
        ) as tmp:
            tmp.write(raw)
            tmp_path = Path(tmp.name)

        result = await bot.broadcast_report(text=caption_text, log_file=tmp_path)
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass

        if not result.get("success"):
            raise HTTPException(
                status_code=502,
                detail={
                    "errorCode": "TELEGRAM_SEND_FAILED",
                    "message": result.get("message") or "Не удалось отправить в Telegram",
                    "details": result,
                },
            )

        logger.info(
            "Support report sent uid=%s telegram=%s chats=%s",
            user_id,
            tg,
            result.get("sent"),
        )
        return {
            "success": True,
            "message": result.get("message"),
            "sent": result.get("sent"),
            "failed": result.get("failed"),
            "chatsTotal": result.get("chatsTotal"),
        }
    except HTTPException:
        raise
    except Exception as exc:  # noqa: BLE001
        logger.exception("report_problem failed")
        raise HTTPException(
            status_code=500,
            detail={"errorCode": "INTERNAL_ERROR", "message": str(exc)},
        ) from exc


@router.get("/bot/chats", dependencies=[Depends(require_app_key)])
async def list_bot_chats() -> dict:
    """Служебный список чатов, которые написали боту."""
    chats = get_bot_service().chats_store.list_chats()
    return {"count": len(chats), "chats": chats}
