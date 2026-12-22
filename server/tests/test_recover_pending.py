import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from payments.domain.models.schemas import SubscriptionData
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

    def test_recovers_three_month_plan_by_amount(self):
        service = PaymentService(tinkoff=object(), firebase=_FakeFirebase())
        pending = service._pending_from_confirmed_state(
            user_id="user-1",
            payment_id="9866551331",
            payment_state={
                "Amount": 79900,
                "OrderId": "3a77d358-78ea-4cd5-8401-998a2ef140f4",
            },
        )
        self.assertIsNotNone(pending)
        self.assertEqual(pending.subscription_id, "RpHtgkeECgUdDz3nvx7q")
        self.assertEqual(pending.duration_days, 90)
        self.assertEqual(pending.amount, 79900)

    def test_unknown_amount_returns_none(self):
        service = PaymentService(tinkoff=object(), firebase=_FakeFirebase())
        pending = service._pending_from_confirmed_state(
            user_id="user-1",
            payment_id="1",
            payment_state={"Amount": 1},
        )
        self.assertIsNone(pending)


class _EmptyPendingFirebase(_FakeFirebase):
    def list_pending_payments_for_user(self, user_id):
        return []


class FinalizeExtraPaymentIdsTest(unittest.IsolatedAsyncioTestCase):
    async def test_confirms_client_payment_ids_when_firebase_pending_is_empty(self):
        seen: list[str] = []

        class _Service(PaymentService):
            async def confirm_payment(self, user_id, payment_id, is_debug=False):
                seen.append(payment_id)
                if payment_id == "9866551331":
                    sub = SubscriptionData(
                        idSubscription="RpHtgkeECgUdDz3nvx7q",
                        idUser=user_id,
                        paymentId=payment_id,
                        dateStart=1,
                        dateEnd=2,
                        amount=79900,
                        name="3 Месяца",
                    )
                    return SimpleNamespace(
                        subscription_applied=True,
                        subscription=sub,
                        status="CONFIRMED",
                    )
                return SimpleNamespace(
                    subscription_applied=False,
                    subscription=None,
                    status="NEW",
                )

        service = _Service(tinkoff=object(), firebase=_EmptyPendingFirebase())
        applied = await service._finalize_pending_for_user(
            "uid-1",
            extra_payment_ids=["9866599495", "9866551331"],
        )
        self.assertEqual(seen, ["9866599495", "9866551331"])
        self.assertIsNotNone(applied)
        self.assertEqual(applied.payment_id, "9866551331")


if __name__ == "__main__":
    unittest.main()
