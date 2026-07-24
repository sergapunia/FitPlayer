from __future__ import annotations

import asyncio
import logging
from pathlib import Path
from typing import Any, Optional

import httpx

from log_bot.domain.services.chats_store import ChatsStore
from log_bot.token import TOKEN

logger = logging.getLogger(__name__)

TELEGRAM_API = f"https://api.telegram.org/bot{TOKEN}"


class TelegramBotService:
    def __init__(self, chats_store: Optional[ChatsStore] = None) -> None:
        self._chats = chats_store or ChatsStore()
        self._offset = 0
        self._poll_task: asyncio.Task | None = None
        self._stop = asyncio.Event()

    @property
    def chats_store(self) -> ChatsStore:
        return self._chats

    async def start_polling(self) -> None:
        if self._poll_task and not self._poll_task.done():
            return
        self._stop.clear()
        self._poll_task = asyncio.create_task(self._poll_loop(), name="telegram_bot_polling")
        logger.info("Telegram bot polling started")

    async def stop_polling(self) -> None:
        self._stop.set()
        if self._poll_task:
            self._poll_task.cancel()
            try:
                await self._poll_task
            except asyncio.CancelledError:
                pass
            self._poll_task = None
        logger.info("Telegram bot polling stopped")

    async def _poll_loop(self) -> None:
        while not self._stop.is_set():
            try:
                updates = await self._get_updates()
                for update in updates:
                    self._offset = max(self._offset, int(update.get("update_id", 0)) + 1)
                    await self._handle_update(update)
            except asyncio.CancelledError:
                raise
            except Exception:  # noqa: BLE001
                logger.exception("Telegram polling error")
                await asyncio.sleep(3)

    async def _get_updates(self) -> list[dict[str, Any]]:
        async with httpx.AsyncClient(timeout=40.0) as client:
            response = await client.get(
                f"{TELEGRAM_API}/getUpdates",
                params={
                    "offset": self._offset,
                    "timeout": 25,
                },
            )
            response.raise_for_status()
            data = response.json()
            if not data.get("ok"):
                logger.warning("getUpdates not ok: %s", data)
                return []
            result = data.get("result")
            return result if isinstance(result, list) else []

    async def _handle_update(self, update: dict[str, Any]) -> None:
        message = update.get("message")
        if not isinstance(message, dict):
            return
        chat = message.get("chat") or {}
        chat_id = chat.get("id")
        if chat_id is None:
            return
        from_user = message.get("from") or {}
        text = str(message.get("text") or "").strip()
        username = from_user.get("username") or chat.get("username")
        first_name = from_user.get("first_name") or chat.get("first_name")
        last_name = from_user.get("last_name") or chat.get("last_name")

        # Любое сообщение от пользователя регистрирует чат (включая /start)
        self._chats.upsert_chat(
            chat_id=int(chat_id),
            username=str(username) if username else None,
            first_name=str(first_name) if first_name else None,
            last_name=str(last_name) if last_name else None,
        )

        if text.startswith("/start"):
            await self.send_message(
                chat_id=int(chat_id),
                text=(
                    "Бот подключён к Fit Player.\n"
                    "Сюда будут приходить отчёты о проблемах из приложения."
                ),
            )

    async def send_message(self, *, chat_id: int, text: str) -> dict[str, Any]:
        async with httpx.AsyncClient(timeout=30.0) as client:
            response = await client.post(
                f"{TELEGRAM_API}/sendMessage",
                json={
                    "chat_id": chat_id,
                    "text": text[:4000],
                    "disable_web_page_preview": True,
                },
            )
            data = response.json()
            if not data.get("ok"):
                logger.warning("sendMessage failed chat=%s: %s", chat_id, data)
            return data

    async def send_document(
        self,
        *,
        chat_id: int,
        file_path: Path,
        caption: str = "",
    ) -> dict[str, Any]:
        async with httpx.AsyncClient(timeout=60.0) as client:
            with file_path.open("rb") as file_obj:
                response = await client.post(
                    f"{TELEGRAM_API}/sendDocument",
                    data={
                        "chat_id": str(chat_id),
                        "caption": caption[:1024],
                    },
                    files={
                        "document": (file_path.name, file_obj, "text/plain"),
                    },
                )
            data = response.json()
            if not data.get("ok"):
                logger.warning("sendDocument failed chat=%s: %s", chat_id, data)
            return data

    async def broadcast_report(
        self,
        *,
        text: str,
        log_file: Path,
    ) -> dict[str, Any]:
        chat_ids = self._chats.list_chat_ids()
        if not chat_ids:
            logger.warning("No telegram chats registered. Ask admins to /start the bot.")
            return {
                "success": False,
                "sent": 0,
                "failed": 0,
                "message": "Нет подключённых чатов. Напишите боту /start",
            }

        sent = 0
        failed = 0
        errors: list[str] = []
        for chat_id in chat_ids:
            try:
                msg = await self.send_message(chat_id=chat_id, text=text)
                doc = await self.send_document(
                    chat_id=chat_id,
                    file_path=log_file,
                    caption="Журнал сессии (.txt)",
                )
                if msg.get("ok") and doc.get("ok"):
                    sent += 1
                else:
                    failed += 1
                    errors.append(f"chat={chat_id} msg={msg} doc={doc}")
            except Exception as exc:  # noqa: BLE001
                failed += 1
                errors.append(f"chat={chat_id} error={exc}")
                logger.exception("broadcast to %s failed", chat_id)

        return {
            "success": sent > 0,
            "sent": sent,
            "failed": failed,
            "chatsTotal": len(chat_ids),
            "errors": errors[:5],
            "message": (
                f"Отправлено в {sent} чат(ов)"
                if sent > 0
                else "Не удалось отправить ни в один чат"
            ),
        }


_bot_service: TelegramBotService | None = None


def get_bot_service() -> TelegramBotService:
    global _bot_service
    if _bot_service is None:
        _bot_service = TelegramBotService()
    return _bot_service
