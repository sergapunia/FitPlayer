from __future__ import annotations

import logging
from contextlib import asynccontextmanager
from typing import AsyncIterator

from apscheduler.schedulers.asyncio import AsyncIOScheduler
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from config.settings import settings
from log_bot.domain.services.telegram_bot_service import get_bot_service
from log_bot.module import register_log_bot_module
from payments.domain.services.firebase_client import init_firebase
from payments.domain.services.payment_service import PaymentService
from payments.module import register_payments_module

logger = logging.getLogger(__name__)


def _setup_logging() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
    )


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    _setup_logging()
    init_firebase()

    payment_service = PaymentService()
    bootstrap = payment_service.bootstrap_subscriptions()
    logger.info(
        "Subscriptions bootstrap done: active=%s expired=%s migrated=%s",
        bootstrap.active,
        bootstrap.expired,
        bootstrap.migrated,
    )
    logger.info("Tinkoff terminals: per-request isDebug (default prod)")

    # Сразу после старта — попытка автопродления просроченных
    await payment_service.process_subscription_cycle()

    scheduler = AsyncIOScheduler()
    scheduler.add_job(
        payment_service.process_subscription_cycle,
        "interval",
        seconds=settings.subscription_cleanup_interval_sec,
        id="subscription_cycle",
        replace_existing=True,
        max_instances=1,
        coalesce=True,
    )
    scheduler.start()
    logger.info(
        "Subscription auto-renew cycle every %s sec",
        settings.subscription_cleanup_interval_sec,
    )

    bot = get_bot_service()
    await bot.start_polling()

    yield

    await bot.stop_polling()
    scheduler.shutdown(wait=False)


def create_app() -> FastAPI:
    app = FastAPI(
        title="Fit Player Server",
        version="1.0.0",
        lifespan=lifespan,
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    register_payments_module(app)
    register_log_bot_module(app)

    @app.get("/health")
    async def health() -> dict:
        return {
            "status": "ok",
            "tinkoffMode": "per-request",
            "defaultTinkoffMode": "prod",
        }

    return app
