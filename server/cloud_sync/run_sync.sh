#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

PYTHON="${ROOT_DIR}/.venv/bin/python"
if [[ ! -x "$PYTHON" ]]; then
  PYTHON="$(command -v python3)"
fi

LOG_DIR="${ROOT_DIR}/cloud_sync/logs"
mkdir -p "$LOG_DIR" "${ROOT_DIR}/cloud_sync/state" "${ROOT_DIR}/cloud_sync/tmp"

export PYTHONUNBUFFERED=1
nohup "$PYTHON" -m cloud_sync "$@" >>"$LOG_DIR/nohup_stdout.txt" 2>&1 &
echo $! >"$LOG_DIR/cloud_sync.pid"
echo "started pid=$(cat "$LOG_DIR/cloud_sync.pid")"
echo "status: $LOG_DIR/status.txt"
echo "logs:   $LOG_DIR/latest.txt"
