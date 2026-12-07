from __future__ import annotations

import asyncio
import json
import logging
import re
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Optional
from zoneinfo import ZoneInfo

import httpx

from log_bot.domain.services.admin_access import AdminAccessService
from log_bot.domain.services.chats_store import ChatsStore
from log_bot.domain.services.remote_config_store import RemoteConfigStore
from log_bot.token import TOKEN
from payments.domain.repository.firebase_payment_repo import FirebasePaymentRepository

logger = logging.getLogger(__name__)

TELEGRAM_API = f"https://api.telegram.org/bot{TOKEN}"

BTN_GRANT = "Выдать подписку"
BTN_EDIT_DATE = "Изменить дату подписки"
BTN_EXAM_ON = "Проверка: ВКЛ"
BTN_EXAM_OFF = "Проверка: ВЫКЛ"
BTN_STATUS = "Статус конфига"
BTN_CANCEL = "Отмена"

_EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
_DATE_RE = re.compile(r"^(\d{1,2})\.(\d{1,2})\.(\d{4})$")
_MSK = ZoneInfo("Europe/Moscow")


class TelegramBotService:
    def __init__(
        self,
        chats_store: Optional[ChatsStore] = None,
        admin_access: Optional[AdminAccessService] = None,
        remote_config: Optional[RemoteConfigStore] = None,
    ) -> None:
        self._chats = chats_store or ChatsStore()
        self._admins = admin_access or AdminAccessService()
        self._remote_config = remote_config or RemoteConfigStore()
        self._firebase = FirebasePaymentRepository()
        self._offset = 0
        self._poll_task: asyncio.Task | None = None
        self._stop = asyncio.Event()
        # chat_id -> {state, user_id?, email?, plans?}
        self._dialogs: dict[int, dict[str, Any]] = {}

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
                    "allowed_updates": json.dumps(["message", "callback_query"]),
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
        callback = update.get("callback_query")
        if isinstance(callback, dict):
            await self._handle_callback(callback)
            return

        message = update.get("message")
        if not isinstance(message, dict):
            return
        chat = message.get("chat") or {}
        chat_id = chat.get("id")
        if chat_id is None:
            return
        chat_id = int(chat_id)
        from_user = message.get("from") or {}
        text = str(message.get("text") or "").strip()
        username = from_user.get("username") or chat.get("username")
        first_name = from_user.get("first_name") or chat.get("first_name")
        last_name = from_user.get("last_name") or chat.get("last_name")

        self._chats.upsert_chat(
            chat_id=chat_id,
            username=str(username) if username else None,
            first_name=str(first_name) if first_name else None,
            last_name=str(last_name) if last_name else None,
        )

        is_admin = self._admins.is_admin(
            chat_id=chat_id,
            username=str(username) if username else None,
        )

        if text.startswith("/start"):
            self._dialogs.pop(chat_id, None)
            if not is_admin:
                await self.send_message(
                    chat_id=chat_id,
                    text="Бот Fit Player. Доступ только для администраторов.",
                    reply_markup=self._remove_keyboard(),
                )
                return
            await self.send_message(
                chat_id=chat_id,
                text=(
                    "Админ-панель Fit Player.\n"
                    "Сюда приходят отчёты о проблемах.\n\n"
                    "«Выдать подписку» — ручная выдача.\n"
                    "«Изменить дату подписки» — сдвиг dateEnd по email.\n"
                    "«Проверка: ВКЛ/ВЫКЛ» — remote_config.is_examination.\n"
                    "«Статус конфига» — текущие значения Remote Config."
                ),
                reply_markup=self._main_keyboard(),
            )
            return

        if not is_admin:
            self._dialogs.pop(chat_id, None)
            await self.send_message(
                chat_id=chat_id,
                text="Команды доступны только администраторам.",
                reply_markup=self._remove_keyboard(),
            )
            return

        if text == BTN_CANCEL or text.startswith("/cancel"):
            self._dialogs.pop(chat_id, None)
            await self.send_message(
                chat_id=chat_id,
                text="Отменено.",
                reply_markup=self._main_keyboard(),
            )
            return

        if text == BTN_GRANT or text.startswith("/grant"):
            self._dialogs[chat_id] = {"state": "awaiting_email"}
            await self.send_message(
                chat_id=chat_id,
                text="Введите email пользователя (как в приложении):",
                reply_markup=self._cancel_keyboard(),
            )
            return

        if text == BTN_EDIT_DATE or text.startswith("/editdate"):
            self._dialogs[chat_id] = {"state": "awaiting_date_email"}
            await self.send_message(
                chat_id=chat_id,
                text="Введите email пользователя, которому меняем дату подписки:",
                reply_markup=self._cancel_keyboard(),
            )
            return

        if text == BTN_EXAM_ON or text.startswith("/exam_on"):
            await self._set_examination(chat_id, enabled=True)
            return

        if text == BTN_EXAM_OFF or text.startswith("/exam_off"):
            await self._set_examination(chat_id, enabled=False)
            return

        if text == BTN_STATUS or text.startswith("/status"):
            await self._send_remote_config_status(chat_id)
            return

        dialog = self._dialogs.get(chat_id)
        if dialog and dialog.get("state") == "awaiting_email":
            await self._handle_email_input(chat_id, text)
            return
        if dialog and dialog.get("state") == "awaiting_date_email":
            await self._handle_date_email_input(chat_id, text)
            return
        if dialog and dialog.get("state") == "awaiting_date_value":
            await self._handle_date_value_input(chat_id, text)
            return

        await self.send_message(
            chat_id=chat_id,
            text="Выберите команду на клавиатуре.",
            reply_markup=self._main_keyboard(),
        )

    async def _handle_email_input(self, chat_id: int, text: str) -> None:
        email = text.strip()
        if not _EMAIL_RE.match(email):
            await self.send_message(
                chat_id=chat_id,
                text="Некорректный email. Пример: user@mail.ru\nПопробуйте ещё раз или нажмите Отмена.",
                reply_markup=self._cancel_keyboard(),
            )
            return

        try:
            found = self._firebase.find_user_by_email(email)
        except Exception:  # noqa: BLE001
            logger.exception("find_user_by_email failed")
            await self.send_message(
                chat_id=chat_id,
                text="Ошибка поиска в Firebase (возможно квота). Попробуйте позже.",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        if found is None:
            await self.send_message(
                chat_id=chat_id,
                text=f"Пользователь с email «{email}» не найден.",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        user_id, user_data = found
        try:
            plans = self._firebase.list_subscription_plans()
        except Exception:  # noqa: BLE001
            logger.exception("list_subscription_plans failed")
            await self.send_message(
                chat_id=chat_id,
                text="Не удалось загрузить тарифы из Firebase.",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        if not plans:
            await self.send_message(
                chat_id=chat_id,
                text="В коллекции Subscriptions нет тарифов.",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        self._dialogs[chat_id] = {
            "state": "awaiting_plan",
            "user_id": user_id,
            "email": str(user_data.get("email") or email),
            "plans": plans,
        }

        await self.send_message(
            chat_id=chat_id,
            text=(
                f"Найден: {user_data.get('email') or email}\n"
                f"uid: {user_id}\n\n"
                "Выберите тариф:"
            ),
            reply_markup=self._plans_inline_keyboard(plans),
        )

    async def _handle_date_email_input(self, chat_id: int, text: str) -> None:
        email = text.strip()
        if not _EMAIL_RE.match(email):
            await self.send_message(
                chat_id=chat_id,
                text="Некорректный email. Пример: user@mail.ru\nПопробуйте ещё раз или нажмите Отмена.",
                reply_markup=self._cancel_keyboard(),
            )
            return

        try:
            found = self._firebase.find_user_by_email(email)
        except Exception:  # noqa: BLE001
            logger.exception("find_user_by_email failed")
            await self.send_message(
                chat_id=chat_id,
                text="Ошибка поиска в Firebase (возможно квота). Попробуйте позже.",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        if found is None:
            await self.send_message(
                chat_id=chat_id,
                text=f"Пользователь с email «{email}» не найден.",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        user_id, user_data = found
        sub = self._firebase.parse_subscription(user_data, fallback_user_id=user_id)
        current_end = (
            self._format_end_date(sub.date_end) if sub is not None else "нет подписки"
        )
        self._dialogs[chat_id] = {
            "state": "awaiting_date_value",
            "user_id": user_id,
            "email": str(user_data.get("email") or email),
            "user_data": user_data,
        }
        await self.send_message(
            chat_id=chat_id,
            text=(
                f"Найден: {user_data.get('email') or email}\n"
                f"uid: {user_id}\n"
                f"Подписка сейчас до: {current_end}\n\n"
                "Введите новую дату окончания в формате ДД.ММ.ГГГГ\n"
                "Пример: 25.12.2026\n"
                "(конец этого дня, время Москва)"
            ),
            reply_markup=self._cancel_keyboard(),
        )

    async def _handle_date_value_input(self, chat_id: int, text: str) -> None:
        dialog = self._dialogs.get(chat_id) or {}
        parsed = self._parse_end_date(text)
        if parsed is None:
            await self.send_message(
                chat_id=chat_id,
                text="Некорректная дата. Нужен формат ДД.ММ.ГГГГ, например 25.12.2026.",
                reply_markup=self._cancel_keyboard(),
            )
            return

        now_ms = int(datetime.now(tz=_MSK).timestamp() * 1000)
        if parsed < now_ms:
            await self.send_message(
                chat_id=chat_id,
                text=(
                    "Дата в прошлом — изменения не делаю.\n"
                    "Введите сегодняшнюю или будущую дату в формате ДД.ММ.ГГГГ."
                ),
                reply_markup=self._cancel_keyboard(),
            )
            return

        user_id = str(dialog.get("user_id") or "")
        email = str(dialog.get("email") or "")
        user_data = dialog.get("user_data")
        if not user_id:
            self._dialogs.pop(chat_id, None)
            await self.send_message(
                chat_id=chat_id,
                text="Сессия устарела. Нажмите «Изменить дату подписки» снова.",
                reply_markup=self._main_keyboard(),
            )
            return

        try:
            sub = self._firebase.set_subscription_end_date(
                user_id=user_id,
                date_end_ms=parsed,
                user_data=user_data if isinstance(user_data, dict) else None,
            )
        except Exception as exc:  # noqa: BLE001
            logger.exception("set_subscription_end_date failed")
            await self.send_message(
                chat_id=chat_id,
                text=f"Не удалось обновить дату: {exc}",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        self._dialogs.pop(chat_id, None)
        await self.send_message(
            chat_id=chat_id,
            text=(
                f"✅ Дата подписки обновлена\n"
                f"Email: {email}\n"
                f"Тариф: {sub.name}\n"
                f"Новая дата окончания: {self._format_end_date(sub.date_end)}"
            ),
            reply_markup=self._main_keyboard(),
        )

    @staticmethod
    def _parse_end_date(text: str) -> Optional[int]:
        match = _DATE_RE.match(text.strip())
        if not match:
            return None
        day, month, year = (int(match.group(1)), int(match.group(2)), int(match.group(3)))
        try:
            end = datetime(year, month, day, tzinfo=_MSK).replace(
                hour=23, minute=59, second=59, microsecond=999000
            )
        except ValueError:
            return None
        return int(end.timestamp() * 1000)

    @staticmethod
    def _format_end_date(date_end_ms: int) -> str:
        if date_end_ms <= 0:
            return "нет"
        dt = datetime.fromtimestamp(date_end_ms / 1000, tz=_MSK)
        return dt.strftime("%d.%m.%Y %H:%M") + " МСК"

    async def _handle_callback(self, callback: dict[str, Any]) -> None:
        callback_id = str(callback.get("id") or "")
        data = str(callback.get("data") or "")
        message = callback.get("message") or {}
        chat = message.get("chat") or {}
        from_user = callback.get("from") or {}
        chat_id = chat.get("id")
        if chat_id is None:
            await self._answer_callback(callback_id, text="Нет chat_id")
            return
        chat_id = int(chat_id)
        username = from_user.get("username") or chat.get("username")
        if not self._admins.is_admin(
            chat_id=chat_id,
            username=str(username) if username else None,
        ):
            await self._answer_callback(callback_id, text="Только для админов")
            return

        if not data.startswith("grant:"):
            await self._answer_callback(callback_id)
            return

        raw_idx = data[len("grant:") :].strip()
        dialog = self._dialogs.get(chat_id)
        if not dialog or dialog.get("state") != "awaiting_plan":
            await self._answer_callback(
                callback_id,
                text="Сессия устарела. Нажмите «Выдать подписку» снова.",
            )
            return

        user_id = str(dialog.get("user_id") or "")
        email = str(dialog.get("email") or "")
        plans: list[dict[str, Any]] = list(dialog.get("plans") or [])
        try:
            plan_idx = int(raw_idx)
        except ValueError:
            await self._answer_callback(callback_id, text="Некорректный тариф")
            return
        if plan_idx < 0 or plan_idx >= len(plans):
            await self._answer_callback(callback_id, text="Тариф не найден")
            return
        plan = plans[plan_idx]

        try:
            sub = self._firebase.grant_manual_subscription(user_id=user_id, plan=plan)
        except Exception as exc:  # noqa: BLE001
            logger.exception("grant_manual_subscription failed")
            await self._answer_callback(callback_id, text="Ошибка записи")
            await self.send_message(
                chat_id=chat_id,
                text=f"Не удалось выдать подписку: {exc}",
                reply_markup=self._main_keyboard(),
            )
            self._dialogs.pop(chat_id, None)
            return

        self._dialogs.pop(chat_id, None)
        end_dt = datetime.fromtimestamp(sub.date_end / 1000, tz=timezone.utc)
        await self._answer_callback(callback_id, text="Выдано")
        await self.send_message(
            chat_id=chat_id,
            text=(
                f"✅ Подписка выдана\n"
                f"Email: {email}\n"
                f"Тариф: {sub.name}\n"
                f"До: {end_dt.strftime('%Y-%m-%d %H:%M')} UTC\n"
                f"autoRenew: off (ручная выдача)"
            ),
            reply_markup=self._main_keyboard(),
        )

    async def _set_examination(self, chat_id: int, *, enabled: bool) -> None:
        try:
            data = self._remote_config.set_is_examination(enabled)
        except Exception as exc:  # noqa: BLE001
            logger.exception("set_is_examination failed")
            await self.send_message(
                chat_id=chat_id,
                text=f"Не удалось обновить is_examination: {exc}",
                reply_markup=self._main_keyboard(),
            )
            return
        state = "ВКЛ" if data.get("is_examination") is True else "ВЫКЛ"
        await self.send_message(
            chat_id=chat_id,
            text=(
                f"✅ Режим проверки: {state}\n"
                f"is_examination={data.get('is_examination')}\n\n"
                "Клиенты подхватят значение при следующем запуске приложения "
                "(или из кэша Remote Config)."
            ),
            reply_markup=self._main_keyboard(),
        )

    async def _send_remote_config_status(self, chat_id: int) -> None:
        try:
            data = self._remote_config.get()
        except Exception as exc:  # noqa: BLE001
            logger.exception("get remote_config failed")
            await self.send_message(
                chat_id=chat_id,
                text=f"Не удалось прочитать remote_config: {exc}",
                reply_markup=self._main_keyboard(),
            )
            return
        exam = data.get("is_examination") is True
        await self.send_message(
            chat_id=chat_id,
            text=(
                "Remote Config (`config/remote_config`):\n"
                f"• is_examination: {exam} ({'ВКЛ' if exam else 'ВЫКЛ'})\n"
                f"• backend_base_url: {data.get('backend_base_url')}\n"
                f"• full_content_folder: {data.get('full_content_folder')}\n"
                f"• review_content_folder: {data.get('review_content_folder')}\n"
                f"• cloud_storage_mode: {data.get('cloud_storage_mode')}"
            ),
            reply_markup=self._main_keyboard(),
        )

    @staticmethod
    def _main_keyboard() -> dict[str, Any]:
        return {
            "keyboard": [
                [{"text": BTN_GRANT}],
                [{"text": BTN_EDIT_DATE}],
                [{"text": BTN_EXAM_ON}, {"text": BTN_EXAM_OFF}],
                [{"text": BTN_STATUS}],
            ],
            "resize_keyboard": True,
            "is_persistent": True,
        }

    @staticmethod
    def _cancel_keyboard() -> dict[str, Any]:
        return {
            "keyboard": [[{"text": BTN_CANCEL}]],
            "resize_keyboard": True,
        }

    @staticmethod
    def _remove_keyboard() -> dict[str, Any]:
        return {"remove_keyboard": True}

    @staticmethod
    def _plans_inline_keyboard(plans: list[dict[str, Any]]) -> dict[str, Any]:
        rows: list[list[dict[str, str]]] = []
        for idx, plan in enumerate(plans):
            name = str(plan.get("name") or "Тариф")
            amount = int(plan.get("amount") or 0)
            rub = amount / 100 if amount >= 100 else amount
            label = f"{name} — {rub:g} ₽"
            rows.append([{"text": label[:64], "callback_data": f"grant:{idx}"}])
        return {"inline_keyboard": rows}

    async def send_message(
        self,
        *,
        chat_id: int,
        text: str,
        reply_markup: Optional[dict[str, Any]] = None,
        parse_mode: Optional[str] = None,
    ) -> dict[str, Any]:
        payload: dict[str, Any] = {
            "chat_id": chat_id,
            "text": text[:4000],
            "disable_web_page_preview": True,
        }
        if reply_markup is not None:
            payload["reply_markup"] = reply_markup
        if parse_mode:
            payload["parse_mode"] = parse_mode
        async with httpx.AsyncClient(timeout=30.0) as client:
            response = await client.post(
                f"{TELEGRAM_API}/sendMessage",
                json=payload,
            )
            data = response.json()
            if not data.get("ok"):
                logger.warning("sendMessage failed chat=%s: %s", chat_id, data)
            return data

    async def _answer_callback(
        self,
        callback_id: str,
        *,
        text: str = "",
    ) -> None:
        if not callback_id:
            return
        payload: dict[str, Any] = {"callback_query_id": callback_id}
        if text:
            payload["text"] = text[:200]
            payload["show_alert"] = False
        async with httpx.AsyncClient(timeout=15.0) as client:
            await client.post(f"{TELEGRAM_API}/answerCallbackQuery", json=payload)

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
