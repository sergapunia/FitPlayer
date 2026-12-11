from __future__ import annotations

import argparse
import sys
from pathlib import Path

_SERVER_DIR = Path(__file__).resolve().parent.parent
if str(_SERVER_DIR) not in sys.path:
    sys.path.insert(0, str(_SERVER_DIR))

from cloud_sync.config import CloudSyncConfig
from cloud_sync.mail_webdav_client import MailWebDavClient
from cloud_sync.state_store import StateStore
from cloud_sync.sync_logger import SyncLogger
from cloud_sync.sync_service import SyncService
from cloud_sync.yandex_client import YandexClient


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Зеркалирование Yandex Disk LM/LM2 → Mail.ru WebDAV",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Только обход и сравнение, без upload",
    )
    parser.add_argument(
        "--retry-failed",
        action="store_true",
        help="Повторить только файлы из state.failed",
    )
    parser.add_argument(
        "--roots",
        nargs="+",
        default=None,
        help="Корни для синка, по умолчанию LM1 LM2",
    )
    parser.add_argument(
        "--session-name",
        default=None,
        help="Имя лог-файла без расширения",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    base = CloudSyncConfig()
    roots = tuple(args.roots) if args.roots else base.roots
    normalized = tuple("LM1" if r == "LM" else r for r in roots)
    config = CloudSyncConfig(
        dry_run=args.dry_run or base.dry_run,
        roots=normalized,
        root_mail_map=base.root_mail_map,
        retry_failed_only=bool(args.retry_failed),
        max_retries=base.max_retries if not args.retry_failed else 8,
    )
    config.validate()

    session = args.session_name
    if session is None and args.retry_failed:
        session = "retry_failed"
    log = SyncLogger(config.log_dir, session_name=session)
    state = StateStore(config.state_dir / "yandex_to_mail_state.json")
    yandex = YandexClient(config, log)
    mail = MailWebDavClient(config, log)

    try:
        service = SyncService(config, log, yandex, mail, state)
        stats = service.run()
        return 1 if stats.failed else 0
    except KeyboardInterrupt:
        log.warning("Interrupted by user")
        return 130
    except Exception as exc:  # noqa: BLE001
        log.error(f"Fatal: {exc}")
        return 2
    finally:
        yandex.close()
        mail.close()
        # MailCloudApi создаётся внутри SyncService и закроется с процессом.


if __name__ == "__main__":
    raise SystemExit(main())
