from __future__ import annotations

import re
from dataclasses import dataclass

from security.rate_limit import RateLimiter

# Firebase Auth UID: обычно 28 символов [A-Za-z0-9].
_FIREBASE_UID = re.compile(r"^[A-Za-z0-9]{20,36}$")
_EMAIL = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
_SESSION_MAGIC = "Fit Player session start"
_JUNK_COMMENTS = {
    "hi",
    "hello",
    "hey",
    "test",
    "probe",
    "asdf",
    "qwerty",
    "123",
    "1",
    "2",
    "ok",
    "ping",
}
_FAKE_EMAILS = {
    "a@b.com",
    "a@b.c",
    "test@test.com",
    "foo@bar.com",
    "user@example.com",
}


@dataclass
class ReportVerdict:
    ok: bool
    code: str = ""
    message: str = ""


_rate_limiter = RateLimiter()


def validate_report(
    *,
    user_id: str,
    email: str,
    comment: str,
    platform: str,
    app_version: str,
    log_text: str,
    report_key: str,
    expected_key: str,
    client_ip: str,
) -> ReportVerdict:
    if expected_key and report_key != expected_key:
        return ReportVerdict(False, "FORBIDDEN", "Неверный ключ отчёта")

    if not _rate_limiter.allow(client_ip or "unknown"):
        return ReportVerdict(False, "RATE_LIMIT", "Слишком много отчётов, подождите")

    uid = (user_id or "").strip()
    mail = (email or "").strip().lower()
    note = (comment or "").strip()
    log = log_text or ""

    if uid and not _FIREBASE_UID.match(uid):
        return ReportVerdict(False, "BAD_UID", "Некорректный Firebase UID")

    if mail:
        if mail in _FAKE_EMAILS or not _EMAIL.match(mail):
            return ReportVerdict(False, "BAD_EMAIL", "Некорректный email")

    if _SESSION_MAGIC not in log or len(log) < 80:
        return ReportVerdict(False, "BAD_LOG", "Это не журнал сессии Fit Player")

    junk = note.lower() in _JUNK_COMMENTS or note.isdigit()
    no_identity = not uid and not mail
    no_app = not (platform or "").strip() and not (app_version or "").strip()
    if junk and (no_identity or no_app):
        return ReportVerdict(False, "PROBE", "Отклонён тестовый/пустой отчёт")

    return ReportVerdict(True)
