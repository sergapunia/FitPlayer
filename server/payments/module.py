from fastapi import FastAPI

from payments.router import router as payments_router


def register_payments_module(app: FastAPI) -> None:
    """Подключает модуль payments к FastAPI-приложению."""
    app.include_router(payments_router)
