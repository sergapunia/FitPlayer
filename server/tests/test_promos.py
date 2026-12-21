import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from payments.domain.services.subscription_grant import DAY_MS, is_premium_active
from promos.domain.models.promo import PromoCode
from promos.domain.repository.promo_repo import MemoryPromoRepository
from promos.domain.services.promo_service import (
    PromoService,
    normalize_promo_code,
    parse_positive_days,
)
from tests.promo_fakes import NOW, FakeFirebase


class _GrantFails(FakeFirebase):
    def __init__(self) -> None:
        super().__init__()
        self.fail_grant = True

    def grant_or_extend_days(self, **kwargs):
        if self.fail_grant:
            raise RuntimeError("firestore down")
        return super().grant_or_extend_days(**kwargs)


class _LinkFails(FakeFirebase):
    def link_telegram_account(self, *args, **kwargs):
        raise RuntimeError("telegram link down")


def _service(firebase: FakeFirebase, repo: MemoryPromoRepository | None = None) -> PromoService:
    return PromoService(
        repo=repo or MemoryPromoRepository(),
        firebase=firebase,
        now_ms_provider=lambda: NOW,
    )


class PromoHelpersTests(unittest.TestCase):
    def test_normalize_ignores_case_and_spaces(self):
        self.assertEqual(normalize_promo_code("  SuMmEr-01 "), "SUMMER-01")

    def test_parse_positive_days(self):
        self.assertEqual(parse_positive_days("14"), 14)
        self.assertIsNone(parse_positive_days("0"))
        self.assertIsNone(parse_positive_days("-1"))
        self.assertIsNone(parse_positive_days("abc"))
        self.assertIsNone(parse_positive_days("4000"))


class PromoCreateAndPurgeTests(unittest.TestCase):
    def test_create_and_list_active(self):
        svc = _service(FakeFirebase())
        created = svc.create_promo("summer", active_days=7, bonus_days=30)
        self.assertTrue(created.ok)
        self.assertEqual(created.promo.code, "SUMMER")
        self.assertEqual(created.promo.bonus_days, 30)
        self.assertEqual(created.promo.expires_at_ms, NOW + 7 * DAY_MS)
        items, purged = svc.list_active()
        self.assertEqual(purged, 0)
        self.assertEqual([item.code for item in items], ["SUMMER"])

    def test_duplicate_active_code_rejected(self):
        svc = _service(FakeFirebase())
        self.assertTrue(svc.create_promo("SALE", active_days=3, bonus_days=7).ok)
        again = svc.create_promo("sale", active_days=3, bonus_days=7)
        self.assertFalse(again.ok)
        self.assertEqual(again.code, "ALREADY_EXISTS")

    def test_create_purges_expired_then_allows_reuse(self):
        repo = MemoryPromoRepository()
        repo.save(
            PromoCode(
                code="OLD",
                bonus_days=10,
                expires_at_ms=NOW - 1,
                created_at_ms=NOW - DAY_MS,
                active=True,
            )
        )
        svc = _service(FakeFirebase(), repo)
        created = svc.create_promo("OLD", active_days=5, bonus_days=10)
        self.assertTrue(created.ok)
        self.assertEqual(created.purged, 1)
        items, _ = svc.list_active()
        self.assertEqual(len(items), 1)
        self.assertGreater(items[0].expires_at_ms, NOW)

    def test_list_purges_expired_and_cancelled(self):
        repo = MemoryPromoRepository()
        repo.save(
            PromoCode(
                code="LIVE",
                bonus_days=5,
                expires_at_ms=NOW + DAY_MS,
                created_at_ms=NOW,
            )
        )
        repo.save(
            PromoCode(
                code="DEAD",
                bonus_days=5,
                expires_at_ms=NOW - 10,
                created_at_ms=NOW - DAY_MS,
            )
        )
        svc = _service(FakeFirebase(), repo)
        items, purged = svc.list_active()
        self.assertEqual(purged, 1)
        self.assertEqual([item.code for item in items], ["LIVE"])

    def test_cancel_removes_promo(self):
        svc = _service(FakeFirebase())
        svc.create_promo("STOPME", active_days=10, bonus_days=3)
        cancelled = svc.cancel_promo("stopme")
        self.assertTrue(cancelled.ok)
        items, _ = svc.list_active()
        self.assertEqual(items, [])

    def test_invalid_code_rejected(self):
        svc = _service(FakeFirebase())
        result = svc.create_promo("привет", active_days=3, bonus_days=3)
        self.assertFalse(result.ok)
        self.assertEqual(result.code, "INVALID_CODE")


