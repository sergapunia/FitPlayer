#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

VENV_DIR=".venv"
PYTHON_BIN="${PYTHON_BIN:-python3}"

if [[ ! -d "$VENV_DIR" ]]; then
  echo "[server] Создаю venv ($VENV_DIR)..."
  "$PYTHON_BIN" -m venv "$VENV_DIR"
fi

# shellcheck disable=SC1091
source "$VENV_DIR/bin/activate"

echo "[server] Устанавливаю зависимости..."
python -m pip install --upgrade pip
python -m pip install -r requirements.txt

if [[ ! -f ".env" && -f ".env.example" ]]; then
  echo "[server] .env не найден — копирую из .env.example"
  cp .env.example .env
fi

echo "[server] Запуск main.py..."
exec python main.py
