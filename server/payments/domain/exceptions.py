from __future__ import annotations


class PaymentError(Exception):
    """Доменная ошибка модуля payments."""

    def __init__(
        self,
        message: str,
        *,
        code: str = "PAYMENT_ERROR",
        status_code: int = 400,
    ) -> None:
        super().__init__(message)
        self.message = message
        self.code = code
        self.status_code = status_code


class TinkoffApiError(PaymentError):
    def __init__(self, message: str, *, code: str = "TINKOFF_ERROR") -> None:
        super().__init__(message, code=code, status_code=502)
