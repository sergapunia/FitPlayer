from __future__ import annotations

import logging
import time

from fastapi import APIRouter, HTTPException, Query

from payments.domain.exceptions import PaymentError
from payments.domain.models.schemas import (
    CancelSubscriptionRequest,
    CancelSubscriptionResponse,
    ConfirmPaymentRequest,
    InitPaymentRequest,
    InitPaymentResponse,
    PaymentStatusResponse,
    SubscriptionStatusResponse,
    TraceLogEntry,
)
from payments.domain.services.payment_service import PaymentService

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


@router.post("/init", response_model=InitPaymentResponse)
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
    except Exception as exc:  # noqa: BLE001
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


@router.post("/confirm", response_model=PaymentStatusResponse)
async def confirm_payment(body: ConfirmPaymentRequest) -> PaymentStatusResponse:
    try:
        return await _service.confirm_payment(
            user_id=body.user_id,
            payment_id=body.payment_id,
            is_debug=body.is_debug,
        )
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:  # noqa: BLE001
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


@router.get("/status/{payment_id}", response_model=PaymentStatusResponse)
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
    except Exception as exc:  # noqa: BLE001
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


@router.post("/cancel", response_model=CancelSubscriptionResponse)
async def cancel_subscription(body: CancelSubscriptionRequest) -> CancelSubscriptionResponse:
    try:
        return await _service.cancel_subscription(
            body.user_id,
            is_debug=body.is_debug,
        )
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:  # noqa: BLE001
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


@router.get("/subscription/{user_id}", response_model=SubscriptionStatusResponse)
async def subscription_status(
    user_id: str,
    is_debug: bool = Query(False, alias="isDebug"),
) -> SubscriptionStatusResponse:
    try:
        return await _service.sync_subscription(user_id, is_debug=is_debug)
    except PaymentError as exc:
        raise _http_from_payment_error(exc) from exc
    except Exception as exc:  # noqa: BLE001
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
