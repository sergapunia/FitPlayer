import sys
import unittest
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from payments.domain.services.value_parse import as_int, payable_plans  # noqa: E402


class AsIntTests(unittest.TestCase):
    def test_int_double_string_and_list(self):
        self.assertEqual(as_int(79900), 79900)
        self.assertEqual(as_int(79900.9), 79900)
        self.assertEqual(as_int("30000"), 30000)
        self.assertEqual(as_int(["90"]), 90)
        self.assertEqual(as_int(None, 4), 4)
        self.assertEqual(as_int("bad"), 0)

    def test_datetime_to_epoch_ms(self):
        dt = datetime(2026, 10, 22, tzinfo=timezone.utc)
        self.assertEqual(as_int(dt), int(dt.timestamp() * 1000))


class PayablePlansTests(unittest.TestCase):
    def test_skips_invalid_and_keeps_payable(self):
        result = payable_plans(
            [
                {"id": "good", "name": "1 Месяц", "amount": "30000", "durationDays": 30.0},
                {"id": "broken", "name": "x", "amount": "bad", "durationDays": 0},
                {"name": "no-id", "amount": 100, "durationDays": 10},
                {"id": "year", "name": "1 Год", "amount": [299900], "durationDays": "365"},
            ]
        )
        self.assertEqual([item["id"] for item in result], ["good", "year"])
        self.assertEqual(result[0]["amount"], 30000)
        self.assertEqual(result[1]["durationDays"], 365)


if __name__ == "__main__":
    unittest.main()
