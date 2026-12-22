from __future__ import annotations

import time
import uuid
from typing import Any, Optional

from payments.domain.exceptions import PaymentError, TinkoffApiError
from payments.domain.models.schemas import (
    BootstrapResult,
    CancelSubscriptionResponse,
    InitPaymentResponse,
    PaymentStatusResponse,
    PendingPayment,
    RenewCycleResult,
    SubscriptionData,
    SubscriptionPlanItem,
    SubscriptionPlansResponse,
    SubscriptionStatusResponse,
)
from payments.domain.repository.firebase_payment_repo import FirebasePaymentRepository
from payments.domain.services.value_parse import as_int as _as_int
from payments.domain.services.value_parse import payable_plans
from payments.domain.repository.tinkoff_repo import TinkoffRepository
from payments.domain.services.operation_trace import OperationTrace
from config.settings import settings

TERMINAL_STATUSES = {"REJECTED", "CANCELED", "DEADLINE_EXPIRED", "AUTH_FAIL", "REVERSED"}
HARD_TERMINAL_STATUSES = {"REJECTED", "CANCELED", "DEADLINE_EXPIRED", "REVERSED"}
PENDING_STATUSES = {
    "NEW",
    "FORM_SHOWED",
    "AUTHORIZING",
    "AUTHORIZED",
    "CONFIRMING",
    "3DS_CHECKING",
    "3DS_CHECKED",
}
MAX_RENEW_ATTEMPTS = 3
DAY_MS = 24 * 60 * 60 * 1000
_renew_in_flight: set[str] = set()

def _is_manual_payment_id(payment_id: str) -> bool:
    return (payment_id or "").startswith("manual_")

