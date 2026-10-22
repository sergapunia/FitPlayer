#!/bin/sh
# Генерирует минимальные dSYM для prebuilt media_kit (Ass/Avcodec и др.),
# чтобы убрать "Upload Symbols Failed" при загрузке в App Store Connect.
set -e

FRAMEWORKS_DIR="${BUILT_PRODUCTS_DIR}/${FRAMEWORKS_FOLDER_PATH}"
DSYM_DIR="${DWARF_DSYM_FOLDER_PATH}"

if [ ! -d "$FRAMEWORKS_DIR" ]; then
  echo "note: frameworks dir missing, skip media_kit dSYMs"
  exit 0
fi

mkdir -p "$DSYM_DIR"

for fw_path in "$FRAMEWORKS_DIR"/*.framework; do
  [ -d "$fw_path" ] || continue
  name="$(basename "$fw_path" .framework)"
  binary="$fw_path/$name"
  [ -f "$binary" ] || continue

  out="$DSYM_DIR/${name}.framework.dSYM"
  if [ -d "$out" ]; then
    continue
  fi

  echo "Generating dSYM for ${name}.framework"
  /usr/bin/dsymutil "$binary" -o "$out" || true
done
