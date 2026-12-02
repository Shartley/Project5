#!/usr/bin/env bash
# Build the Quest app from the current checkout with a dated app name, then install it on the
# connected headset.
#   tools/quest_build.sh
# The app shows as "Awakening MMDD-HHMM <commit>" in the headset's Unknown Sources, so builds are told apart.
# Builds from the working tree as it is (commit first if you want the name to match the code).
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
# A missing asset source exports silently and leaves the headset in a black void, so refuse first.
MISSING=""
for f in $(git ls-files '*.import'); do [ -e "${f%.import}" ] || MISSING="$MISSING ${f%.import}"; done
if [ -n "$MISSING" ]; then echo "Missing asset sources (restore them first):$MISSING"; exit 1; fi
COMMIT="$(git rev-parse --short HEAD)"
STAMP="$(date +%m%d-%H%M)"
LABEL="Awakening $STAMP $COMMIT"
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
ADB="$HOME/Library/Android/sdk/platform-tools/adb"
OUT="$REPO/exports/awakening-$STAMP-$COMMIT.apk"
PRESETS="$REPO/export_presets.cfg"
BACKUP="$(mktemp)"

cp "$PRESETS" "$BACKUP"
restore() {
  cp "$BACKUP" "$PRESETS"; rm -f "$BACKUP"
  git -C "$REPO" checkout -- android/build 2>/dev/null || true  # the export rewrites tracked manifest files
}
trap restore EXIT
sed -i '' "s|^package/name=.*|package/name=\"$LABEL\"|" "$PRESETS"
mkdir -p "$REPO/exports"
echo "Building $LABEL ..."
GODOT_MCP_DISABLE_SERVER=1 "$GODOT" --headless --path . --xr-mode off --export-debug "Quest Debug" "$OUT" >/dev/null 2>&1
SIZE=$(stat -f %z "$OUT" 2>/dev/null || echo 0)
if [ "$SIZE" -lt 90000000 ]; then
  echo "Build failed or incomplete ($SIZE bytes): $OUT"; exit 1
fi
echo "Built $OUT ($((SIZE / 1048576)) MB)"
if "$ADB" devices | grep -q "device$"; then
  "$ADB" install -r "$OUT" | tail -1
  echo "Installed as: $LABEL"
else
  echo "Headset not ready (unplugged or not allowed). Install later with:"
  echo "  $ADB install -r $OUT"
fi
