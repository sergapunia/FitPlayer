import sys
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from security.app_auth import keys_match, require_app_key  # noqa: E402
from security.rate_limit import RateLimiter, rate_limit_middleware  # noqa: E402


class KeysMatchTests(unittest.TestCase):
    def test_accepts_same_key(self):
        self.assertTrue(keys_match("fp-report-k7m3q1", "fp-report-k7m3q1"))

    def test_rejects_empty_or_wrong(self):
        self.assertFalse(keys_match("", "secret"))
        self.assertFalse(keys_match("secret", ""))
        self.assertFalse(keys_match("aaa", "bbb"))
        self.assertFalse(keys_match("short", "longer-key"))


def _protected_app() -> FastAPI:
    app = FastAPI()
    app.middleware("http")(rate_limit_middleware)

    @app.get("/health")
    def health() -> dict:
        return {"status": "ok"}

    @app.post("/payments/init", dependencies=[Depends(require_app_key)])
    def init_payment() -> dict:
        return {"ok": True}

    @app.get("/payments/plans")
    def plans() -> dict:
        return {"items": []}

    return app


class AppKeyRouteTests(unittest.TestCase):
    def setUp(self):
        self._key = patch(
            "security.app_auth.expected_app_key",
            return_value="fp-report-k7m3q1",
        )
        self._key.start()
        self.client = TestClient(_protected_app())

    def tearDown(self):
        self._key.stop()

    def test_init_rejects_missing_and_wrong_key(self):
        missing = self.client.post("/payments/init")
        self.assertEqual(missing.status_code, 401)
        self.assertEqual(missing.json()["detail"]["errorCode"], "UNAUTHORIZED")

        wrong = self.client.post(
            "/payments/init",
            headers={"X-FitPlayer-App-Key": "nope"},
        )
        self.assertEqual(wrong.status_code, 401)

    def test_init_accepts_app_or_report_header(self):
        ok = self.client.post(
            "/payments/init",
            headers={"X-FitPlayer-App-Key": "fp-report-k7m3q1"},
        )
        self.assertEqual(ok.status_code, 200)

        alias = self.client.post(
            "/payments/init",
            headers={"X-FitPlayer-Report-Key": "fp-report-k7m3q1"},
        )
        self.assertEqual(alias.status_code, 200)

    def test_plans_and_health_stay_public(self):
        self.assertEqual(self.client.get("/health").status_code, 200)
        self.assertEqual(self.client.get("/payments/plans").status_code, 200)


class RateLimiterTests(unittest.TestCase):
    def test_blocks_after_max_hits(self):
        limiter = RateLimiter(window_sec=60, max_hits=2)
        self.assertTrue(limiter.allow("ip"))
        self.assertTrue(limiter.allow("ip"))
        self.assertFalse(limiter.allow("ip"))
        self.assertTrue(limiter.allow("other"))


if __name__ == "__main__":
    unittest.main()
