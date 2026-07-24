from fastapi import FastAPI

from log_bot.router import router as support_router


def register_log_bot_module(app: FastAPI) -> None:
    app.include_router(support_router)
