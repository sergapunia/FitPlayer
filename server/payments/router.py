from __future__ import annotations

import logging
import time

from fastapi import APIRouter, Depends, HTTPException, Query, Request

from payments.domain.exceptions import PaymentError
from payments.domain.models.schemas import (
    CancelSubscriptionRequest,
    CancelSubscriptionResponse,
    ConfirmPaymentRequest,
    InitPaymentRequest,
    InitPaymentResponse,
    PaymentStatusResponse,
    SubscriptionPlansResponse,
    SubscriptionStatusResponse,
    TraceLogEntry,
)
from payments.domain.services.payment_service import PaymentService
from security.app_auth import require_app_key
from security.firebase_user_auth import require_firebase_uid, require_matching_uid

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/payments", tags=["payments"])
_service = PaymentService()

def _error_detail(
    *,
    code: str,
    message: str,
    logs: list[TraceLogEntry] | None = None,
    details: dict | None = None,
) -> dict:
    return {
        "errorCode": code,
        "message": message,
        "logs": [
            entry.model_dump(by_alias=True)
            for entry in (logs or [])
        ],
        "details": details or {},
    }

def _http_from_payment_error(exc: PaymentError) -> HTTPException:
    entry = TraceLogEntry(
        level="error",
        step="http_error",
        message=exc.message,
        timestampMs=int(time.time() * 1000),
        data={"errorCode": exc.code},
    )
    return HTTPException(
        status_code=exc.status_code,
        detail=_error_detail(code=exc.code, message=exc.message, logs=[entry]),
    )

@router.post("/notification")
async def tinkoff_notification(request: Request) -> dict:
    """
    NotificationURL для Tinkoff Acquiring.
    Нужен для T-Pay/СБП: подписка активируется без SuccessURL в WebView.
    """
    payload: dict = {}
    content_type = (request.headers.get("content-type") or "").lower()
    try:
        if "application/json" in content_type:
            raw = await request.json()
            if isinstance(raw, dict):
                payload = raw
        else:
            form = await request.form()
            payload = {str(k): form.get(k) for k in form.keys()}
    except Exception:
        logger.exception("tinkoff_notification parse failed")
        return {"Success": True}


    normalized: dict = {}
    for key, value in payload.items():
        if hasattr(value, "read"):
            continue
        normalized[str(key)] = value
    logger.info(
        "Tinkoff notification: PaymentId=%s Status=%s Success=%s",
        normalized.get("PaymentId"),
        normalized.get("Status"),
        normalized.get("Success"),
    )
    try:
        return await _service.handle_tinkoff_notification(normalized)
    except Exception:
        logger.exception("tinkoff_notification handler failed")
        return {"Success": True}

@router.post(
    "/init",
    response_model=InitPaymentResponse,
    dependencies=[Depends(require_app_key)],
)
async def init_payment(body: InitPaymentRequest) -> InitPaymentResponse:
    try:
        return await _service.init_payment(
            user_id=body.user_id,
            subscription_id=body.subscription_id,
            email=body.email,
            phone=body.phone,
            is_debug=body.is_debug,
            duration_ms=body.duration_ms,
        )
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:
        logger.exception("init_payment unexpected error")
        entry = TraceLogEntry(
            level="error",
            step="unexpected",
            message=str(exc),
            timestampMs=int(time.time() * 1000),
        )
        raise HTTPException(
            status_code=500,
            detail=_error_detail(
                code="INTERNAL_ERROR",
                message=str(exc),
                logs=[entry],
            ),
        ) from exc

@router.post(
    "/confirm",
    response_model=PaymentStatusResponse,
    dependencies=[Depends(require_app_key)],
)
async def confirm_payment(body: ConfirmPaymentRequest) -> PaymentStatusResponse:
    try:
        return await _service.confirm_payment(
            user_id=body.user_id,
            payment_id=body.payment_id,
            is_debug=body.is_debug,
        )
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:
        logger.exception("confirm_payment unexpected error")
        entry = TraceLogEntry(
            level="error",
            step="unexpected",
            message=str(exc),
            timestampMs=int(time.time() * 1000),
        )
        raise HTTPException(
            status_code=500,
            detail=_error_detail(
                code="INTERNAL_ERROR",
                message=str(exc),
                logs=[entry],
            ),
        ) from exc

@router.get(
    "/status/{payment_id}",
    response_model=PaymentStatusResponse,
    dependencies=[Depends(require_app_key)],
)
async def payment_status(
    payment_id: str,
    user_id: str,
    is_debug: bool = Query(False, alias="isDebug"),
) -> PaymentStatusResponse:
    try:
        return await _service.confirm_payment(
            user_id=user_id,
            payment_id=payment_id,
            is_debug=is_debug,
        )
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:
        logger.exception("payment_status unexpected error")
        entry = TraceLogEntry(
            level="error",
            step="unexpected",
            message=str(exc),
            timestampMs=int(time.time() * 1000),
        )
        raise HTTPException(
            status_code=500,
            detail=_error_detail(
                code="INTERNAL_ERROR",
                message=str(exc),
                logs=[entry],
            ),
        ) from exc

@router.post(
    "/cancel",
    response_model=CancelSubscriptionResponse,
    dependencies=[Depends(require_app_key)],
)
async def cancel_subscription(body: CancelSubscriptionRequest) -> CancelSubscriptionResponse:
    try:
        return await _service.cancel_subscription(
            body.user_id,
            is_debug=body.is_debug,
        )
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:
        logger.exception("cancel_subscription unexpected error")
        entry = TraceLogEntry(
            level="error",
            step="unexpected",
            message=str(exc),
            timestampMs=int(time.time() * 1000),
        )
        raise HTTPException(
            status_code=500,
            detail=_error_detail(
                code="INTERNAL_ERROR",
                message=str(exc),
                logs=[entry],
            ),
        ) from exc

@router.get(
    "/plans",
    response_model=SubscriptionPlansResponse,
    dependencies=[Depends(require_app_key)],
)
async def list_plans() -> SubscriptionPlansResponse:
    try:
        return _service.list_plans()
    except Exception as exc:
        logger.exception("list_plans unexpected error")
        entry = TraceLogEntry(
            level="error",
            step="unexpected",
            message=str(exc),
            timestampMs=int(time.time() * 1000),
        )
        raise HTTPException(
            status_code=500,
            detail=_error_detail(
                code="INTERNAL_ERROR",
                message=str(exc),
                logs=[entry],
            ),
        ) from exc

@router.get(
    "/subscription/{user_id}",
    response_model=SubscriptionStatusResponse,
    dependencies=[Depends(require_app_key)],
)
async def subscription_status(
    user_id: str,
    request: Request,
    is_debug: bool = Query(False, alias="isDebug"),
    pending_payment_ids: str = Query("", alias="pendingPaymentIds"),
) -> SubscriptionStatusResponse:
    token_uid = await require_firebase_uid(request)
    require_matching_uid(user_id, token_uid)
    extra_ids = [
        part.strip()
        for part in pending_payment_ids.split(",")
        if part.strip()
    ]
    try:
        return await _service.sync_subscription(
            user_id,
            is_debug=is_debug,
            extra_payment_ids=extra_ids or None,
        )
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:
        logger.exception("subscription_status unexpected error")
        entry = TraceLogEntry(
            level="error",
            step="unexpected",
            message=str(exc),
            timestampMs=int(time.time() * 1000),
        )
        raise HTTPException(
            status_code=500,
            detail=_error_detail(
                code="INTERNAL_ERROR",
                message=str(exc),
                logs=[entry],
            ),
        ) from exc
