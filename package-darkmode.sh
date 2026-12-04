#!/usr/bin/env bash
set -euo pipefail

EXT_DIR="${1:-nano-carbon-dark-mode}"
OUT_DIR="${2:-dist}"

if [ ! -f "$EXT_DIR/manifest.json" ]; then
  echo "Error: '$EXT_DIR/manifest.json' not found." >&2
  exit 1
fi

VERSION="$(python3 -c '
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    print(json.load(f).get("version", "0.0.0"))
' "$EXT_DIR/manifest.json")"

SLUG="$(basename "$EXT_DIR")"
STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

mkdir -p "$STAGE_DIR/pkg" "$OUT_DIR"

rsync -a \
  --exclude='.*' \
  --exclude='*.sh' \
  --exclude='*.md' \
  --exclude='*.map' \
  --exclude='web-ext-artifacts/' \
  --exclude='node_modules/' \
  "$EXT_DIR/" "$STAGE_DIR/pkg/"

if command -v web-ext >/dev/null 2>&1; then
  echo "Running web-ext lint..."
  web-ext lint --source-dir "$STAGE_DIR/pkg" || true
  echo "Building package with web-ext..."
  web-ext build --source-dir "$STAGE_DIR/pkg" --artifacts-dir "$STAGE_DIR/out" --overwrite-dest
  BUILT_ZIP="$(ls -t "$STAGE_DIR/out"/*.zip | head -n 1)"
  cp "$BUILT_ZIP" "$OUT_DIR/${SLUG}-${VERSION}.zip"
else
  echo "web-ext not found; creating zip directly with manifest.json at archive root..."
  (
    cd "$STAGE_DIR/pkg"
    zip -rq "$OLDPWD/$OUT_DIR/${SLUG}-${VERSION}.zip" . -x ".*" "*/.*"
  )
fi

echo "Packaged: $OUT_DIR/${SLUG}-${VERSION}.zip"s
