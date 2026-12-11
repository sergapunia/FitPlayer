from __future__ import annotations

# Mail.ru WebDAV отклоняет часть символов в путях (например ':').
_FORBIDDEN = set('<>:"|?*\\')


def sanitize_segment(segment: str) -> str:
    out = []
    for ch in segment:
        if ch in _FORBIDDEN or ord(ch) < 32:
            out.append(" -" if ch == ":" else "_")
        else:
            out.append(ch)
    cleaned = "".join(out).strip().rstrip(".")
    return cleaned or "_"


def sanitize_mail_path(relative_path: str) -> str:
    """Путь для Mail: те же сегменты, но без запрещённых символов."""
    parts = [p for p in relative_path.strip("/").split("/") if p]
    return "/".join(sanitize_segment(p) for p in parts)
