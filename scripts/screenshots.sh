#!/usr/bin/env bash
# Captures the README screenshots of the example app on the Mac that runs this.
# Usage: scripts/screenshots.sh <scene> [<scene> ...]
# Writes docs/screenshots/mac-<scene>.png.
#
# The shelf is a window of its own, so this captures the part of the screen with both windows. The app writes that part
# as "x,y,width,height" into a file once the shelf is open.
set -euo pipefail

SCHEME=Wayfarer
OUT="docs/screenshots"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"

xcodebuild build \
  -project Example/DropShelfDemo.xcodeproj \
  -scheme "$SCHEME" \
  -destination 'platform=macOS' \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= | tail -n 5

BIN="$(find build/Build/Products -maxdepth 2 -name "$SCHEME.app" | head -n 1)/Contents/MacOS/$SCHEME"
[ -x "$BIN" ] || { echo "Could not find $SCHEME.app in build/Build/Products" >&2; exit 1; }

# The rest of the screen should be nothing but the desktop.
osascript -e 'tell application "Finder" to close every window' > /dev/null 2>&1 || true

capture() {
  local scene="$1" file="$TMP/$1.png" region="$TMP/$1.txt" pid waited=0 bytes
  # -ApplePersistenceIgnoreState keeps macOS from restoring windows of an earlier run.
  "$BIN" -screenshot "$scene" -screenshot-region "$region" -ApplePersistenceIgnoreState YES > "$TMP/$scene.log" 2>&1 &
  pid=$!
  while [ ! -s "$region" ] && [ "$waited" -lt 60 ] && kill -0 "$pid" 2> /dev/null; do
    sleep 1
    waited=$((waited + 1))
  done
  if [ -s "$region" ]; then
    echo "$scene is at $(cat "$region")"
    screencapture -x -R "$(cat "$region")" "$file" || true
  else
    echo "$scene did not get ready" >&2
    tail -n 20 "$TMP/$scene.log" >&2
  fi
  kill "$pid" 2> /dev/null || true
  wait "$pid" 2> /dev/null || true

  # An empty screen compresses to far less.
  bytes="$( [ -f "$file" ] && wc -c < "$file" | tr -d ' ' || echo 0)"
  if [ "$bytes" -lt 150000 ]; then
    echo "The capture of $scene is missing or blank ($bytes bytes)" >&2
    return 1
  fi
  mv "$file" "$OUT/mac-$scene.png"
  echo "Captured $OUT/mac-$scene.png ($bytes bytes)"
}

for scene in "$@"; do
  capture "$scene" || { echo "Trying $scene again"; capture "$scene"; }
done
