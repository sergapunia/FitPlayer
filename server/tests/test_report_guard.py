import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from log_bot.domain.services.report_guard import validate_report  # noqa: E402
from security.rate_limit import RateLimiter  # noqa: E402

REAL_LOG = (
    "=== Fit Player session start 2026-10-17T22:49:18.630326 ===\n"
    "[info] SessionLogService initialized\n"
    "[info] App starting\n"
)


class ReportGuardTests(unittest.TestCase):
    def test_accepts_real_session(self):
        v = validate_report(
            user_id="sQY6BePPkGblHXychkF4RFC4ves2",
            email="l-d-m@mail.ru",
            comment="не грузится видео",
            platform="ios",
            app_version="1.2.24+24",
            log_text=REAL_LOG,
            report_key="",
            expected_key="",
            client_ip="10.0.0.8",
        )
        self.assertTrue(v.ok)

    def test_rejects_probe_uid_and_hi(self):
        v = validate_report(
            user_id="probe1",
            email="a@b.com",
            comment="hello",
            platform="android",
            app_version="",
            log_text="hi",
            report_key="",
            expected_key="",
            client_ip="1.1.1.1",
        )
        self.assertFalse(v.ok)
        self.assertEqual(v.code, "BAD_UID")

    def test_rejects_empty_hi_without_session_log(self):
        v = validate_report(
            user_id="",
            email="",
            comment="hi",
            platform="",
            app_version="",
            log_text="not a session",
            report_key="",
            expected_key="",
            client_ip="2.2.2.2",
        )
        self.assertFalse(v.ok)
        self.assertEqual(v.code, "BAD_LOG")

    def test_rejects_wrong_key_when_configured(self):
        v = validate_report(
            user_id="sQY6BePPkGblHXychkF4RFC4ves2",
            email="l-d-m@mail.ru",
            comment="ok",
            platform="ios",
            app_version="1.2.24+24",
            log_text=REAL_LOG,
            report_key="",
            expected_key="secret",
            client_ip="3.3.3.3",
        )
        self.assertFalse(v.ok)
        self.assertEqual(v.code, "FORBIDDEN")

    def test_rate_limit(self):
        limiter = RateLimiter(window_sec=60, max_hits=2)
        self.assertTrue(limiter.allow("ip"))
        self.assertTrue(limiter.allow("ip"))
        self.assertFalse(limiter.allow("ip"))


if __name__ == "__main__":
    unittest.main()
