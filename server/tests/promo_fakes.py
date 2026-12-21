from payments.domain.repository.firebase_payment_repo import FirebasePaymentRepository
from payments.domain.services.subscription_grant import build_extended_subscription

NOW = 1_760_000_000_000


class FakeFirebase:
    def __init__(self) -> None:
        self.users: dict[str, dict] = {}

    def add_user(self, user_id: str, **fields) -> None:
        self.users[user_id] = {"email": fields.get("email", f"{user_id}@mail.test"), **fields}

    def find_user_by_email(self, email: str):
        needle = (email or "").strip().lower()
        for uid, data in self.users.items():
            if str(data.get("email") or "").strip().lower() == needle:
                return uid, dict(data)
        return None

    def get_user(self, user_id: str):
        data = self.users.get(user_id)
        return dict(data) if data is not None else None

    def parse_subscription(self, data, *, fallback_user_id: str = ""):
        return FirebasePaymentRepository.parse_subscription(
            data, fallback_user_id=fallback_user_id
        )

    def grant_or_extend_days(
        self,
        *,
        user_id: str,
        days: int,
        name: str = "Промокод",
        payment_id=None,
        user_data=None,
        last_charge_status: str = "PROMO_GRANT",
        now_ms=None,
    ):
        now = now_ms if now_ms is not None else NOW
        raw = user_data if user_data is not None else self.get_user(user_id) or {}
        existing = self.parse_subscription(raw, fallback_user_id=user_id)
        sub = build_extended_subscription(
            existing,
            user_id=user_id,
            extra_days=days,
            now_ms=now,
            payment_id=payment_id or f"manual_promo_{now}",
            name=name,
            last_charge_status=last_charge_status,
        )
        self.set_user_subscription(user_id, sub)
        return sub

    def set_user_subscription(self, user_id: str, subscription) -> None:
        user = self.users.setdefault(user_id, {})
        payload = subscription.model_dump(by_alias=True)
        user["subscription"] = payload
        user["subscriptionActive"] = True
        user["subscriptionDateEnd"] = subscription.date_end
        user["subscriptionAutoRenew"] = subscription.auto_renew

    def link_telegram_account(
        self,
        user_id: str,
        *,
        chat_id: int = 0,
        username: str = "",
        telegram_user_id: int = 0,
        user_data=None,
    ) -> None:
        user = self.users.setdefault(user_id, {})
        if chat_id:
            user["telegramChatId"] = int(chat_id)
        if telegram_user_id:
            user["telegramUserId"] = int(telegram_user_id)
        nick = (username or "").strip().lstrip("@")
        if nick:
            user["telegramUsername"] = nick
            if not str(user.get("telegramNick") or "").strip():
                user["telegramNick"] = f"@{nick}"
