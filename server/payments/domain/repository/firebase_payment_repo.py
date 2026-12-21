from __future__ import annotations

import logging
import time
from typing import Any, Optional

from google.cloud.firestore_v1 import transactional

from payments.domain.models.schemas import PendingPayment, SubscriptionData
from payments.domain.services.firebase_client import get_firestore
from payments.domain.services.subscription_grant import build_extended_subscription
from payments.domain.services.value_parse import as_bool as _as_bool
from payments.domain.services.value_parse import as_int as _as_int
from payments.domain.services.value_parse import as_str as _as_str

RENEW_LOCK_TTL_MS = 120_000

logger = logging.getLogger(__name__)

USERS = "Users"
SUBSCRIPTIONS = "Subscriptions"
PENDING_PAYMENTS = "PendingPayments"

class FirebasePaymentRepository:
    def user_exists(self, user_id: str) -> bool:
        return get_firestore().collection(USERS).document(user_id).get().exists

    def get_subscription_plan(self, subscription_id: str) -> Optional[dict[str, Any]]:
        db = get_firestore()
        doc = db.collection(SUBSCRIPTIONS).document(subscription_id).get()
        if doc.exists:
            data = doc.to_dict() or {}
            data.setdefault("id", subscription_id)
            return data

        return None

    def list_subscription_plans(self) -> list[dict[str, Any]]:
        plans: list[dict[str, Any]] = []
        for snap in get_firestore().collection(SUBSCRIPTIONS).stream():
            data = snap.to_dict() or {}
            data.setdefault("id", snap.id)
            if _as_int(data.get("durationDays")) <= 0 and _as_int(data.get("amount")) <= 0:
                continue
            plans.append(data)
        plans.sort(key=lambda p: (_as_int(p.get("durationDays")), _as_int(p.get("amount"))))
        return plans

    def find_user_by_email(self, email: str) -> Optional[tuple[str, dict[str, Any]]]:
        """Ищет Users по полю email (точное совпадение + lower)."""
        needle = (email or "").strip()
        if not needle or "@" not in needle:
            return None
        variants = [needle]
        lower = needle.lower()
        if lower not in variants:
            variants.append(lower)

        db = get_firestore()
        for variant in variants:
            snaps = list(
                db.collection(USERS).where("email", "==", variant).limit(5).stream()
            )
            if snaps:
                snap = snaps[0]
                return snap.id, snap.to_dict() or {}
        return None

    def grant_manual_subscription(
        self,
        *,
        user_id: str,
        plan: dict[str, Any],
    ) -> SubscriptionData:
        """Ручная выдача тарифа (без Tinkoff). autoRenew=False — нет карты."""
        now = int(time.time() * 1000)
        plan_id = _as_str(plan.get("id"))
        duration_days = max(_as_int(plan.get("durationDays")), 1)
        amount = _as_int(plan.get("amount"))
        name = _as_str(plan.get("name"), "Подписка")
        subscription = SubscriptionData(
            idSubscription=plan_id,
            idUser=user_id,
            paymentId=f"manual_{now}",
            dateStart=now,
            dateEnd=now + duration_days * 24 * 60 * 60 * 1000,
            amount=amount,
            name=name,
            durationDays=duration_days,
            isActive=True,
            updatedAtMs=now,
            rebillId="",
            autoRenew=False,
            customerKey=user_id,
            lastChargeAtMs=now,
            lastChargeStatus="MANUAL_GRANT",
            renewAttempts=0,
            isDebug=False,
            durationMs=0,
        )
        self.set_user_subscription(user_id, subscription)
        return subscription

    def grant_or_extend_days(
        self,
        *,
        user_id: str,
        days: int,
        name: str = "Промокод",
        payment_id: Optional[str] = None,
        user_data: Optional[dict[str, Any]] = None,
        last_charge_status: str = "PROMO_GRANT",
        now_ms: Optional[int] = None,
    ) -> SubscriptionData:
        """Начисляет дни премиума: к активной подписке или новой, если её нет/истекла."""
        now = now_ms if now_ms is not None else int(time.time() * 1000)
        raw = user_data if user_data is not None else self.get_user(user_id) or {}
        existing = self.parse_subscription(raw, fallback_user_id=user_id)
        pid = payment_id or f"manual_promo_{now}"
        subscription = build_extended_subscription(
            existing,
            user_id=user_id,
            extra_days=days,
            now_ms=now,
            payment_id=pid,
            name=name,
            last_charge_status=last_charge_status,
        )
        self.set_user_subscription(user_id, subscription)
        return subscription

    def link_telegram_account(
        self,
        user_id: str,
        *,
        chat_id: int = 0,
        username: str = "",
        telegram_user_id: int = 0,
        user_data: Optional[dict[str, Any]] = None,
    ) -> None:
        """Тихо привязывает Telegram к Users/{uid} для будущих сценариев."""
        if not user_id:
            return
        payload: dict[str, Any] = {}
        if chat_id:
            payload["telegramChatId"] = int(chat_id)
        if telegram_user_id:
            payload["telegramUserId"] = int(telegram_user_id)
        nick = (username or "").strip().lstrip("@")
        if nick:
            payload["telegramUsername"] = nick
            raw = user_data if user_data is not None else self.get_user(user_id) or {}
            existing_nick = str(raw.get("telegramNick") or "").strip()
            if not existing_nick:
                payload["telegramNick"] = f"@{nick}"
        if not payload:
            return
        get_firestore().collection(USERS).document(user_id).set(payload, merge=True)
        logger.info("Linked telegram user=%s chat=%s", user_id, chat_id)

    def set_subscription_end_date(
        self,
        *,
        user_id: str,
        date_end_ms: int,
        user_data: Optional[dict[str, Any]] = None,
    ) -> SubscriptionData:
        """Меняет только dateEnd. Если подписки нет — создаёт ручную до этой даты."""
        now = int(time.time() * 1000)
        raw = user_data if user_data is not None else self.get_user(user_id) or {}
        existing = self.parse_subscription(raw, fallback_user_id=user_id)
        is_active = date_end_ms > now
        if existing is not None:
            duration_days = existing.duration_days
            if existing.date_start > 0 and date_end_ms > existing.date_start:
                duration_days = max(
                    (date_end_ms - existing.date_start) // (24 * 60 * 60 * 1000),
                    1,
                )
            subscription = existing.model_copy(
                update={
                    "date_end": date_end_ms,
                    "duration_days": duration_days,
                    "is_active": is_active,
                    "updated_at_ms": now,
                    "last_charge_status": "MANUAL_DATE",
                }
            )
        else:
            subscription = SubscriptionData(
                idSubscription="manual",
                idUser=user_id,
                paymentId=f"manual_date_{now}",
                dateStart=now,
                dateEnd=date_end_ms,
                amount=0,
                name="Ручная (дата)",
                durationDays=max((date_end_ms - now) // (24 * 60 * 60 * 1000), 1),
                isActive=is_active,
                updatedAtMs=now,
                rebillId="",
                autoRenew=False,
                customerKey=user_id,
                lastChargeAtMs=now,
                lastChargeStatus="MANUAL_DATE",
                renewAttempts=0,
                isDebug=False,
                durationMs=0,
            )
        self.set_user_subscription(user_id, subscription)
        return subscription

    def save_pending_payment(self, pending: PendingPayment) -> None:
        get_firestore().collection(PENDING_PAYMENTS).document(pending.payment_id).set(
            pending.to_firestore()
        )

    def get_pending_payment(self, payment_id: str) -> Optional[PendingPayment]:
        doc = get_firestore().collection(PENDING_PAYMENTS).document(str(payment_id)).get()
        if not doc.exists:
            return None
        return PendingPayment.from_firestore(doc.to_dict() or {})

    def delete_pending_payment(self, payment_id: str) -> None:
        get_firestore().collection(PENDING_PAYMENTS).document(str(payment_id)).delete()

    def list_pending_payments_for_user(self, user_id: str) -> list[PendingPayment]:
        """Свежие pending платежи пользователя (новые первыми)."""
        docs = (
            get_firestore()
            .collection(PENDING_PAYMENTS)
            .where("userId", "==", str(user_id))
            .stream()
        )
        items: list[PendingPayment] = []
        for doc in docs:
            data = doc.to_dict() or {}
            if "paymentId" not in data:
                data["paymentId"] = doc.id
            items.append(PendingPayment.from_firestore(data))
        items.sort(key=lambda p: p.created_at_ms, reverse=True)
        return items

    def get_user(self, user_id: str) -> Optional[dict[str, Any]]:
        doc = get_firestore().collection(USERS).document(user_id).get()
        if not doc.exists:
            return None
        return doc.to_dict() or {}

    def try_acquire_renew_lock(
        self,
        user_id: str,
        *,
        ttl_ms: int = RENEW_LOCK_TTL_MS,
    ) -> bool:
        """Один Charge на пользователя: Firestore lock на ttl_ms."""
        db = get_firestore()
        ref = db.collection(USERS).document(user_id)
        now = int(time.time() * 1000)

        @transactional
        def _acquire(transaction) -> bool:
            snap = ref.get(transaction=transaction)
            data = snap.to_dict() or {}
            until = _as_int(data.get("renewLockUntilMs"))
            if until > now:
                return False
            transaction.set(
                ref,
                {"renewLockUntilMs": now + ttl_ms},
                merge=True,
            )
            return True

        try:
            return bool(_acquire(db.transaction()))
        except Exception:
            logger.exception("Failed to acquire renew lock user=%s", user_id)
            return False

    def set_user_subscription(self, user_id: str, subscription: SubscriptionData) -> None:
        now = int(time.time() * 1000)
        payload = subscription.model_copy(
            update={
                "is_active": True,
                "updated_at_ms": now,
            }
        )
        get_firestore().collection(USERS).document(user_id).set(
            {
                "subscription": payload.model_dump(by_alias=True),
                "subscriptionActive": True,
                "subscriptionDateEnd": payload.date_end,
                "subscriptionAutoRenew": payload.auto_renew,
            },
            merge=True,
        )
        logger.info(
            "Subscription set user=%s end=%s payment=%s autoRenew=%s rebill=%s",
            user_id,
            payload.date_end,
            payload.payment_id,
            payload.auto_renew,
            bool(payload.rebill_id),
        )

    def clear_user_subscription(self, user_id: str) -> None:
        get_firestore().collection(USERS).document(user_id).set(
            {
                "subscription": None,
                "subscriptionActive": False,
                "subscriptionDateEnd": 0,
                "subscriptionAutoRenew": False,
            },
            merge=True,
        )
        logger.info("Subscription cleared for user %s", user_id)

    def list_users_with_subscription(self) -> list[tuple[str, dict[str, Any]]]:
        """Только users с subscriptionActive=true (не полный scan Users)."""
        result: list[tuple[str, dict[str, Any]]] = []
        snaps = (
            get_firestore()
            .collection(USERS)
            .where("subscriptionActive", "==", True)
            .stream()
        )
        for snap in snaps:
            data = snap.to_dict() or {}
            result.append((snap.id, data))
        return result

    @classmethod
    def parse_subscription(
        cls,
        data: dict[str, Any],
        *,
        fallback_user_id: str = "",
    ) -> Optional[SubscriptionData]:
        sub = data.get("subscription")
        if not isinstance(sub, dict) or not sub:
            return None

        date_start = _as_int(sub.get("dateStart"))
        date_end = _as_int(sub.get("dateEnd"))
        if date_end <= 0:
            return None

        duration_days = _as_int(sub.get("durationDays"))
        if duration_days <= 0 and date_start > 0 and date_end > date_start:
            duration_days = max((date_end - date_start) // (24 * 60 * 60 * 1000), 1)

        is_active = sub.get("isActive")
        if is_active is None:
            is_active = date_end > int(time.time() * 1000)
        else:
            is_active = bool(is_active)


        auto_renew = sub.get("autoRenew")
        if auto_renew is None:
            auto_renew = True
        else:
            auto_renew = _as_bool(auto_renew, True)

        customer_key = _as_str(sub.get("customerKey") or fallback_user_id or sub.get("idUser"))

        return SubscriptionData(
            idSubscription=_as_str(sub.get("idSubscription")),
            idUser=_as_str(sub.get("idUser") or fallback_user_id),
            paymentId=_as_str(sub.get("paymentId")),
            dateStart=date_start,
            dateEnd=date_end,
            amount=_as_int(sub.get("amount")),
            name=_as_str(sub.get("name"), "Подписка"),
            durationDays=duration_days,
            isActive=is_active,
            updatedAtMs=_as_int(sub.get("updatedAtMs")),
            rebillId=_as_str(sub.get("rebillId")),
            autoRenew=auto_renew,
            customerKey=customer_key,
            lastChargeAtMs=_as_int(sub.get("lastChargeAtMs")),
            lastChargeStatus=_as_str(sub.get("lastChargeStatus")),
            renewAttempts=_as_int(sub.get("renewAttempts")),
            isDebug=_as_bool(sub.get("isDebug"), False),
            durationMs=_as_int(sub.get("durationMs")),
        )

    @staticmethod
    def subscription_from_user_data(data: dict[str, Any]) -> Optional[SubscriptionData]:
        return FirebasePaymentRepository.parse_subscription(data)

    @staticmethod
    def build_subscription(
        *,
        pending: PendingPayment,
        payment_id: str,
        rebill_id: str = "",
        now_ms: Optional[int] = None,
    ) -> SubscriptionData:
        now = now_ms or int(time.time() * 1000)
        if pending.duration_ms > 0:
            end = now + pending.duration_ms
        else:
            end = now + pending.duration_days * 24 * 60 * 60 * 1000
        return SubscriptionData(
            idSubscription=pending.subscription_id,
            idUser=pending.user_id,
            paymentId=str(payment_id),
            dateStart=now,
            dateEnd=end,
            amount=pending.amount,
            name=pending.name,
            durationDays=pending.duration_days,
            isActive=True,
            updatedAtMs=now,
            rebillId=rebill_id,
            autoRenew=True,
            customerKey=pending.user_id,
            lastChargeAtMs=now,
            lastChargeStatus="CONFIRMED",
            renewAttempts=0,
            isDebug=pending.is_debug,
            durationMs=pending.duration_ms,
        )

    def needs_migration(self, subscription: SubscriptionData, raw_user: dict[str, Any]) -> bool:
        sub = raw_user.get("subscription")
        if not isinstance(sub, dict):
            return True
        missing_fields = (
            "isActive" not in sub
            or "durationDays" not in sub
            or "updatedAtMs" not in sub
            or "autoRenew" not in sub
            or "customerKey" not in sub
            or "subscriptionActive" not in raw_user
            or "subscriptionDateEnd" not in raw_user
        )
        return missing_fields