class PaymentService:
    def __init__(
        self,
        tinkoff: Optional[TinkoffRepository] = None,
        firebase: Optional[FirebasePaymentRepository] = None,
    ) -> None:
        self._tinkoff = tinkoff or TinkoffRepository()
        self._firebase = firebase or FirebasePaymentRepository()

    def _notification_url(self) -> Optional[str]:

        base = str(getattr(settings, "public_base_url", "") or "").strip().rstrip("/")
        if not base:
            return None
        return f"{base}/payments/notification"

    async def _finalize_pending_for_user(
        self,
        user_id: str,
        *,
        trace: Optional[OperationTrace] = None,
        extra_payment_ids: Optional[list[str]] = None,
        limit: int = 8,
    ) -> Optional[SubscriptionData]:
        """Дожимает pending-платежи (T-Pay и т.п., когда SuccessURL не дошёл)."""
        pendings = self._firebase.list_pending_payments_for_user(user_id)
        payment_ids: list[str] = []
        seen: set[str] = set()
        for pending in pendings:
            pid = str(pending.payment_id or "").strip()
            if not pid or pid in seen:
                continue
            age_ms = int(time.time() * 1000) - int(pending.created_at_ms or 0)
            if age_ms > 7 * DAY_MS:
                continue
            payment_ids.append(pid)
            seen.add(pid)
        for raw in extra_payment_ids or []:
            pid = str(raw or "").strip()
            if not pid or pid in seen:
                continue
            payment_ids.append(pid)
            seen.add(pid)
        if not payment_ids:
            return None
        if trace:
            trace.info(
                "pending_scan",
                "Найдены pending-платежи",
                count=len(payment_ids),
            )
        applied: Optional[SubscriptionData] = None
        for payment_id in payment_ids[:limit]:
            result = await self.confirm_payment(
                user_id=user_id,
                payment_id=payment_id,
            )
            if result.subscription_applied and result.subscription is not None:
                applied = result.subscription
                if trace:
                    trace.info(
                        "pending_confirmed",
                        "Pending платёж подтверждён и подписка применена",
                        paymentId=payment_id,
                        status=result.status,
                    )
                break
            if trace:
                trace.info(
                    "pending_not_ready",
                    "Pending ещё не CONFIRMED",
                    paymentId=payment_id,
                    status=result.status,
                )
        return applied

    async def handle_tinkoff_notification(
        self,
        payload: dict[str, Any],
    ) -> dict[str, Any]:
        """
        Webhook NotificationURL от Tinkoff.
        Активирует подписку без участия WebView (критично для T-Pay).
        """
        payment_id = str(payload.get("PaymentId", "") or "")
        status = str(payload.get("Status", "") or "")
        success = payload.get("Success")
        success_bool = (
            success is True
            or str(success).strip().lower() in {"true", "1", "yes"}
        )
        trace = OperationTrace(
            "tinkoff_notification",
            paymentId=payment_id,
            status=status,
            success=success_bool,
        )
        if not payment_id:
            trace.error("missing_payment_id", "В notification нет PaymentId")
            return {"Success": True}

        pending = self._firebase.get_pending_payment(payment_id)
        is_debug = pending.is_debug if pending is not None else False

        token_ok = self._tinkoff.verify_notification_token(payload, is_debug=is_debug)
        if not token_ok and pending is None:
            token_ok = self._tinkoff.verify_notification_token(payload, is_debug=not is_debug)
            if token_ok:
                is_debug = not is_debug
        if not token_ok:
            trace.error("bad_token", "Невалидный Token notification")

            return {"Success": True}

        trace.update_details(isDebug=is_debug, tinkoffMode="test" if is_debug else "prod")
        if not success_bool:
            trace.warning("not_success", "Notification Success=false", status=status)
            return {"Success": True}

        if status == "CONFIRMED":
            user_id = pending.user_id if pending is not None else ""
            if not user_id:

                user_id = str(payload.get("CustomerKey", "") or "")
            if not user_id:
                trace.error("no_user", "Не удалось определить userId для notification")
                return {"Success": True}
            rebill_id = str(payload.get("RebillId", "") or "")
            if not rebill_id:
                rebill_id = await self._resolve_rebill_id(
                    payment_state=payload,
                    user_id=user_id,
                    payment_id=payment_id,
                    is_debug=is_debug,
                    trace=trace,
                )
            subscription = await self._apply_confirmed_payment(
                user_id=user_id,
                payment_id=payment_id,
                rebill_id=rebill_id,
                payment_state=payload,
                is_debug=is_debug,
                trace=trace,
            )
            if subscription:
                trace.info(
                    "subscription_applied",
                    "Подписка активирована из notification",
                    userId=user_id,
                )
            else:

                result = await self.confirm_payment(
                    user_id=user_id,
                    payment_id=payment_id,
                    is_debug=is_debug,
                )
                if result.subscription_applied:
                    trace.info("subscription_via_confirm", "Подписка через confirm после notification")
                else:
                    trace.warning(
                        "apply_skipped",
                        "Notification CONFIRMED, но подписка не применена",
                        message=result.message,
                    )
        elif status in HARD_TERMINAL_STATUSES:
            if pending:
                self._firebase.delete_pending_payment(payment_id)
                trace.info("pending_deleted", "Pending удалён после terminal notification", status=status)
        elif status in TERMINAL_STATUSES:
            trace.info(
                "soft_terminal_keep_pending",
                "Статус терминальный, pending оставлен на случай CONFIRMED",
                status=status,
            )
        else:
            trace.info("ignored_status", "Notification статус без активации", status=status)

        trace.finish("Notification обработан")
        return {"Success": True}

    async def init_payment(
        self,
        *,
        user_id: str,
        subscription_id: str,
        email: Optional[str] = None,
        phone: Optional[str] = None,
        is_debug: bool = False,
        duration_ms: Optional[int] = None,
    ) -> InitPaymentResponse:
        trace = OperationTrace(
            "init_payment",
            userId=user_id,
            subscriptionId=subscription_id,
            email=email,
            phone=phone,
            isDebug=is_debug,
            tinkoffMode="test" if is_debug else "prod",
            durationMsOverride=duration_ms,
        )

        if not user_id.strip():
            return self._init_fail(trace, "USER_REQUIRED", "Не передан userId")

        trace.info("validate_user", "Проверка пользователя в Firebase", userId=user_id)
        if not self._firebase.user_exists(user_id):
            return self._init_fail(trace, "USER_NOT_FOUND", "Пользователь не найден в Firebase")

        trace.info("load_plan", "Загрузка тарифа", subscriptionId=subscription_id)
        plan = self._firebase.get_subscription_plan(subscription_id)
        if not plan:
            return self._init_fail(trace, "PLAN_NOT_FOUND", "Тариф подписки не найден")

        amount = _as_int(plan.get("amount"))
        duration_days = _as_int(plan.get("durationDays"))



        effective_duration_ms = 0
        if duration_ms is not None and duration_ms > 0:
            if is_debug:
                effective_duration_ms = int(duration_ms)
                trace.info(
                    "duration_override",
                    "Длительность переопределена клиентом (debug)",
                    durationMs=effective_duration_ms,
                    planDurationDays=duration_days,
                )
            else:
                trace.warning(
                    "duration_override_ignored",
                    "durationMs проигнорирован: доступен только при isDebug=true",
                    durationMs=duration_ms,
                    planDurationDays=duration_days,
                )

        name = str(plan.get("name", "Подписка"))
        trace.update_details(
            planId=str(plan.get("id", subscription_id)),
            planName=name,
            amount=amount,
            durationDays=duration_days,
            durationMs=effective_duration_ms,
        )
        trace.info(
            "plan_loaded",
            "Тариф загружен",
            planName=name,
            amount=amount,
            durationDays=duration_days,
            durationMs=effective_duration_ms,
        )

        if amount <= 0:
            return self._init_fail(
                trace,
                "INVALID_PLAN",
                "Некорректные параметры тарифа",
                amount=amount,
            )
        if duration_days <= 0 and effective_duration_ms <= 0:
            return self._init_fail(
                trace,
                "INVALID_PLAN",
                "Некорректные параметры тарифа",
                amount=amount,
            )

        order_id = str(uuid.uuid4())
        description = f"Подписка на {name}"
        trace.set_detail("orderId", order_id)
        trace.info(
            "tinkoff_init_start",
            "Вызов Tinkoff Init (Recurrent=Y)",
            orderId=order_id,
            amount=amount,
            recurrent=True,
            customerKey=user_id,
        )
        notification_url = self._notification_url()
        if notification_url:
            trace.info(
                "notification_url",
                "NotificationURL будет передан в Init",
                notificationURL=notification_url,
            )
        try:
            data = await self._tinkoff.init_payment(
                amount=amount,
                order_id=order_id,
                description=description,
                customer_key=user_id,
                email=email,
                phone=phone,
                notification_url=notification_url,
                recurrent=True,
                is_debug=is_debug,
            )
        except TinkoffApiError as exc:
            trace.error(
                "tinkoff_init_exception",
                exc.message,
                errorCode=exc.code,
            )
            return self._init_fail(
                trace,
                exc.code,
                exc.message,
                amount=amount,
                order_id=order_id,
            )

        success = bool(data.get("Success"))
        payment_id = str(data.get("PaymentId", "") or "")
        payment_url = str(data.get("PaymentURL", "") or "")
        error_code = str(data.get("ErrorCode", "") or "")
        message = str(data.get("Message", "") or data.get("Details", "") or "")
        tinkoff_status = str(data.get("Status", "") or "")
        trace.update_details(
            tinkoffSuccess=success,
            paymentId=payment_id,
            paymentURL=payment_url,
            tinkoffStatus=tinkoff_status,
            tinkoffErrorCode=error_code,
            tinkoffMessage=message,
            tinkoffRaw=data,
        )
        trace.info(
            "tinkoff_init_response",
            "Ответ Tinkoff Init получен",
            success=success,
            paymentId=payment_id,
            status=tinkoff_status,
            hasPaymentURL=bool(payment_url),
            errorCode=error_code,
        )

        if not success:
            trace.error("tinkoff_init_rejected", message or "Tinkoff отклонил создание платежа")
            trace.finish("Init завершён с ошибкой")
            return InitPaymentResponse(
                success=False,
                paymentId=payment_id,
                orderId=str(data.get("OrderId", order_id)),
                amount=int(data.get("Amount", amount) or amount),
                status=tinkoff_status,
                paymentURL="",
                errorCode=error_code or "TINKOFF_INIT_FAILED",
                message=message or "Tinkoff отклонил создание платежа",
                logs=trace.logs,
                details=trace.details,
            )

        if not payment_id or not payment_url:
            return self._init_fail(
                trace,
                "TINKOFF_INCOMPLETE",
                "Tinkoff не вернул PaymentId/PaymentURL",
                amount=amount,
                order_id=order_id,
            )

        pending = PendingPayment(
            payment_id=payment_id,
            order_id=str(data.get("OrderId", order_id)),
            user_id=user_id,
            subscription_id=str(plan.get("id", subscription_id)),
            name=name,
            amount=amount,
            duration_days=duration_days if duration_days > 0 else 1,
            email=email,
            created_at_ms=int(time.time() * 1000),
            recurrent=True,
            is_debug=is_debug,
            duration_ms=effective_duration_ms,
        )
        self._firebase.save_pending_payment(pending)
        trace.info(
            "pending_saved",
            "PendingPayment сохранён в Firebase",
            paymentId=payment_id,
            subscriptionId=pending.subscription_id,
        )
        trace.finish("Платёж создан, URL готов")
        return InitPaymentResponse(
            success=True,
            paymentId=payment_id,
            orderId=str(data.get("OrderId", order_id)),
            amount=int(data.get("Amount", amount) or amount),
            status=tinkoff_status,
            paymentURL=payment_url,
            errorCode="",
            message="Платёж создан",
            logs=trace.logs,
            details=trace.details,
        )

    async def confirm_payment(
        self,
        *,
        user_id: str,
        payment_id: str,
        is_debug: bool = False,
    ) -> PaymentStatusResponse:
        pending = self._firebase.get_pending_payment(payment_id)

        effective_debug = pending.is_debug if pending is not None else is_debug
        trace = OperationTrace(
            "confirm_payment",
            userId=user_id,
            paymentId=payment_id,
            isDebug=effective_debug,
            tinkoffMode="test" if effective_debug else "prod",
        )
        if not user_id.strip() or not payment_id.strip():
            trace.error("validate", "userId и paymentId обязательны")
            return PaymentStatusResponse(
                success=False,
                status="",
                paymentId=payment_id,
                errorCode="INVALID_REQUEST",
                message="userId и paymentId обязательны",
                logs=trace.logs,
                details=trace.details,
            )

        trace.info("tinkoff_get_state", "Запрос статуса платежа GetState", paymentId=payment_id)
        try:
            data = await self._tinkoff.get_state(payment_id, is_debug=effective_debug)
        except TinkoffApiError as exc:
            trace.error("tinkoff_get_state_error", exc.message, errorCode=exc.code)
            return PaymentStatusResponse(
                success=False,
                status="",
                paymentId=payment_id,
                errorCode=exc.code,
                message=exc.message,
                logs=trace.logs,
                details=trace.details,
            )

        status = str(data.get("Status", "") or "")
        success = bool(data.get("Success"))
        response = PaymentStatusResponse(
            success=success,
            status=status,
            paymentId=str(data.get("PaymentId", payment_id) or payment_id),
            orderId=str(data.get("OrderId", "") or ""),
            amount=int(data.get("Amount", 0) or 0),
            errorCode=str(data.get("ErrorCode", "") or ""),
            message=str(data.get("Message", "") or ""),
        )
        trace.update_details(
            tinkoffSuccess=success,
            tinkoffStatus=status,
            tinkoffRaw=data,
            amount=response.amount,
            orderId=response.order_id,
        )
        trace.info(
            "tinkoff_status",
            "Статус платежа получен",
            success=success,
            status=status,
            amount=response.amount,
        )

        if not success:
            response.message = response.message or "Не удалось получить статус платежа"
            trace.error("get_state_failed", response.message)
            response.logs = trace.logs
            response.details = trace.details
            return response

        if status == "CONFIRMED":
            trace.info("resolve_rebill", "Поиск RebillId для автопродления")
            rebill_id = await self._resolve_rebill_id(
                payment_state=data,
                user_id=user_id,
                payment_id=str(response.payment_id),
                is_debug=effective_debug,
                trace=trace,
            )
            trace.set_detail("rebillId", rebill_id)
            subscription = await self._apply_confirmed_payment(
                user_id=user_id,
                payment_id=str(response.payment_id),
                rebill_id=rebill_id,
                payment_state=data,
                is_debug=effective_debug,
                trace=trace,
            )
            if subscription:
                response.subscription = subscription
                response.subscription_applied = True
                response.message = "Подписка активирована"
                trace.info(
                    "subscription_applied",
                    "Подписка записана в Firebase",
                    dateStart=subscription.date_start,
                    dateEnd=subscription.date_end,
                    autoRenew=subscription.auto_renew,
                    hasRebillId=bool(subscription.rebill_id),
                    isDebug=subscription.is_debug,
                )
            else:
                response.success = False
                response.error_code = "SUBSCRIPTION_APPLY_FAILED"
                response.message = (
                    "Платёж CONFIRMED, но подписка не применена. "
                    "Повторите confirm или обратитесь в поддержку."
                )
                trace.error("subscription_apply_failed", response.message)
        elif status in HARD_TERMINAL_STATUSES:
            if pending:
                self._firebase.delete_pending_payment(payment_id)
                trace.info("pending_deleted", "Pending удалён после терминального статуса", status=status)
            response.message = response.message or f"Платёж завершён со статусом {status}"
            trace.warning("terminal_status", response.message, status=status)
        elif status in TERMINAL_STATUSES:
            response.message = response.message or f"Платёж завершён со статусом {status}"
            trace.warning(
                "soft_terminal_keep_pending",
                response.message,
                status=status,
            )
        elif status in PENDING_STATUSES or not status:
            response.message = "Платёж ещё обрабатывается"
            trace.info("pending_status", response.message, status=status)

        trace.finish(response.message or "Confirm завершён")
        response.logs = trace.logs
        response.details = trace.details
        return response

    async def _resolve_rebill_id(
        self,
        *,
        payment_state: dict[str, Any],
        user_id: str,
        payment_id: str,
        is_debug: bool = False,
        trace: Optional[OperationTrace] = None,
    ) -> str:
        rebill = str(payment_state.get("RebillId", "") or "")
        if rebill:
            if trace:
                trace.info("rebill_from_state", "RebillId получен из GetState", rebillId=rebill)
            return rebill
        try:
            if trace:
                trace.info("rebill_from_cards", "Запрос GetCardList", customerKey=user_id)
            cards = await self._tinkoff.get_card_list(user_id, is_debug=is_debug)
            if trace:
                trace.info("card_list_loaded", "Карты получены", cardsCount=len(cards))
            for card in cards:
                rid = str(card.get("RebillId", "") or "")
                if rid:
                    if trace:
                        trace.info("rebill_from_card", "RebillId найден в карте", rebillId=rid)
                    return rid
        except TinkoffApiError as exc:
            if trace:
                trace.warning("card_list_error", exc.message, errorCode=exc.code)
        if trace:
            trace.warning("rebill_missing", "RebillId не найден", paymentId=payment_id, userId=user_id)
        return ""

    def _pending_from_confirmed_state(
        self,
        *,
        user_id: str,
        payment_id: str,
        payment_state: dict[str, Any],
        is_debug: bool = False,
        trace: Optional[OperationTrace] = None,
    ) -> Optional[PendingPayment]:
        amount = int(payment_state.get("Amount", 0) or 0)
        order_id = str(payment_state.get("OrderId", "") or "")
        plans = payable_plans(self._firebase.list_subscription_plans())
        matches = [plan for plan in plans if int(plan.get("amount", 0) or 0) == amount]
        if not matches:
            if trace:
                trace.error(
                    "plan_not_found_for_amount",
                    "Нет тарифа для суммы CONFIRMED платежа",
                    amount=amount,
                )
            return None
        plan = min(matches, key=lambda item: int(item.get("durationDays") or 0) or 10**9)
        duration_days = int(plan.get("durationDays") or 0) or 1
        if trace:
            trace.info(
                "pending_recovered",
                "Pending восстановлен из GetState и тарифа",
                planId=plan.get("id"),
                amount=amount,
                durationDays=duration_days,
            )
        return PendingPayment(
            payment_id=str(payment_id),
            order_id=order_id,
            user_id=user_id,
            subscription_id=str(plan.get("id") or ""),
            name=str(plan.get("name") or "Подписка"),
            amount=amount,
            duration_days=duration_days,
            created_at_ms=int(time.time() * 1000),
            recurrent=True,
            is_debug=is_debug,
        )

    async def _apply_confirmed_payment(
        self,
        *,
        user_id: str,
        payment_id: str,
        rebill_id: str = "",
        payment_state: Optional[dict[str, Any]] = None,
        is_debug: bool = False,
        trace: Optional[OperationTrace] = None,
    ) -> Optional[SubscriptionData]:
        pending = self._firebase.get_pending_payment(payment_id)
        if pending is None:
            if trace:
                trace.warning("pending_missing", "PendingPayment не найден, проверка idempotent")
            user = self._firebase.get_user(user_id)
            if user:
                existing = self._firebase.parse_subscription(user, fallback_user_id=user_id)
                if existing and existing.payment_id == str(payment_id):
                    if rebill_id and not existing.rebill_id:
                        existing = existing.model_copy(
                            update={"rebill_id": rebill_id, "auto_renew": True}
                        )
                        self._firebase.set_user_subscription(user_id, existing)
                        if trace:
                            trace.info("idempotent_rebill_updated", "Обновлён rebillId у существующей подписки")
                    elif self._firebase.needs_migration(existing, user):
                        self._firebase.set_user_subscription(user_id, existing)
                        if trace:
                            trace.info("idempotent_migrated", "Существующая подписка нормализована")
                    if trace:
                        trace.info("idempotent_hit", "Подписка уже была применена ранее")
                    return existing
            if payment_state:
                pending = self._pending_from_confirmed_state(
                    user_id=user_id,
                    payment_id=payment_id,
                    payment_state=payment_state,
                    is_debug=is_debug,
                    trace=trace,
                )
            if pending is None:
                if trace:
                    trace.error("apply_failed", "Нет pending и нет существующей подписки по paymentId")
                return None

        if pending.user_id != user_id:
            if trace:
                trace.error(
                    "user_mismatch",
                    "Платёж принадлежит другому пользователю",
                    pendingUserId=pending.user_id,
                    requestUserId=user_id,
                )
            raise PaymentError(
                "Платёж принадлежит другому пользователю",
                code="USER_MISMATCH",
                status_code=403,
            )

        subscription = self._firebase.build_subscription(
            pending=pending,
            payment_id=payment_id,
            rebill_id=rebill_id,
        )
        self._firebase.set_user_subscription(user_id, subscription)
        self._firebase.delete_pending_payment(payment_id)
        if trace:
            trace.info(
                "firebase_subscription_written",
                "Подписка записана, pending удалён",
                subscription=subscription.model_dump(by_alias=True),
            )
        return subscription

    async def cancel_subscription(
        self,
        user_id: str,
        *,
        is_debug: bool = False,
    ) -> CancelSubscriptionResponse:
        trace = OperationTrace("cancel_subscription", userId=user_id)
        user = self._firebase.get_user(user_id)
        if not user:
            trace.error("user_not_found", "Пользователь не найден")
            return CancelSubscriptionResponse(
                success=False,
                refundAmount=0,
                errorCode="USER_NOT_FOUND",
                message="Пользователь не найден",
                logs=trace.logs,
                details=trace.details,
            )

        subscription = self._firebase.parse_subscription(user, fallback_user_id=user_id)
        if not subscription or not subscription.is_active:
            now_ms = int(time.time() * 1000)
            if subscription and subscription.date_end <= now_ms:
                self._firebase.clear_user_subscription(user_id)
                trace.info("expired_cleared", "Просроченная подписка очищена при отмене")
            trace.warning("no_subscription", "Активная подписка отсутствует")
            return CancelSubscriptionResponse(
                success=False,
                refundAmount=0,
                errorCode="NO_SUBSCRIPTION",
                message="Активная подписка отсутствует",
                logs=trace.logs,
                details=trace.details,
            )


        effective_debug = subscription.is_debug if subscription else is_debug
        trace.update_details(isDebug=effective_debug, tinkoffMode="test" if effective_debug else "prod")

        refund = self._calc_refund_amount(subscription)
        trace.update_details(
            subscription=subscription.model_dump(by_alias=True),
            refundAmount=refund,
        )
        trace.info("refund_calculated", "Рассчитана сумма возврата", refundAmount=refund)

        if (
            refund > 0
            and subscription.payment_id
            and not _is_manual_payment_id(subscription.payment_id)
        ):
            trace.info(
                "tinkoff_cancel_start",
                "Вызов Tinkoff Cancel",
                paymentId=subscription.payment_id,
                amount=refund,
            )
            try:
                cancel_data = await self._tinkoff.cancel(
                    subscription.payment_id,
                    refund,
                    is_debug=effective_debug,
                )
            except TinkoffApiError as exc:
                trace.error("tinkoff_cancel_error", exc.message, errorCode=exc.code)
                return CancelSubscriptionResponse(
                    success=False,
                    refundAmount=refund,
                    errorCode=exc.code,
                    message=exc.message,
                    logs=trace.logs,
                    details=trace.details,
                )
            trace.set_detail("tinkoffCancelRaw", cancel_data)
            if not cancel_data.get("Success"):
                msg = str(
                    cancel_data.get("Message")
                    or cancel_data.get("Details")
                    or "Ошибка возврата средств"
                )
                trace.error("tinkoff_cancel_rejected", msg, raw=cancel_data)
                return CancelSubscriptionResponse(
                    success=False,
                    refundAmount=refund,
                    errorCode=str(cancel_data.get("ErrorCode", "") or "TINKOFF_CANCEL_FAILED"),
                    message=msg,
                    logs=trace.logs,
                    details=trace.details,
                )
            trace.info("tinkoff_cancel_ok", "Возврат средств выполнен")

        self._firebase.clear_user_subscription(user_id)
        trace.info("firebase_cleared", "Подписка удалена из Firebase, автопродление выключено")
        trace.finish("Отмена подписки завершена")
        return CancelSubscriptionResponse(
            success=True,
            refundAmount=refund,
            message="Подписка отменена, автопродление выключено",
            logs=trace.logs,
            details=trace.details,
        )

    def list_plans(self) -> SubscriptionPlansResponse:
        items = [
            SubscriptionPlanItem(
                id=plan["id"],
                name=plan["name"],
                amount=plan["amount"],
                durationDays=plan["durationDays"],
            )
            for plan in payable_plans(self._firebase.list_subscription_plans())
        ]
        return SubscriptionPlansResponse(items=items)

    async def sync_subscription(
        self,
        user_id: str,
        *,
        is_debug: bool = False,
        extra_payment_ids: Optional[list[str]] = None,
    ) -> SubscriptionStatusResponse:
        trace = OperationTrace("sync_subscription", userId=user_id)
        user = self._firebase.get_user(user_id)
        if not user:
            trace.error("user_not_found", "Пользователь не найден")
            return SubscriptionStatusResponse(
                active=False,
                errorCode="USER_NOT_FOUND",
                message="Пользователь не найден",
                logs=trace.logs,
                details=trace.details,
            )

        subscription = self._firebase.parse_subscription(user, fallback_user_id=user_id)
        now_ms = int(time.time() * 1000)



        needs_pending = subscription is None or subscription.date_end <= now_ms
        if needs_pending or extra_payment_ids:
            pending_applied = await self._finalize_pending_for_user(
                user_id,
                trace=trace,
                extra_payment_ids=extra_payment_ids,
            )
            if pending_applied is not None:
                user = self._firebase.get_user(user_id) or user
                subscription = pending_applied

        if not subscription:
            if user.get("subscriptionActive") is True:
                self._firebase.clear_user_subscription(user_id)
                trace.warning("orphan_flag_cleared", "Сброшен subscriptionActive без объекта subscription")
            trace.info("no_subscription", "Подписка отсутствует")
            return SubscriptionStatusResponse(
                active=False,
                message="Подписка отсутствует",
                logs=trace.logs,
                details=trace.details,
            )

        remaining = subscription.date_end - now_ms
        trace.update_details(
            subscription=subscription.model_dump(by_alias=True),
            remainingMs=remaining,
            nowMs=now_ms,
            requestIsDebug=is_debug,
            storedIsDebug=subscription.is_debug,
        )
        trace.info(
            "subscription_loaded",
            "Подписка загружена",
            remainingMs=remaining,
            autoRenew=subscription.auto_renew,
            hasRebillId=bool(subscription.rebill_id),
        )

        if remaining <= 0:
            trace.warning("expired", "Срок подписки истёк", dateEnd=subscription.date_end)
            if subscription.auto_renew and (subscription.rebill_id or subscription.customer_key):
                trace.info("auto_renew_start", "Запуск автопродления")
                renewed = await self._try_renew_user(user_id, subscription, trace=trace)
                if renewed:
                    remaining = renewed.date_end - int(time.time() * 1000)
                    trace.finish("Подписка автоматически продлена")
                    return SubscriptionStatusResponse(
                        active=True,
                        expiredAndCleared=False,
                        renewed=True,
                        remainingMs=max(remaining, 0),
                        refundAmount=self._calc_refund_amount(renewed),
                        subscription=renewed,
                        autoRenew=renewed.auto_renew,
                        message="Подписка автоматически продлена",
                        logs=trace.logs,
                        details=trace.details,
                    )



                latest = self._firebase.parse_subscription(
                    self._firebase.get_user(user_id) or {},
                    fallback_user_id=user_id,
                )
                if (
                    latest is not None
                    and latest.renew_attempts < MAX_RENEW_ATTEMPTS
                    and (latest.rebill_id or latest.customer_key)
                ):
                    trace.warning(
                        "renew_retry_pending",
                        "Автопродление не удалось, подписка сохранена для повтора",
                        renewAttempts=latest.renew_attempts,
                        maxAttempts=MAX_RENEW_ATTEMPTS,
                        lastChargeStatus=latest.last_charge_status,
                    )
                    trace.finish("Подписка истекла, ожидается повтор renew")
                    return SubscriptionStatusResponse(
                        active=False,
                        expiredAndCleared=False,
                        remainingMs=0,
                        refundAmount=0,
                        subscription=latest,
                        autoRenew=latest.auto_renew,
                        message=(
                            "Подписка истекла, автопродление не удалось "
                            f"(попытка {latest.renew_attempts}/{MAX_RENEW_ATTEMPTS})"
                        ),
                        logs=trace.logs,
                        details=trace.details,
                    )

            self._firebase.clear_user_subscription(user_id)
            trace.info("expired_cleared", "Подписка истекла и очищена")
            trace.finish("Подписка неактивна")
            return SubscriptionStatusResponse(
                active=False,
                expiredAndCleared=True,
                remainingMs=0,
                refundAmount=0,
                subscription=None,
                message="Подписка истекла и была очищена",
                logs=trace.logs,
                details=trace.details,
            )

        if self._firebase.needs_migration(subscription, user):
            normalized = subscription.model_copy(
                update={
                    "is_active": True,
                    "updated_at_ms": now_ms,
                    "customer_key": subscription.customer_key or user_id,
                }
            )
            self._firebase.set_user_subscription(user_id, normalized)
            subscription = normalized
            trace.info("migrated", "Legacy-поля подписки нормализованы")

        refund = self._calc_refund_amount(subscription)
        trace.set_detail("refundAmount", refund)
        trace.finish("Подписка активна")
        return SubscriptionStatusResponse(
            active=True,
            expiredAndCleared=False,
            remainingMs=remaining,
            refundAmount=refund,
            subscription=subscription,
            autoRenew=subscription.auto_renew,
            message="Подписка активна",
            logs=trace.logs,
            details=trace.details,
        )

    async def _try_renew_user(
        self,
        user_id: str,
        subscription: SubscriptionData,
        trace: Optional[OperationTrace] = None,
    ) -> Optional[SubscriptionData]:
        local = trace or OperationTrace("auto_renew", userId=user_id)
        if user_id in _renew_in_flight:
            local.warning("renew_in_process", "Автопродление уже выполняется в этом процессе")
            return None
        if not self._firebase.try_acquire_renew_lock(user_id):
            local.warning("renew_locked", "Автопродление уже выполняется")
            return None
        _renew_in_flight.add(user_id)
        try:
            return await self._try_renew_user_locked(user_id, subscription, local)
        finally:
            _renew_in_flight.discard(user_id)

    async def _try_renew_user_locked(
        self,
        user_id: str,
        subscription: SubscriptionData,
        local: OperationTrace,
    ) -> Optional[SubscriptionData]:
        if subscription.renew_attempts >= MAX_RENEW_ATTEMPTS:
            local.warning(
                "max_attempts",
                "Достигнут лимит попыток автопродления",
                attempts=subscription.renew_attempts,
            )
            return None

        rebill_id = subscription.rebill_id
        if not rebill_id and subscription.customer_key:
            rebill_id = await self._resolve_rebill_id(
                payment_state={},
                user_id=subscription.customer_key or user_id,
                payment_id=subscription.payment_id,
                is_debug=subscription.is_debug,
                trace=local,
            )

        if not rebill_id:
            local.warning("no_rebill", "Нет RebillId — автопродление невозможно")
            failed = subscription.model_copy(
                update={
                    "renew_attempts": subscription.renew_attempts + 1,
                    "last_charge_status": "NO_REBILL_ID",
                    "last_charge_at_ms": int(time.time() * 1000),
                    "auto_renew": False,
                }
            )
            self._firebase.set_user_subscription(user_id, failed)
            return None

        duration_days = subscription.duration_days or max(
            (subscription.date_end - subscription.date_start) // DAY_MS,
            1,
        )
        period_ms = (
            subscription.duration_ms
            if subscription.duration_ms > 0
            else duration_days * DAY_MS
        )
        amount = subscription.amount
        if amount <= 0:
            local.error("invalid_amount", "Сумма автопродления некорректна", amount=amount)
            return None

        order_id = f"renew-{user_id[:8]}-{uuid.uuid4().hex[:10]}"
        local.info(
            "renew_init_start",
            "Init автопродления",
            orderId=order_id,
            amount=amount,
            durationDays=duration_days,
            durationMs=period_ms,
            rebillId=rebill_id,
            isDebug=subscription.is_debug,
        )
        try:
            init_data = await self._tinkoff.init_payment(
                amount=amount,
                order_id=order_id,
                description=f"Автопродление: {subscription.name}",
                customer_key=None,
                recurrent=False,
                is_debug=subscription.is_debug,
            )
            local.set_detail("renewInitRaw", init_data)
            if not init_data.get("Success"):
                raise TinkoffApiError(
                    str(init_data.get("Message") or "Init renew failed"),
                    code=str(init_data.get("ErrorCode") or "TINKOFF_RENEW_INIT"),
                )
            payment_id = str(init_data.get("PaymentId", "") or "")
            if not payment_id:
                raise TinkoffApiError("Empty PaymentId on renew Init", code="TINKOFF_RENEW_INIT")
            local.info("renew_init_ok", "Init автопродления успешен", paymentId=payment_id)

            charge_data = await self._tinkoff.charge(
                payment_id=payment_id,
                rebill_id=rebill_id,
                is_debug=subscription.is_debug,
            )
            local.set_detail("renewChargeRaw", charge_data)
            status = str(charge_data.get("Status", "") or "")
            local.info(
                "renew_charge_response",
                "Ответ Charge",
                success=bool(charge_data.get("Success")),
                status=status,
            )
            if not charge_data.get("Success") or status not in {"CONFIRMED", "AUTHORIZED"}:
                raise TinkoffApiError(
                    str(charge_data.get("Message") or f"Charge status={status}"),
                    code=str(charge_data.get("ErrorCode") or "TINKOFF_CHARGE_FAILED"),
                )

            now = int(time.time() * 1000)
            base_end = max(subscription.date_end, now)
            new_end = base_end + period_ms
            renewed = subscription.model_copy(
                update={
                    "payment_id": payment_id,
                    "date_start": now if subscription.date_end <= now else subscription.date_start,
                    "date_end": new_end,
                    "rebill_id": rebill_id,
                    "auto_renew": True,
                    "is_active": True,
                    "updated_at_ms": now,
                    "last_charge_at_ms": now,
                    "last_charge_status": status,
                    "renew_attempts": 0,
                    "customer_key": subscription.customer_key or user_id,
                    "duration_days": duration_days,
                    "duration_ms": subscription.duration_ms,
                }
            )
            self._firebase.set_user_subscription(user_id, renewed)
            local.info(
                "renew_firebase_updated",
                "Подписка продлена в Firebase",
                paymentId=payment_id,
                dateEnd=new_end,
                status=status,
            )
            return renewed
        except TinkoffApiError as exc:
            local.error("renew_failed", exc.message, errorCode=exc.code)
            failed = subscription.model_copy(
                update={
                    "renew_attempts": subscription.renew_attempts + 1,
                    "last_charge_status": exc.code,
                    "last_charge_at_ms": int(time.time() * 1000),
                }
            )
            self._firebase.set_user_subscription(user_id, failed)
            return None

    def bootstrap_subscriptions(self) -> BootstrapResult:
        trace = OperationTrace("bootstrap_subscriptions")
        result = BootstrapResult()
        now_ms = int(time.time() * 1000)

        for user_id, data in self._firebase.list_users_with_subscription():
            result.scanned += 1
            subscription = self._firebase.parse_subscription(data, fallback_user_id=user_id)
            if subscription is None:
                result.invalid += 1
                self._firebase.clear_user_subscription(user_id)
                trace.warning("invalid_cleared", "Невалидная подписка очищена", userId=user_id)
                continue

            if subscription.date_end <= now_ms:
                result.expired += 1
                if self._firebase.needs_migration(subscription, data):
                    self._firebase.set_user_subscription(
                        user_id,
                        subscription.model_copy(
                            update={
                                "customer_key": subscription.customer_key or user_id,
                                "updated_at_ms": now_ms,
                            }
                        ),
                    )
                    result.migrated += 1
                    trace.info("expired_migrated", "Просроченная legacy-подписка нормализована", userId=user_id)
                else:
                    trace.info("expired_tracked", "Просроченная подписка будет обработана cycle", userId=user_id)
                continue

            migrated = self._firebase.needs_migration(subscription, data)
            normalized = subscription.model_copy(
                update={
                    "is_active": True,
                    "id_user": subscription.id_user or user_id,
                    "customer_key": subscription.customer_key or user_id,
                    "updated_at_ms": now_ms if migrated else subscription.updated_at_ms,
                }
            )
            if migrated or not subscription.is_active:
                self._firebase.set_user_subscription(user_id, normalized)
                result.migrated += 1
                trace.info("active_migrated", "Активная подписка нормализована", userId=user_id)
            result.active += 1

        result.logs = trace.logs
        result.details = {
            **trace.details,
            "scanned": result.scanned,
            "active": result.active,
            "expired": result.expired,
            "migrated": result.migrated,
            "invalid": result.invalid,
        }
        trace.finish(
            "Bootstrap завершён",
            scanned=result.scanned,
            active=result.active,
            expired=result.expired,
            migrated=result.migrated,
            invalid=result.invalid,
        )
        result.logs = trace.logs
        return result

    async def process_subscription_cycle(self) -> RenewCycleResult:
        trace = OperationTrace("subscription_cycle")
        result = RenewCycleResult()
        now_ms = int(time.time() * 1000)

        for user_id, data in self._firebase.list_users_with_subscription():
            result.checked += 1
            subscription = self._firebase.parse_subscription(data, fallback_user_id=user_id)
            if subscription is None:
                self._firebase.clear_user_subscription(user_id)
                result.cleared += 1
                trace.warning("cleared_invalid", "Очищена невалидная подписка", userId=user_id)
                continue

            if subscription.date_end > now_ms:
                result.skipped += 1
                continue

            trace.info(
                "due_user",
                "Подписка истекла, обработка",
                userId=user_id,
                autoRenew=subscription.auto_renew,
                hasRebillId=bool(subscription.rebill_id),
            )

            if subscription.auto_renew:
                renewed = await self._try_renew_user(user_id, subscription, trace=trace)
                if renewed:
                    result.renewed += 1
                    continue
                result.failed += 1
                latest = self._firebase.parse_subscription(
                    self._firebase.get_user(user_id) or {},
                    fallback_user_id=user_id,
                )
                if latest is None or latest.renew_attempts >= MAX_RENEW_ATTEMPTS or not latest.rebill_id:
                    self._firebase.clear_user_subscription(user_id)
                    result.cleared += 1
                    trace.warning("cleared_after_fail", "Подписка снята после неудачного renew", userId=user_id)
                continue

            self._firebase.clear_user_subscription(user_id)
            result.cleared += 1
            trace.info("cleared_no_autorenew", "Подписка снята без автопродления", userId=user_id)

        trace.finish(
            "Cycle завершён",
            checked=result.checked,
            renewed=result.renewed,
            cleared=result.cleared,
            failed=result.failed,
            skipped=result.skipped,
        )
        result.logs = trace.logs
        result.details = {
            **trace.details,
            "checked": result.checked,
            "renewed": result.renewed,
            "cleared": result.cleared,
            "failed": result.failed,
            "skipped": result.skipped,
        }
        return result

    @staticmethod
    def _calc_refund_amount(subscription: SubscriptionData) -> int:
        now_ms = int(time.time() * 1000)
        total_ms = max(subscription.date_end - subscription.date_start, 0)
        remain_ms = max(subscription.date_end - now_ms, 0)
        if total_ms <= 0 or remain_ms <= 0:
            return 0

        if subscription.duration_days > 0:
            total_days = subscription.duration_days
        else:
            total_days = max(total_ms // DAY_MS, 1)

        remain_days = remain_ms // DAY_MS
        if remain_days <= 0:
            return 0
        if remain_days >= total_days:
            return subscription.amount
        return round(subscription.amount / total_days * remain_days)

    @staticmethod
    def _init_fail(
        trace: OperationTrace,
        code: str,
        message: str,
        *,
        amount: int = 0,
        order_id: str = "",
    ) -> InitPaymentResponse:
        trace.error("failed", message, errorCode=code)
        trace.finish("Init завершён с ошибкой", errorCode=code)
        return InitPaymentResponse(
            success=False,
            paymentId="",
            orderId=order_id,
            amount=amount,
            status="",
            paymentURL="",
            errorCode=code,
            message=message,
            logs=trace.logs,
            details=trace.details,
        )
