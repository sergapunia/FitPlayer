from __future__ import annotations

import time
from dataclasses import dataclass, field

from fastapi import Request
from starlette.responses import JSONResponse


@dataclass
class RateLimiter:
    window_sec: int = 600
    max_hits: int = 6
    _hits: dict[str, list[float]] = field(default_factory=dict)

    def allow(self, key: str) -> bool:
        now = time.time()
        bucket = [t for t in self._hits.get(key, []) if now - t < self.window_sec]
        if len(bucket) >= self.max_hits:
            self._hits[key] = bucket
            return False
        bucket.append(now)
        self._hits[key] = bucket
        return True


@dataclass
class PathLimiter:
    prefixes: tuple[str, ...]
    limiter: RateLimiter


# Отдельные окна на дорогие/опасные роуты + общий потолок на IP.
_PATH_LIMITERS = (
    PathLimiter(("/payments/init",), RateLimiter(window_sec=600, max_hits=8)),
    PathLimiter(("/payments/cancel",), RateLimiter(window_sec=600, max_hits=5)),
    PathLimiter(
        ("/payments/confirm", "/payments/status"),
        RateLimiter(window_sec=60, max_hits=30),
    ),
    PathLimiter(("/payments/subscription",), RateLimiter(window_sec=60, max_hits=40)),
    PathLimiter(("/payments/plans",), RateLimiter(window_sec=60, max_hits=40)),
    PathLimiter(("/payments/notification",), RateLimiter(window_sec=60, max_hits=120)),
    PathLimiter(("/support/report",), RateLimiter(window_sec=600, max_hits=8)),
    PathLimiter(("/support/bot",), RateLimiter(window_sec=60, max_hits=10)),
)
_GLOBAL = RateLimiter(window_sec=60, max_hits=90)
_SKIP = frozenset({"/health", "/", "/favicon.ico"})
_MAX_BUCKETS = 8000


def _client_ip(request: Request) -> str:
    if request.client and request.client.host:
        return request.client.host
    return "unknown"


def _gc_if_needed(limiter: RateLimiter) -> None:
    if len(limiter._hits) <= _MAX_BUCKETS:
        return
    now = time.time()
    limiter._hits = {
        key: hits
        for key, hits in limiter._hits.items()
        if hits and now - hits[-1] < limiter.window_sec
    }


def _limiter_for(path: str) -> RateLimiter | None:
    for item in _PATH_LIMITERS:
        if any(path.startswith(prefix) for prefix in item.prefixes):
            return item.limiter
    return None


def _too_many() -> JSONResponse:
    return JSONResponse(
        status_code=429,
        content={
            "detail": {
                "errorCode": "RATE_LIMIT",
                "message": "Слишком много запросов, подождите",
            }
        },
    )


async def rate_limit_middleware(request: Request, call_next):
    path = request.url.path
    if request.method == "OPTIONS" or path in _SKIP:
        return await call_next(request)

    ip = _client_ip(request)
    _gc_if_needed(_GLOBAL)
    if not _GLOBAL.allow(f"all:{ip}"):
        return _too_many()

    specific = _limiter_for(path)
    if specific is not None:
        _gc_if_needed(specific)
        if not specific.allow(ip):
            return _too_many()

    return await call_next(request)
