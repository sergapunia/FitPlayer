import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from log_bot.domain.services.admin_access import AdminAccessService
from log_bot.domain.services.chats_store import ChatsStore
from log_bot.domain.services.telegram_bot_service import (
    BTN_ACTIVATE_PROMO,
    BTN_CREATE_PROMO,
    BTN_LIST_PROMOS,
    TelegramBotService,
)
from payments.domain.services.subscription_grant import DAY_MS
from promos.domain.repository.promo_repo import MemoryPromoRepository
from promos.domain.services.promo_service import PromoService
from tests.promo_fakes import NOW, FakeFirebase


class _FakeAdmins(AdminAccessService):
    def __init__(self, usernames=None, chat_ids=None):
        self._usernames = set(usernames or [])
        self._chat_ids = set(chat_ids or [])

    def list_telegram_usernames(self):
        return set(self._usernames)

    def list_telegram_chat_ids(self):
        return set(self._chat_ids)


class _NoRemote:
    def get(self):
        return {}

    def set_is_examination(self, enabled: bool):
        return {"is_examination": enabled}


def _update(chat_id: int, text: str, username: str = "user", user_id: int | None = None) -> dict:
    uid = user_id if user_id is not None else chat_id
    return {
        "message": {
            "chat": {"id": chat_id, "username": username},
            "from": {"id": uid, "username": username, "first_name": "T"},
            "text": text,
        }
    }


class PromoBotTests(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.firebase = FakeFirebase()
        self.firebase.add_user("uid-free", email="free@mail.test")
        self.repo = MemoryPromoRepository()
        self.promos = PromoService(
            repo=self.repo,
            firebase=self.firebase,
            now_ms_provider=lambda: NOW,
        )
        self.chats = ChatsStore(Path(self.tmp.name) / "chats.json")
        self.sent: list[dict] = []
        self.bot = TelegramBotService(
            chats_store=self.chats,
            admin_access=_FakeAdmins(usernames={"admin"}, chat_ids={100}),
            remote_config=_NoRemote(),
            firebase=self.firebase,
            promo_service=self.promos,
        )

        async def _send_message(**kwargs):
            self.sent.append(kwargs)
            return {"ok": True}

        async def _answer_callback(*_args, **_kwargs):
            return None

        self.bot.send_message = _send_message  # type: ignore[method-assign]
        self.bot._answer_callback = _answer_callback  # type: ignore[method-assign]

    def tearDown(self):
        self.tmp.cleanup()

    def _last_text(self) -> str:
        return str(self.sent[-1]["text"])

    def _last_keyboard_texts(self) -> list[str]:
        markup = self.sent[-1].get("reply_markup") or {}
        rows = markup.get("keyboard") or markup.get("inline_keyboard") or []
        labels: list[str] = []
        for row in rows:
            for cell in row:
                labels.append(str(cell.get("text") or ""))
        return labels

    async def test_user_start_shows_activate_button(self):
        await self.bot._handle_update(_update(10, "/start", username="user"))
        self.assertIn("Активировать промокод", self._last_text() + " ".join(self._last_keyboard_texts()))
        self.assertEqual(self._last_keyboard_texts(), [BTN_ACTIVATE_PROMO])
        self.assertNotIn(BTN_CREATE_PROMO, self._last_keyboard_texts())

    async def test_user_cannot_create_promo(self):
        await self.bot._handle_update(_update(10, BTN_CREATE_PROMO, username="user"))
        self.assertIn("клавиатуре", self._last_text().lower())
        self.assertEqual(self.repo.list_all(), [])

    async def test_admin_creates_promo_via_dialog(self):
        await self.bot._handle_update(_update(100, "/start", username="admin"))
        await self.bot._handle_update(_update(100, BTN_CREATE_PROMO, username="admin"))
        await self.bot._handle_update(_update(100, "summer21", username="admin"))
        await self.bot._handle_update(_update(100, "7", username="admin"))
        await self.bot._handle_update(_update(100, "30", username="admin"))
        self.assertIn("создан", self._last_text().lower())
        self.assertIn("SUMMER21", self._last_text())
        promo = self.repo.get("SUMMER21")
        self.assertIsNotNone(promo)
        self.assertEqual(promo.bonus_days, 30)
        self.assertEqual(promo.expires_at_ms, NOW + 7 * DAY_MS)

    async def test_user_activates_promo_case_insensitive(self):
        self.promos.create_promo("SUMMER21", active_days=7, bonus_days=14)
        await self.bot._handle_update(_update(10, BTN_ACTIVATE_PROMO, username="player"))
        await self.bot._handle_update(_update(10, "free@mail.test", username="player"))
        await self.bot._handle_update(_update(10, "summer21", username="player", user_id=555))
        self.assertIn("активирован", self._last_text().lower())
        user = self.firebase.users["uid-free"]
        self.assertTrue(user["subscriptionActive"])
        self.assertEqual(user["subscriptionDateEnd"], NOW + 14 * DAY_MS)
        self.assertEqual(user["telegramChatId"], 10)
        self.assertEqual(user["telegramUserId"], 555)

    async def test_user_sees_reason_when_already_activated(self):
        self.promos.create_promo("ONCE", active_days=7, bonus_days=3)
        self.promos.activate(email="free@mail.test", raw_code="ONCE")
        await self.bot._handle_update(_update(10, BTN_ACTIVATE_PROMO, username="player"))
        await self.bot._handle_update(_update(10, "free@mail.test", username="player"))
        await self.bot._handle_update(_update(10, "ONCE", username="player"))
        self.assertIn("не удалось", self._last_text().lower())
        self.assertIn("уже активирован", self._last_text().lower())

    async def test_list_promos_and_cancel_inline(self):
        self.promos.create_promo("LIVE", active_days=5, bonus_days=2)
        await self.bot._handle_update(_update(100, BTN_LIST_PROMOS, username="admin"))
        self.assertIn("LIVE", self._last_text())
        self.assertIn("активировали: 0", self._last_text())
        markup = self.sent[-1]["reply_markup"]
        self.assertEqual(markup["inline_keyboard"][0][0]["callback_data"], "pcancel:LIVE")
        await self.bot._handle_callback(
            {
                "id": "cb1",
                "data": "pcancel:LIVE",
                "from": {"username": "admin"},
                "message": {"chat": {"id": 100, "username": "admin"}},
            }
        )
        self.assertIsNone(self.repo.get("LIVE"))

    async def test_broadcast_goes_only_to_admins(self):
        await self.bot._handle_update(_update(10, "/start", username="player"))
        await self.bot._handle_update(_update(100, "/start", username="admin"))
        self.assertEqual(self.bot._admin_chat_ids(), [100])


if __name__ == "__main__":
    unittest.main()
