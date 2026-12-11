import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))


class ManualPaymentIdTests(unittest.TestCase):
    def test_manual_prefix(self):
        try:
            from payments.domain.services.payment_service import (
                _is_manual_payment_id,
            )
        except ModuleNotFoundError as exc:
            self.skipTest(f"deps missing: {exc}")
        self.assertTrue(_is_manual_payment_id("manual_123"))
        self.assertFalse(_is_manual_payment_id("123456"))
        self.assertFalse(_is_manual_payment_id(""))


if __name__ == "__main__":
    unittest.main()
