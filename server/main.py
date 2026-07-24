"""Точка входа сервера.

Запуск:
  ./start.sh
"""

from __future__ import annotations

import uvicorn

from api_fastapi.app import create_app
from config.settings import settings

app = create_app()


def main() -> None:
    # reload только локально через RELOAD=true; на проде systemd без reload
    uvicorn.run(
        "main:app",
        host=settings.host,
        port=settings.port,
        reload=settings.reload,
    )


if __name__ == "__main__":
    main()
