from __future__ import annotations

import logging
import re
import time
from typing import Optional

from payments.domain.repository.firebase_payment_repo import FirebasePaymentRepository
from promos.domain.models.promo import PromoActivation, PromoCode, PromoResult
from promos.domain.repository.promo_repo import FirestorePromoRepository, PromoRepository

logger = logging.getLogger(__name__)

_CODE_RE = re.compile(r"^[A-Z0-9][A-Z0-9_-]{1,31}$")
_MAX_DAYS = 3650


def normalize_promo_code(raw: str) -> str:
    return (raw or "").strip().upper()


def parse_positive_days(raw: str) -> Optional[int]:
    text = (raw or "").strip().replace(" ", "")
    if not text.isdigit():
        return None
    value = int(text)
    if value < 1 or value > _MAX_DAYS:
        return None
    return value


class PromoService:
    def __init__(
        self,
        repo: Optional[PromoRepository] = None,
        firebase: Optional[FirebasePaymentRepository] = None,
        *,
        now_ms_provider=None,
    ) -> None:
        self._repo = repo or FirestorePromoRepository()
        self._firebase = firebase or FirebasePaymentRepository()
        self._now_ms = now_ms_provider or (lambda: int(time.time() * 1000))

    def purge_invalid(self) -> int:
        now = self._now_ms()
        removed = 0
        for promo in self._repo.list_all():
            if promo.is_valid_at(now):
                continue
            self._repo.delete(promo.code)
            removed += 1
            logger.info(
                "Purged invalid promo code=%s active=%s expires=%s",
                promo.code,
                promo.active,
                promo.expires_at_ms,
            )
        return removed

    def create_promo(
        self,
        raw_code: str,
        *,
        active_days: int,
        bonus_days: int,
        created_by_chat_id: int = 0,
        created_by_username: str = "",
    ) -> PromoResult:
        purged = self.purge_invalid()
        code = normalize_promo_code(raw_code)
        if not _CODE_RE.match(code):
            return PromoResult.fail(
                "INVALID_CODE",
                "Некорректный промокод. Используйте латиницу, цифры, _ или - (2–32 символа).",
                purged=purged,
            )
        if active_days < 1 or active_days > _MAX_DAYS:
            return PromoResult.fail("INVALID_ACTIVE_DAYS", "Срок действия — целое число дней от 1 до 3650.")
        if bonus_days < 1 or bonus_days > _MAX_DAYS:
            return PromoResult.fail("INVALID_BONUS_DAYS", "Дни подписки — целое число от 1 до 3650.")

        existing = self._repo.get(code)
        now = self._now_ms()
        if existing is not None and existing.is_valid_at(now):
            return PromoResult.fail(
                "ALREADY_EXISTS",
                f"Промокод «{code}» уже существует и ещё действует.",
                promo=existing,
                purged=purged,
            )
        if existing is not None:
            self._repo.delete(code)

        promo = PromoCode(
            code=code,
            bonus_days=bonus_days,
            expires_at_ms=now + active_days * 24 * 60 * 60 * 1000,
            created_at_ms=now,
            active=True,
            activations_count=0,
            created_by_chat_id=created_by_chat_id,
            created_by_username=created_by_username or "",
        )
        self._repo.save(promo)
        return PromoResult.success(
            f"Промокод «{code}» создан.",
            promo=promo,
            purged=purged,
        )

    def list_active(self) -> tuple[list[PromoCode], int]:
        purged = self.purge_invalid()
        now = self._now_ms()
        items = [item for item in self._repo.list_all() if item.is_valid_at(now)]
        items.sort(key=lambda item: item.created_at_ms, reverse=True)
        return items, purged

    def cancel_promo(self, raw_code: str) -> PromoResult:
        purged = self.purge_invalid()
        code = normalize_promo_code(raw_code)
        promo = self._repo.get(code)
        now = self._now_ms()
        if promo is None or not promo.is_valid_at(now):
            return PromoResult.fail(
                "PROMO_NOT_FOUND",
                f"Активный промокод «{code}» не найден.",
                purged=purged,
            )
        promo.active = False
        promo.cancelled_at_ms = now
        self._repo.delete(code)
        return PromoResult.success(
            f"Промокод «{code}» отменён.",
            promo=promo,
            purged=purged,
        )

    def activate(
        self,
        *,
        email: str,
        raw_code: str,
        telegram_chat_id: int = 0,
        telegram_username: str = "",
        telegram_user_id: int = 0,
    ) -> PromoResult:
        code = normalize_promo_code(raw_code)
        if not _CODE_RE.match(code):
            return PromoResult.fail(
                "INVALID_CODE",
                "Некорректный промокод. Проверьте написание и попробуйте снова.",
            )

        now = self._now_ms()
        promo = self._repo.get(code)
        if promo is None:
            return PromoResult.fail("PROMO_NOT_FOUND", "Промокод не найден.")
        if not promo.active:
            self._repo.delete(code)
            return PromoResult.fail("PROMO_CANCELLED", "Промокод отменён и больше не принимается.")
        if promo.expires_at_ms <= now:
            self._repo.delete(code)
            return PromoResult.fail("PROMO_EXPIRED", "Срок действия промокода истёк.")

        try:
            found = self._firebase.find_user_by_email(email)
        except Exception:
            logger.exception("find_user_by_email failed email=%s", email)
            return PromoResult.fail(
                "LOOKUP_FAILED",
                "Не удалось найти пользователя. Попробуйте позже.",
            )
        if found is None:
            return PromoResult.fail(
                "USER_NOT_FOUND",
                f"Пользователь с email «{email}» не найден. Укажите почту из приложения.",
            )

        user_id, user_data = found
        stored_email = str(user_data.get("email") or email)
        existing = self._firebase.parse_subscription(user_data, fallback_user_id=user_id)
        had_premium = existing is not None and existing.date_end > now

        if self._repo.has_activation(code, user_id):
            return PromoResult.fail(
                "ALREADY_ACTIVATED",
                "Этот промокод уже активирован для вашего аккаунта.",
            )

        activation = PromoActivation(
            code=code,
            user_id=user_id,
            email=stored_email,
            activated_at_ms=now,
            bonus_days=promo.bonus_days,
            telegram_chat_id=telegram_chat_id,
            telegram_username=telegram_username or "",
        )
        if not self._repo.create_activation_if_absent(activation):
            return PromoResult.fail(
                "ALREADY_ACTIVATED",
                "Этот промокод уже активирован для вашего аккаунта.",
            )

        try:
            subscription = self._firebase.grant_or_extend_days(
                user_id=user_id,
                days=promo.bonus_days,
                name=f"Промокод {code}",
                payment_id=f"manual_promo_{code}_{now}",
                last_charge_status="PROMO_GRANT",
                now_ms=now,
            )
        except Exception:
            logger.exception("promo grant failed code=%s user=%s", code, user_id)
            self._repo.delete_activation(code, user_id)
            return PromoResult.fail(
                "GRANT_FAILED",
                "Не удалось начислить дни подписки. Попробуйте позже.",
            )

        activation.date_end_after = subscription.date_end
        self._finish_activation(
            activation,
            user_id=user_id,
            user_data=user_data,
            telegram_chat_id=telegram_chat_id,
            telegram_username=telegram_username,
            telegram_user_id=telegram_user_id,
        )

        return PromoResult.success(
            "Промокод активирован.",
            promo=promo,
            subscription=subscription,
            details={
                "userId": user_id,
                "email": stored_email,
                "hadPremium": had_premium,
                "bonusDays": promo.bonus_days,
            },
        )

    def _finish_activation(
        self,
        activation: PromoActivation,
        *,
        user_id: str,
        user_data: dict,
        telegram_chat_id: int,
        telegram_username: str,
        telegram_user_id: int,
    ) -> None:
        """Дни уже начислены. Сбой учёта не откатывает подписку и не снимает активацию."""
        try:
            self._repo.save_activation(activation)
        except Exception:
            logger.exception("promo activation update failed code=%s", activation.code)
        try:
            self._firebase.link_telegram_account(
                user_id,
                chat_id=telegram_chat_id,
                username=telegram_username,
                telegram_user_id=telegram_user_id,
                user_data=user_data,
            )
        except Exception:
            logger.exception("promo telegram link failed user=%s", user_id)
        try:
            self._repo.increment_activations(activation.code)
        except Exception:
            logger.exception("promo counter increment failed code=%s", activation.code)

    def peek(self, raw_code: str) -> Optional[PromoCode]:
        return self._repo.get(normalize_promo_code(raw_code))
