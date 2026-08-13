from __future__ import annotations

import hashlib
import logging
from typing import Any, Optional

import httpx

from config.settings import settings
from payments.domain.exceptions import TinkoffApiError
from payments.domain.repository.ssl_trust import ssl_verify_path

logger = logging.getLogger(__name__)


class TinkoffRepository:
    """Прямые вызовы Tinkoff Acquiring API. Терминал выбирается per-request через is_debug."""

    def __init__(self) -> None:
        self._base_url = settings.tinkoff_base_url
        self._verify = ssl_verify_path()

    def _credentials(self, *, is_debug: bool) -> tuple[str, str]:
        return settings.load_tinkoff_terminal(is_debug=is_debug)

    def _token(self, params: dict[str, Any], password: str) -> str:
        token_params = {
            key: value
            for key, value in params.items()
            if not isinstance(value, (dict, list)) and key != "Token"
        }
        token_params["Password"] = password
        concatenated = "".join(str(token_params[k]) for k in sorted(token_params))
        return hashlib.sha256(concatenated.encode("utf-8")).hexdigest()

    def verify_notification_token(
        self,
        payload: dict[str, Any],
        *,
        is_debug: bool = False,
    ) -> bool:
        """Проверка Token из webhook NotificationURL."""
        received = str(payload.get("Token", "") or "")
        if not received:
            return False
        _, password = self._credentials(is_debug=is_debug)
        expected = self._token(payload, password)
        return expected.lower() == received.lower()

    def _client(self) -> httpx.AsyncClient:
        return httpx.AsyncClient(timeout=30.0, verify=self._verify)

    async def _post(
        self,
        method: str,
        params: dict[str, Any],
        *,
        is_debug: bool = False,
    ) -> dict[str, Any]:
        terminal_key, password = self._credentials(is_debug=is_debug)
        body = dict(params)
        body["TerminalKey"] = terminal_key
        body["Token"] = self._token(body, password)
        url = f"{self._base_url}/{method}"
        mode = "test" if is_debug else "prod"
        try:
            async with self._client() as client:
                response = await client.post(
                    url,
                    headers={
                        "Content-Type": "application/json",
                        "Accept": "application/json",
                    },
                    json=body,
                )
                if response.status_code >= 400:
                    raise TinkoffApiError(
                        f"Tinkoff {method} HTTP {response.status_code}: {response.text[:300]}",
                        code="TINKOFF_HTTP_ERROR",
                    )
                data = response.json()
                if not isinstance(data, dict):
                    raise TinkoffApiError(
                        f"Tinkoff {method}: неожиданный формат ответа",
                        code="TINKOFF_BAD_RESPONSE",
                    )
                logger.info(
                    "Tinkoff %s [%s] -> Success=%s Status=%s ErrorCode=%s RebillId=%s",
                    method,
                    mode,
                    data.get("Success"),
                    data.get("Status"),
                    data.get("ErrorCode"),
                    data.get("RebillId"),
                )
                return data
        except TinkoffApiError:
            raise
        except httpx.TimeoutException as exc:
            raise TinkoffApiError(
                f"Tinkoff {method}: timeout",
                code="TINKOFF_TIMEOUT",
            ) from exc
        except httpx.HTTPError as exc:
            raise TinkoffApiError(
                f"Tinkoff {method}: сетевая ошибка ({exc})",
                code="TINKOFF_NETWORK",
            ) from exc
        except ValueError as exc:
            raise TinkoffApiError(
                f"Tinkoff {method}: невалидный JSON",
                code="TINKOFF_BAD_JSON",
            ) from exc

    async def init_payment(
        self,
        *,
        amount: int,
        order_id: str,
        description: str,
        customer_key: Optional[str] = None,
        email: Optional[str] = None,
        phone: Optional[str] = None,
        notification_url: Optional[str] = None,
        recurrent: bool = False,
        is_debug: bool = False,
    ) -> dict[str, Any]:
        params: dict[str, Any] = {
            "Amount": amount,
            "OrderId": order_id,
            "Description": description,
        }
        if customer_key:
            params["CustomerKey"] = customer_key
        if recurrent:
            params["Recurrent"] = "Y"
            if not customer_key:
                raise TinkoffApiError(
                    "Для Recurrent=Y обязателен CustomerKey",
                    code="TINKOFF_RECURRENT_REQUIRES_CUSTOMER",
                )
        if notification_url:
            params["NotificationURL"] = notification_url

        receipt_email = (email or "").strip() or None
        receipt_phone = (phone or "").strip() or None
        if receipt_email or receipt_phone:
            params["Receipt"] = {
                "Email": receipt_email,
                "Phone": receipt_phone,
                "Taxation": "osn",
                "Items": [
                    {
                        "Name": description[:128],
                        "Price": amount,
                        "Quantity": 1,
                        "Amount": amount,
                        "Tax": "vat10",
                    }
                ],
            }
        return await self._post("Init", params, is_debug=is_debug)

    async def get_state(self, payment_id: str, *, is_debug: bool = False) -> dict[str, Any]:
        return await self._post(
            "GetState",
            {"PaymentId": str(payment_id)},
            is_debug=is_debug,
        )

    async def charge(
        self,
        *,
        payment_id: str,
        rebill_id: str,
        is_debug: bool = False,
    ) -> dict[str, Any]:
        return await self._post(
            "Charge",
            {
                "PaymentId": str(payment_id),
                "RebillId": str(rebill_id),
            },
            is_debug=is_debug,
        )

    async def get_card_list(
        self,
        customer_key: str,
        *,
        is_debug: bool = False,
    ) -> list[dict[str, Any]]:
        terminal_key, password = self._credentials(is_debug=is_debug)
        params = {
            "TerminalKey": terminal_key,
            "CustomerKey": customer_key,
        }
        body = dict(params)
        body["Token"] = self._token(body, password)
        url = f"{self._base_url}/GetCardList"
        try:
            async with self._client() as client:
                response = await client.post(
                    url,
                    headers={
                        "Content-Type": "application/json",
                        "Accept": "application/json",
                    },
                    json=body,
                )
                if response.status_code >= 400:
                    raise TinkoffApiError(
                        f"Tinkoff GetCardList HTTP {response.status_code}: {response.text[:300]}",
                        code="TINKOFF_HTTP_ERROR",
                    )
                data = response.json()
                if isinstance(data, list):
                    return [item for item in data if isinstance(item, dict)]
                if isinstance(data, dict):
                    if data.get("Success") is False:
                        raise TinkoffApiError(
                            str(data.get("Message") or "GetCardList failed"),
                            code=str(data.get("ErrorCode") or "TINKOFF_CARD_LIST"),
                        )
                    for key in ("Cards", "cards"):
                        value = data.get(key)
                        if isinstance(value, list):
                            return [item for item in value if isinstance(item, dict)]
                    for value in data.values():
                        if isinstance(value, list) and value and isinstance(value[0], dict):
                            if "RebillId" in value[0] or "CardId" in value[0]:
                                return [item for item in value if isinstance(item, dict)]
                return []
        except TinkoffApiError:
            raise
        except httpx.HTTPError as exc:
            raise TinkoffApiError(
                f"Tinkoff GetCardList: сетевая ошибка ({exc})",
                code="TINKOFF_NETWORK",
            ) from exc
        except ValueError as exc:
            raise TinkoffApiError(
                "Tinkoff GetCardList: невалидный JSON",
                code="TINKOFF_BAD_JSON",
            ) from exc

    async def cancel(
        self,
        payment_id: str,
        amount: int,
        *,
        is_debug: bool = False,
    ) -> dict[str, Any]:
        return await self._post(
            "Cancel",
            {
                "PaymentId": str(payment_id),
                "Amount": amount,
            },
            is_debug=is_debug,
        )
