import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from payments.domain.models.schemas import SubscriptionData
from payments.domain.services.subscription_grant import (
    DAY_MS,
    build_extended_subscription,
    is_premium_active,
)


NOW = 1_700_000_000_000


def _sub(*, date_end: int, date_start: int = NOW - 10 * DAY_MS) -> SubscriptionData:
    return SubscriptionData(
        idSubscription="plan",
        idUser="uid-1",
        paymentId="pay-1",
        dateStart=date_start,
        dateEnd=date_end,
        amount=79900,
        name="3 Месяца",
        durationDays=90,
        isActive=date_end > NOW,
        updatedAtMs=NOW,
        rebillId="rebill",
        autoRenew=True,
        customerKey="uid-1",
        lastChargeAtMs=NOW,
        lastChargeStatus="CONFIRMED",
        renewAttempts=0,
        isDebug=False,
        durationMs=0,
    )


class SubscriptionGrantTests(unittest.TestCase):
    def test_no_premium_starts_from_now(self):
        sub = build_extended_subscription(
            None,
            user_id="uid-1",
            extra_days=14,
            now_ms=NOW,
            payment_id="manual_promo_1",
            name="Промокод TEST",
        )
        self.assertTrue(is_premium_active(sub, now_ms=NOW))
        self.assertEqual(sub.date_start, NOW)
        self.assertEqual(sub.date_end, NOW + 14 * DAY_MS)
        self.assertEqual(sub.duration_days, 14)
        self.assertFalse(sub.auto_renew)
        self.assertEqual(sub.last_charge_status, "PROMO_GRANT")
        self.assertTrue(sub.payment_id.startswith("manual_"))

    def test_active_premium_adds_days_to_existing_end(self):
        existing = _sub(date_end=NOW + 5 * DAY_MS)
        sub = build_extended_subscription(
            existing,
            user_id="uid-1",
            extra_days=10,
            now_ms=NOW,
            payment_id="manual_promo_1",
            name="Промокод TEST",
        )
        self.assertEqual(sub.date_end, NOW + 15 * DAY_MS)
        self.assertEqual(sub.date_start, existing.date_start)
        self.assertEqual(sub.duration_days, 90)
        self.assertEqual(sub.duration_ms, 0)
        self.assertTrue(sub.auto_renew)
        self.assertEqual(sub.rebill_id, "rebill")
        self.assertEqual(sub.payment_id, "pay-1")
        self.assertEqual(sub.amount, 79900)

    def test_expired_premium_starts_from_now_not_from_old_end(self):
        existing = _sub(date_end=NOW - DAY_MS)
        sub = build_extended_subscription(
            existing,
            user_id="uid-1",
            extra_days=7,
            now_ms=NOW,
            payment_id="manual_promo_1",
            name="Промокод TEST",
        )
        self.assertEqual(sub.date_start, NOW)
        self.assertEqual(sub.date_end, NOW + 7 * DAY_MS)
        self.assertFalse(sub.auto_renew)
        self.assertTrue(is_premium_active(sub, now_ms=NOW))
        self.assertFalse(is_premium_active(existing, now_ms=NOW))

    def test_expired_demo_equivalent_no_subscription_is_premium_after_grant(self):
        """Клиент считает демо по createDate; бэкенд даёт премиум через dateEnd."""
        sub = build_extended_subscription(
            None,
            user_id="uid-demo-expired",
            extra_days=30,
            now_ms=NOW,
            payment_id="manual_promo_1",
            name="Промокод DEMO",
        )
        remaining_ms = sub.date_end - NOW
        self.assertGreater(remaining_ms, 0)
        self.assertTrue(sub.is_active)
        self.assertTrue(is_premium_active(sub, now_ms=NOW))


if __name__ == "__main__":
    unittest.main()
