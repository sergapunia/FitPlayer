from __future__ import annotations

import json
from pathlib import Path
from typing import Any


class StateStore:
    """Resume: уже успешно залитые файлы (path → size)."""

    def __init__(self, path: Path) -> None:
        self.path = path
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self._data: dict[str, Any] = {"completed": {}, "failed": {}}
        self._load()

    def _load(self) -> None:
        if not self.path.exists():
            return
        try:
            raw = json.loads(self.path.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                self._data["completed"] = dict(raw.get("completed") or {})
                self._data["failed"] = dict(raw.get("failed") or {})
        except Exception:
            self._data = {"completed": {}, "failed": {}}

    def save(self) -> None:
        self.path.write_text(
            json.dumps(self._data, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

    def is_completed(self, relative_path: str, size: int) -> bool:
        item = self._data["completed"].get(relative_path)
        if not isinstance(item, dict):
            return False
        try:
            return int(item.get("size", -1)) == int(size)
        except (TypeError, ValueError):
            return False

    def mark_completed(self, relative_path: str, size: int) -> None:
        self._data["completed"][relative_path] = {"size": int(size)}
        self._data["failed"].pop(relative_path, None)
        self.save()

    def mark_failed(self, relative_path: str, error: str) -> None:
        self._data["failed"][relative_path] = {"error": error[:2000]}
        self.save()

    def clear_failed(self, relative_path: str) -> None:
        if relative_path in self._data["failed"]:
            self._data["failed"].pop(relative_path, None)
            self.save()

    def completed_count(self) -> int:
        return len(self._data["completed"])

    def failed_items(self) -> dict[str, Any]:
        return dict(self._data["failed"])

    def take_failed_paths(self) -> list[str]:
        return sorted(self._data["failed"].keys())
