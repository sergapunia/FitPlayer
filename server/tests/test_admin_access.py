from log_bot.domain.services.admin_access import AdminAccessService, _normalize_username


class _FakeAdmins(AdminAccessService):
    def __init__(self, usernames=None, chat_ids=None):
        self._usernames = set(usernames or [])
        self._chat_ids = set(chat_ids or [])

    def list_telegram_usernames(self):
        return set(self._usernames)

    def list_telegram_chat_ids(self):
        return set(self._chat_ids)


def test_normalize_username():
    assert _normalize_username("@SerGapunia") == "sergapunia"
    assert _normalize_username("  Admin ") == "admin"
    assert _normalize_username(None) == ""


def test_is_admin_by_username():
    svc = _FakeAdmins(usernames={"sergapunia"})
    assert svc.is_admin(username="SerGapunia") is True
    assert svc.is_admin(username="@sergapunia") is True
    assert svc.is_admin(username="other") is False


def test_is_admin_by_chat_id():
    svc = _FakeAdmins(chat_ids={12345})
    assert svc.is_admin(chat_id=12345) is True
    assert svc.is_admin(chat_id=1) is False
