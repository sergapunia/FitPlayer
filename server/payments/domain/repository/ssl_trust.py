"""SSL trust для Tinkoff / НУЦ Минцифры.

Сертификаты TBank (*.tinkoff.ru) выданы Russian Trusted CA.
В Mozilla/certifi этого корня нет → CERTIFICATE_VERIFY_FAILED.
После установки НУЦ в систему используем /etc/ssl/certs/ca-certificates.crt.
"""

from __future__ import annotations

import logging
import os
from pathlib import Path

logger = logging.getLogger(__name__)

_SYSTEM_CA_CANDIDATES = (
    "/etc/ssl/certs/ca-certificates.crt",  # Debian/Ubuntu
    "/etc/pki/tls/certs/ca-bundle.crt",  # RHEL
)


def ssl_verify_path() -> str | bool:
    """Путь к CA-бандлу для httpx `verify=...`, иначе True (certifi)."""
    override = os.environ.get("SSL_CERT_FILE") or os.environ.get("REQUESTS_CA_BUNDLE")
    if override and Path(override).is_file():
        return override
    for path in _SYSTEM_CA_CANDIDATES:
        if Path(path).is_file():
            return path
    logger.warning(
        "System CA bundle not found; httpx will use certifi "
        "(Russian Trusted CA may be missing)"
    )
    return True
