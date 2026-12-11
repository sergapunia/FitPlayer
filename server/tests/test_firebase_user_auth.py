import sys
import unittest
from pathlib import Path

from fastapi import HTTPException

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from security.firebase_user_auth import require_matching_uid  # noqa: E402


class FirebaseUserAuthTests(unittest.TestCase):
    def test_mismatch_uid_is_forbidden(self):
        with self.assertRaises(HTTPException) as raised:
            require_matching_uid("user-a", "user-b")
        self.assertEqual(raised.exception.status_code, 403)

    def test_matching_uid_passes(self):
        require_matching_uid("user-a", "user-a")


if __name__ == "__main__":
    unittest.main()
