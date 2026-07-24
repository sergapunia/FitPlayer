#!/usr/bin/env bash
# Локальный релизный пуш:
# 1) bump версии в pubspec.yaml
# 2) обновляет server/version.json
# 3) commit + push в main → GitHub Actions соберёт APK и задеплоит server/
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

PUBSPEC="pubspec.yaml"
VERSION_JSON="server/version.json"
BRANCH="${DEPLOY_BRANCH:-main}"

if [[ ! -f "$PUBSPEC" ]]; then
  echo "❌ Не найден $PUBSPEC. Запускай из корня проекта."
  exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "❌ Это не git-репозиторий."
  exit 1
fi

CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [[ "$CURRENT_BRANCH" != "$BRANCH" ]]; then
  echo "⚠️ Сейчас ветка '$CURRENT_BRANCH'. Скрипт пушит в '$BRANCH'."
  read -r -p "Продолжить? [y/N] " answer
  if [[ ! "$answer" =~ ^[Yy]$ ]]; then
    exit 1
  fi
fi

VERSION_LINE="$(grep '^version: ' "$PUBSPEC")"
CURRENT_VERSION="${VERSION_LINE#version: }"
VERSION_PART="${CURRENT_VERSION%%+*}"
BUILD_PART="${CURRENT_VERSION##*+}"

MAJOR="$(echo "$VERSION_PART" | cut -d'.' -f1)"
MINOR="$(echo "$VERSION_PART" | cut -d'.' -f2)"
PATCH="$(echo "$VERSION_PART" | cut -d'.' -f3)"
NEW_PATCH=$((PATCH + 1))
NEW_VERSION_PART="${MAJOR}.${MINOR}.${NEW_PATCH}"
NEW_BUILD_PART=$((BUILD_PART + 1))
NEW_VERSION="${NEW_VERSION_PART}+${NEW_BUILD_PART}"

echo "🆙 Версия: $CURRENT_VERSION → $NEW_VERSION"

perl -i -pe "s/^version: .*/version: $NEW_VERSION/" "$PUBSPEC"

mkdir -p "$(dirname "$VERSION_JSON")"
cat > "$VERSION_JSON" <<EOF
{
  "version": "$NEW_VERSION",
  "apk": "app-release.apk",
  "updatedAt": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
}
EOF

# Синхронизируем версию в UI-отчётах о проблемах, если файл есть
REPORT_DIALOG="lib/modules/support/presentation/widgets/report_problem_dialog.dart"
if [[ -f "$REPORT_DIALOG" ]]; then
  perl -i -pe "s/appVersion: '[^']*'/appVersion: '$NEW_VERSION'/" "$REPORT_DIALOG" || true
fi

echo "📦 git add / commit / push → origin/$BRANCH"
git add -A

if git diff --cached --quiet; then
  echo "⚠️ Нет изменений для коммита. Пушу текущий HEAD..."
else
  git commit -m "$(cat <<EOF
release: $NEW_VERSION

Bump app version and trigger APK + server deploy.
EOF
)"
fi

git push -u origin "$BRANCH"
echo "✅ Пуш выполнен. Смотри GitHub Actions: Full FitPlayer Deploy"
echo "   https://github.com/sergapunia/FitPlayer/actions"
