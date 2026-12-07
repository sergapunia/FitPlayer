from __future__ import annotations

import logging
from typing import Any

from payments.domain.services.firebase_client import get_firestore

logger = logging.getLogger(__name__)

COLLECTION = "config"
DOCUMENT = "remote_config"


class RemoteConfigStore:
    def get(self) -> dict[str, Any]:
        snap = get_firestore().collection(COLLECTION).document(DOCUMENT).get()
        if not snap.exists:
            return {}
        data = snap.to_dict() or {}
        return data if isinstance(data, dict) else {}

    def is_examination(self) -> bool:
        return self.get().get("is_examination") is True

    def set_is_examination(self, enabled: bool) -> dict[str, Any]:
        ref = get_firestore().collection(COLLECTION).document(DOCUMENT)
        ref.set({"is_examination": bool(enabled)}, merge=True)
        data = self.get()
        logger.info("remote_config.is_examination=%s", data.get("is_examination"))
        return data
