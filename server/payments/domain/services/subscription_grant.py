from __future__ import annotations

from typing import Optional

from payments.domain.models.schemas import SubscriptionData

DAY_MS = 24 * 60 * 60 * 1000


def build_extended_subscription(
    existing: Optional[SubscriptionData],
    *,
    user_id: str,
    extra_days: int,
    now_ms: int,
    payment_id: str,
    name: str,
    last_charge_status: str = "PROMO_GRANT",
    id_subscription: str = "promo",
) -> SubscriptionData:
    """Та же схема Users.subscription, что и при оплате/ручной выдаче.

    Если премиум ещё активен — дни прибавляются к dateEnd.
    Если подписки нет или она истекла — новая активная подписка с now.
    """
    extra_ms = max(int(extra_days), 1) * DAY_MS
    if existing is not None and existing.date_end > now_ms:
        new_end = existing.date_end + extra_ms
        duration_days = existing.duration_days
        if existing.date_start > 0 and new_end > existing.date_start:
            duration_days = max((new_end - existing.date_start) // DAY_MS, 1)
        return existing.model_copy(
            update={
                "date_end": new_end,
                "duration_days": duration_days,
                "is_active": True,
                "updated_at_ms": now_ms,
                "last_charge_status": last_charge_status,
                "last_charge_at_ms": now_ms,
            }
        )
    return SubscriptionData(
        idSubscription=id_subscription,
        idUser=user_id,
        paymentId=payment_id,
        dateStart=now_ms,
        dateEnd=now_ms + extra_ms,
        amount=0,
        name=name,
        durationDays=max(int(extra_days), 1),
        isActive=True,
        updatedAtMs=now_ms,
        rebillId="",
        autoRenew=False,
        customerKey=user_id,
        lastChargeAtMs=now_ms,
        lastChargeStatus=last_charge_status,
        renewAttempts=0,
        isDebug=False,
        durationMs=0,
    )


def is_premium_active(
    subscription: Optional[SubscriptionData],
    *,
    now_ms: int,
) -> bool:
    return subscription is not None and subscription.date_end > now_ms
