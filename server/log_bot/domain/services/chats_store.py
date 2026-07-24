from __future__ import annotations

import json
import logging
from pathlib import Path
from typing import Any

logger = logging.getLogger(__name__)

DATA_DIR = Path(__file__).resolve().parent / "data"
CHATS_FILE = DATA_DIR / "chats.json"


class ChatsStore:
    """Хранит chat_id пользователей, которые написали боту /start."""

    def __init__(self, path: Path = CHATS_FILE) -> None:
        self._path = path
        self._path.parent.mkdir(parents=True, exist_ok=True)
        if not self._path.exists():
            self._write({"chats": []})

    def _read(self) -> dict[str, Any]:
        try:
            return json.loads(self._path.read_text(encoding="utf-8"))
        except Exception:  # noqa: BLE001
            return {"chats": []}

    def _write(self, data: dict[str, Any]) -> None:
        self._path.write_text(
            json.dumps(data, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

    def list_chats(self) -> list[dict[str, Any]]:
        data = self._read()
        chats = data.get("chats")
        return chats if isinstance(chats, list) else []

    def list_chat_ids(self) -> list[int]:
        result: list[int] = []
        for item in self.list_chats():
            if isinstance(item, dict) and "chatId" in item:
                try:
                    result.append(int(item["chatId"]))
                except (TypeError, ValueError):
                    continue
            elif isinstance(item, int):
                result.append(item)
        return result

    def upsert_chat(
        self,
        *,
        chat_id: int,
        username: str | None = None,
        first_name: str | None = None,
        last_name: str | None = None,
    ) -> None:
        chats = self.list_chats()
        found = False
        for item in chats:
            if isinstance(item, dict) and int(item.get("chatId", 0)) == chat_id:
                item["username"] = username or item.get("username")
                item["firstName"] = first_name or item.get("firstName")
                item["lastName"] = last_name or item.get("lastName")
                found = True
                break
        if not found:
            chats.append(
                {
                    "chatId": chat_id,
                    "username": username,
                    "firstName": first_name,
                    "lastName": last_name,
                }
            )
        self._write({"chats": chats})
        logger.info("Telegram chat registered: %s (@%s)", chat_id, username)
