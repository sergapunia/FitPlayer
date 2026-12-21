from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any, Optional

from payments.domain.models.schemas import SubscriptionData
from payments.domain.services.value_parse import as_bool, as_int, as_str


@dataclass
class PromoCode:
    code: str
    bonus_days: int
    expires_at_ms: int
    created_at_ms: int
    active: bool = True
    activations_count: int = 0
    created_by_chat_id: int = 0
    created_by_username: str = ""
    cancelled_at_ms: int = 0

    def is_valid_at(self, now_ms: int) -> bool:
        return self.active and self.expires_at_ms > now_ms

    def to_firestore(self) -> dict[str, Any]:
        return {
            "code": self.code,
            "bonusDays": self.bonus_days,
            "expiresAtMs": self.expires_at_ms,
            "createdAtMs": self.created_at_ms,
            "active": self.active,
            "activationsCount": self.activations_count,
            "createdByChatId": self.created_by_chat_id,
            "createdByUsername": self.created_by_username,
            "cancelledAtMs": self.cancelled_at_ms,
        }

    @classmethod
    def from_firestore(cls, data: dict[str, Any], *, fallback_code: str = "") -> "PromoCode":
        return cls(
            code=as_str(data.get("code"), fallback_code).upper(),
            bonus_days=max(as_int(data.get("bonusDays")), 0),
            expires_at_ms=as_int(data.get("expiresAtMs")),
            created_at_ms=as_int(data.get("createdAtMs")),
            active=as_bool(data.get("active"), True),
            activations_count=max(as_int(data.get("activationsCount")), 0),
            created_by_chat_id=as_int(data.get("createdByChatId")),
            created_by_username=as_str(data.get("createdByUsername")),
            cancelled_at_ms=as_int(data.get("cancelledAtMs")),
        )


@dataclass
class PromoActivation:
    code: str
    user_id: str
    email: str
    activated_at_ms: int
    bonus_days: int
    telegram_chat_id: int = 0
    telegram_username: str = ""
    date_end_after: int = 0

    def to_firestore(self) -> dict[str, Any]:
        return {
            "code": self.code,
            "userId": self.user_id,
            "email": self.email,
            "activatedAtMs": self.activated_at_ms,
            "bonusDays": self.bonus_days,
            "telegramChatId": self.telegram_chat_id,
            "telegramUsername": self.telegram_username,
            "dateEndAfter": self.date_end_after,
        }

    @classmethod
    def from_firestore(cls, data: dict[str, Any]) -> "PromoActivation":
        return cls(
            code=as_str(data.get("code")).upper(),
            user_id=as_str(data.get("userId")),
            email=as_str(data.get("email")),
            activated_at_ms=as_int(data.get("activatedAtMs")),
            bonus_days=as_int(data.get("bonusDays")),
            telegram_chat_id=as_int(data.get("telegramChatId")),
            telegram_username=as_str(data.get("telegramUsername")),
            date_end_after=as_int(data.get("dateEndAfter")),
        )


@dataclass
class PromoResult:
    ok: bool
    code: str
    message: str
    promo: Optional[PromoCode] = None
    subscription: Optional[SubscriptionData] = None
    purged: int = 0
    details: dict[str, Any] = field(default_factory=dict)

    @classmethod
    def fail(
        cls,
        code: str,
        message: str,
        *,
        promo: Optional[PromoCode] = None,
        purged: int = 0,
        **details: Any,
    ) -> "PromoResult":
        return cls(
            ok=False,
            code=code,
            message=message,
            promo=promo,
            purged=purged,
            details=details,
        )

    @classmethod
    def success(
        cls,
        message: str,
        *,
        promo: Optional[PromoCode] = None,
        subscription: Optional[SubscriptionData] = None,
        purged: int = 0,
        details: Optional[dict[str, Any]] = None,
    ) -> "PromoResult":
        return cls(
            ok=True,
            code="OK",
            message=message,
            promo=promo,
            subscription=subscription,
            purged=purged,
            details=details or {},
        )