class PromoActivateTests(unittest.TestCase):
    def test_activate_for_user_without_premium(self):
        firebase = FakeFirebase()
        firebase.add_user("uid-free", email="free@mail.test")
        svc = _service(firebase)
        svc.create_promo("NEWBIE", active_days=10, bonus_days=14)
        result = svc.activate(
            email="free@mail.test",
            raw_code="newbie",
            telegram_chat_id=111,
            telegram_username="fituser",
            telegram_user_id=222,
        )
        self.assertTrue(result.ok)
        self.assertFalse(result.details["hadPremium"])
        user = firebase.users["uid-free"]
        self.assertTrue(user["subscriptionActive"])
        self.assertEqual(user["subscriptionDateEnd"], NOW + 14 * DAY_MS)
        self.assertEqual(user["subscription"]["isActive"], True)
        self.assertEqual(user["subscription"]["lastChargeStatus"], "PROMO_GRANT")
        self.assertTrue(str(user["subscription"]["paymentId"]).startswith("manual_promo_"))
        self.assertTrue(is_premium_active(result.subscription, now_ms=NOW))
        self.assertEqual(user["telegramChatId"], 111)
        self.assertEqual(user["telegramNick"], "@fituser")
        items, _ = svc.list_active()
        self.assertEqual(items[0].activations_count, 1)

    def test_activate_adds_days_to_existing_premium(self):
        firebase = FakeFirebase()
        remaining = 20 * DAY_MS
        firebase.add_user(
            "uid-paid",
            email="paid@mail.test",
            subscription={
                "idSubscription": "plan",
                "idUser": "uid-paid",
                "paymentId": "tinkoff-1",
                "dateStart": NOW - 10 * DAY_MS,
                "dateEnd": NOW + remaining,
                "amount": 79900,
                "name": "3 Месяца",
                "durationDays": 90,
                "isActive": True,
                "autoRenew": True,
                "rebillId": "rebill-1",
            },
            subscriptionActive=True,
            subscriptionDateEnd=NOW + remaining,
        )
        svc = _service(firebase)
        svc.create_promo("PLUS", active_days=10, bonus_days=10)
        result = svc.activate(email="PAID@mail.test", raw_code="plus")
        self.assertTrue(result.ok)
        self.assertTrue(result.details["hadPremium"])
        user = firebase.users["uid-paid"]
        self.assertEqual(user["subscriptionDateEnd"], NOW + remaining + 10 * DAY_MS)
        self.assertEqual(user["subscription"]["paymentId"], "tinkoff-1")
        self.assertEqual(user["subscription"]["durationDays"], 90)
        self.assertEqual(user["subscription"]["amount"], 79900)
        self.assertTrue(user["subscription"]["autoRenew"])
        self.assertEqual(user["subscription"]["rebillId"], "rebill-1")

    def test_activate_after_expired_premium_and_demo_starts_fresh(self):
        firebase = FakeFirebase()
        firebase.add_user(
            "uid-expired",
            email="old@mail.test",
            createDate=NOW - 40 * DAY_MS,
            subscription={
                "idSubscription": "plan",
                "idUser": "uid-expired",
                "paymentId": "old-pay",
                "dateStart": NOW - 40 * DAY_MS,
                "dateEnd": NOW - DAY_MS,
                "amount": 30000,
                "name": "1 Месяц",
                "durationDays": 30,
                "isActive": False,
                "autoRenew": False,
                "rebillId": "",
            },
            subscriptionActive=False,
            subscriptionDateEnd=NOW - DAY_MS,
        )
        svc = _service(firebase)
        svc.create_promo("COMEBACK", active_days=5, bonus_days=7)
        result = svc.activate(email="old@mail.test", raw_code="COMEBACK")
        self.assertTrue(result.ok)
        self.assertFalse(result.details["hadPremium"])
        user = firebase.users["uid-expired"]
        self.assertTrue(user["subscriptionActive"])
        self.assertEqual(user["subscriptionDateEnd"], NOW + 7 * DAY_MS)
        self.assertEqual(user["subscription"]["dateStart"], NOW)
        self.assertTrue(is_premium_active(result.subscription, now_ms=NOW))

    def test_second_activation_rejected(self):
        firebase = FakeFirebase()
        firebase.add_user("uid-1", email="a@mail.test")
        svc = _service(firebase)
        svc.create_promo("ONCE", active_days=10, bonus_days=3)
        first = svc.activate(email="a@mail.test", raw_code="ONCE")
        second = svc.activate(email="a@mail.test", raw_code="once")
        self.assertTrue(first.ok)
        self.assertFalse(second.ok)
        self.assertEqual(second.code, "ALREADY_ACTIVATED")
        user = firebase.users["uid-1"]
        self.assertEqual(user["subscriptionDateEnd"], NOW + 3 * DAY_MS)

    def test_unknown_email(self):
        svc = _service(FakeFirebase())
        svc.create_promo("XX", active_days=2, bonus_days=2)
        result = svc.activate(email="nobody@mail.test", raw_code="XX")
        self.assertEqual(result.code, "USER_NOT_FOUND")

    def test_unknown_code(self):
        firebase = FakeFirebase()
        firebase.add_user("uid-1", email="a@mail.test")
        svc = _service(firebase)
        result = svc.activate(email="a@mail.test", raw_code="NOSUCH")
        self.assertEqual(result.code, "PROMO_NOT_FOUND")

    def test_expired_code_rejected_and_purged(self):
        firebase = FakeFirebase()
        firebase.add_user("uid-1", email="a@mail.test")
        repo = MemoryPromoRepository()
        repo.save(
            PromoCode(
                code="LATE",
                bonus_days=5,
                expires_at_ms=NOW - 1,
                created_at_ms=NOW - DAY_MS,
            )
        )
        svc = _service(firebase, repo)
        result = svc.activate(email="a@mail.test", raw_code="late")
        self.assertEqual(result.code, "PROMO_EXPIRED")
        self.assertIsNone(repo.get("LATE"))
        self.assertIsNone(firebase.users["uid-1"].get("subscription"))

    def test_does_not_overwrite_existing_telegram_nick(self):
        firebase = FakeFirebase()
        firebase.add_user("uid-1", email="a@mail.test", telegramNick="@already")
        svc = _service(firebase)
        svc.create_promo("NICK", active_days=2, bonus_days=2)
        svc.activate(
            email="a@mail.test",
            raw_code="NICK",
            telegram_chat_id=5,
            telegram_username="newname",
        )
        self.assertEqual(firebase.users["uid-1"]["telegramNick"], "@already")
        self.assertEqual(firebase.users["uid-1"]["telegramChatId"], 5)

    def test_grant_failure_rolls_back_and_can_retry(self):
        firebase = _GrantFails()
        firebase.add_user("uid-1", email="a@mail.test")
        repo = MemoryPromoRepository()
        svc = _service(firebase, repo)
        svc.create_promo("RETRY", active_days=3, bonus_days=4)
        failed = svc.activate(email="a@mail.test", raw_code="RETRY")
        self.assertEqual(failed.code, "GRANT_FAILED")
        self.assertFalse(repo.has_activation("RETRY", "uid-1"))
        self.assertIsNone(firebase.users["uid-1"].get("subscription"))

        firebase.fail_grant = False
        retried = svc.activate(email="a@mail.test", raw_code="RETRY")
        self.assertTrue(retried.ok)
        self.assertEqual(firebase.users["uid-1"]["subscriptionDateEnd"], NOW + 4 * DAY_MS)

    def test_side_effect_failure_does_not_grant_twice(self):
        firebase = _LinkFails()
        firebase.add_user("uid-1", email="a@mail.test")
        svc = _service(firebase)
        svc.create_promo("ONCE2", active_days=3, bonus_days=5)
        first = svc.activate(email="a@mail.test", raw_code="ONCE2", telegram_username="u")
        second = svc.activate(email="a@mail.test", raw_code="ONCE2")
        self.assertTrue(first.ok)
        self.assertEqual(second.code, "ALREADY_ACTIVATED")
        self.assertEqual(firebase.users["uid-1"]["subscriptionDateEnd"], NOW + 5 * DAY_MS)


if __name__ == "__main__":
    unittest.main()
