#!/usr/bin/env bash
# Повышает версию и обновляет iOS-кеш Flutter/CocoaPods.
# Без git commit / push — только локальная подготовка к Archive.
#
# Использование:
#   ./bump_version.sh           # 1.0.7+7 → 1.0.8+8 (patch + build)
#   ./bump_version.sh patch     # то же
#   ./bump_version.sh minor     # 1.0.7+7 → 1.1.0+8
#   ./bump_version.sh major     # 1.0.7+7 → 2.0.0+8
#   ./bump_version.sh build     # 1.0.7+7 → 1.0.7+8 (только build)
#   ./bump_version.sh 1.0.9+9   # явная версия
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

PUBSPEC="pubspec.yaml"
VERSION_JSON="server/version.json"
MODE="${1:-patch}"

if [[ ! -f "$PUBSPEC" ]]; then
  echo "❌ Не найден $PUBSPEC"
  exit 1
fi

if ! command -v flutter >/dev/null 2>&1; then
  echo "❌ flutter не найден в PATH"
  exit 1
fi

VERSION_LINE="$(grep '^version: ' "$PUBSPEC")"
CURRENT_VERSION="${VERSION_LINE#version: }"
VERSION_PART="${CURRENT_VERSION%%+*}"
BUILD_PART="${CURRENT_VERSION##*+}"

MAJOR="$(echo "$VERSION_PART" | cut -d'.' -f1)"
MINOR="$(echo "$VERSION_PART" | cut -d'.' -f2)"
PATCH="$(echo "$VERSION_PART" | cut -d'.' -f3)"

case "$MODE" in
  patch)
    NEW_VERSION_PART="${MAJOR}.${MINOR}.$((PATCH + 1))"
    NEW_BUILD_PART=$((BUILD_PART + 1))
    ;;
  minor)
    NEW_VERSION_PART="${MAJOR}.$((MINOR + 1)).0"
    NEW_BUILD_PART=$((BUILD_PART + 1))
    ;;
  major)
    NEW_VERSION_PART="$((MAJOR + 1)).0.0"
    NEW_BUILD_PART=$((BUILD_PART + 1))
    ;;
  build)
    NEW_VERSION_PART="$VERSION_PART"
    NEW_BUILD_PART=$((BUILD_PART + 1))
    ;;
  *+*)
    NEW_VERSION="$MODE"
    NEW_VERSION_PART="${NEW_VERSION%%+*}"
    NEW_BUILD_PART="${NEW_VERSION##*+}"
    ;;
  *)
    echo "❌ Неизвестный режим: $MODE"
    echo "   Допустимо: patch | minor | major | build | X.Y.Z+N"
    exit 1
    ;;
esac

if [[ -z "${NEW_VERSION:-}" ]]; then
  NEW_VERSION="${NEW_VERSION_PART}+${NEW_BUILD_PART}"
fi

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

REPORT_DIALOG="lib/modules/support/presentation/widgets/report_problem_dialog.dart"
if [[ -f "$REPORT_DIALOG" ]]; then
  perl -i -pe "s/appVersion: '[^']*'/appVersion: '$NEW_VERSION'/" "$REPORT_DIALOG" || true
fi

echo "🧹 flutter pub get"
flutter pub get

echo "📱 flutter build ios --config-only --release"
flutter build ios --config-only --release

if [[ -f "ios/Flutter/Generated.xcconfig" ]]; then
  echo "—— Generated.xcconfig ——"
  grep -E 'FLUTTER_BUILD_NAME|FLUTTER_BUILD_NUMBER' ios/Flutter/Generated.xcconfig
fi

echo "📦 pod install"
cd ios
if command -v pod >/dev/null 2>&1; then
  pod install
  if [[ -f Podfile.lock && -f Pods/Manifest.lock ]]; then
    if diff -q Podfile.lock Pods/Manifest.lock >/dev/null; then
      echo "✅ Pods синхронизированы"
    else
      echo "⚠️ Podfile.lock и Manifest.lock различаются"
      exit 1
    fi
  else
    echo "❌ Нет Podfile.lock или Pods/Manifest.lock"
    exit 1
  fi
else
  echo "⚠️ pod не найден — пропусти pod install"
fi
cd "$ROOT_DIR"

echo ""
echo "✅ Готово: $NEW_VERSION"
echo "   Дальше в Xcode: Clean Build Folder → Archive"
echo "   Ожидай в Organizer: ${NEW_VERSION_PART} (${NEW_BUILD_PART})"
