from __future__ import annotations

import logging
import os
from typing import Iterable

from payments.domain.services.firebase_client import get_firestore

logger = logging.getLogger(__name__)

ADMINS_COLLECTION = "Admins"
ADMINS_DOCUMENT = "list_admins"


def _normalize_username(username: str | None) -> str:
    if not username:
        return ""
    return username.strip().lstrip("@").lower()


def _split_csv(raw: str) -> list[str]:
    return [part.strip() for part in raw.split(",") if part.strip()]


class AdminAccessService:
    """Админы бота: Firestore Admins/list_admins + env TELEGRAM_ADMIN_*."""

    def list_telegram_usernames(self) -> set[str]:
        names: set[str] = set()
        for item in self._firestore_list("telegramUsernames"):
            normalized = _normalize_username(str(item))
            if normalized:
                names.add(normalized)
        for item in _split_csv(os.getenv("TELEGRAM_ADMIN_USERNAMES", "")):
            normalized = _normalize_username(item)
            if normalized:
                names.add(normalized)
        return names

    def list_telegram_chat_ids(self) -> set[int]:
        ids: set[int] = set()
        for item in self._firestore_list("telegramChatIds"):
            try:
                ids.add(int(item))
            except (TypeError, ValueError):
                continue
        for item in _split_csv(os.getenv("TELEGRAM_ADMIN_CHAT_IDS", "")):
            try:
                ids.add(int(item))
            except ValueError:
                continue
        return ids

    def is_admin(
        self,
        *,
        chat_id: int | None = None,
        username: str | None = None,
    ) -> bool:
        if chat_id is not None and int(chat_id) in self.list_telegram_chat_ids():
            return True
        normalized = _normalize_username(username)
        if normalized and normalized in self.list_telegram_usernames():
            return True
        return False

    def _firestore_list(self, field: str) -> Iterable[object]:
        try:
            snap = (
                get_firestore()
                .collection(ADMINS_COLLECTION)
                .document(ADMINS_DOCUMENT)
                .get()
            )
            if not snap.exists:
                return []
            data = snap.to_dict() or {}
            value = data.get(field)
            return value if isinstance(value, list) else []
        except Exception:  # noqa: BLE001
            logger.exception("Failed to read Admins/%s field=%s", ADMINS_DOCUMENT, field)
            return []
