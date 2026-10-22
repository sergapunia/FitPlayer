from __future__ import annotations

from typing import Any


def as_int(value: Any, default: int = 0) -> int:
    if value is None:
        return default
    if isinstance(value, bool):
        return int(value)
    if isinstance(value, (list, tuple)) and value:
        return as_int(value[0], default)
    timestamp = getattr(value, "timestamp", None)
    if callable(timestamp):
        try:
            return int(timestamp() * 1000)
        except Exception:  # noqa: BLE001
            pass
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


def as_str(value: Any, default: str = "") -> str:
    if value is None:
        return default
    return str(value)


def as_bool(value: Any, default: bool = False) -> bool:
    if value is None:
        return default
    if isinstance(value, bool):
        return value
    if isinstance(value, str):
        return value.strip().lower() in {"1", "true", "yes", "y"}
    return bool(value)


def payable_plans(raw: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Оставляет только тарифы, которые можно показать и оплатить."""
    items: list[dict[str, Any]] = []
    for plan in raw:
        plan_id = as_str(plan.get("id"))
        amount = as_int(plan.get("amount"))
        duration_days = as_int(plan.get("durationDays"))
        if not plan_id or amount <= 0 or duration_days <= 0:
            continue
        items.append(
            {
                "id": plan_id,
                "name": as_str(plan.get("name"), "Подписка"),
                "amount": amount,
                "durationDays": duration_days,
            }
        )
    return items
