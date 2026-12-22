import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from payments.domain.services.payment_service import PaymentService


class _FakeFirebase:
    def list_subscription_plans(self):
        return [
            {
                "id": "NsycKuSZi0R1AkofknST",
                "name": "1 Месяц",
                "amount": 30000,
                "durationDays": 30,
            },
            {
                "id": "RpHtgkeECgUdDz3nvx7q",
                "name": "3 Месяца",
                "amount": 79900,
                "durationDays": 90,
            },
        ]


class RecoverPendingTest(unittest.TestCase):
    def test_recovers_month_plan_by_amount(self):
        service = PaymentService(tinkoff=object(), firebase=_FakeFirebase())
        pending = service._pending_from_confirmed_state(
            user_id="user-1",
            payment_id="9835992316",
            payment_state={
                "Amount": 30000,
                "OrderId": "8141f947-8657-48fd-ace3-be69506f453f",
            },
        )
        self.assertIsNotNone(pending)
        self.assertEqual(pending.subscription_id, "NsycKuSZi0R1AkofknST")
        self.assertEqual(pending.duration_days, 30)
        self.assertEqual(pending.amount, 30000)
        self.assertEqual(pending.user_id, "user-1")

    def test_unknown_amount_returns_none(self):
        service = PaymentService(tinkoff=object(), firebase=_FakeFirebase())
        pending = service._pending_from_confirmed_state(
            user_id="user-1",
            payment_id="1",
            payment_state={"Amount": 1},
        )
        self.assertIsNone(pending)


if __name__ == "__main__":
    unittest.main()
