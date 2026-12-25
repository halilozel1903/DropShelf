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

APP="$(find "$PWD/build/Build/Products" -maxdepth 2 -name "$SCHEME.app" | head -n 1)"
[ -n "$APP" ] || { echo "Could not find $SCHEME.app in build/Build/Products" >&2; exit 1; }

# The rest of the screen should be nothing but the desktop.
osascript -e 'tell application "Finder" to close every window' > /dev/null 2>&1 || true
if [ -n "${CI:-}" ]; then
  # GitHub's Macs have a black desktop.
  ls "/System/Library/Desktop Pictures" "/System/Library/Desktop Pictures/Solid Colors" || true
  osascript -e 'with timeout of 20 seconds' \
    -e 'tell application "System Events" to tell every desktop to set picture to "/System/Library/Desktop Pictures/Solid Colors/Stone.png"' \
    -e 'end timeout' || true
  sleep 3
fi

capture() {
  local scene="$1" file="$TMP/$1.png" region="$TMP/$1.txt" waited=0 bytes
  # Through open, so that the app comes to the front. The other arguments keep macOS from restoring windows of an earlier
  # run, and hide the scroll bars that a Mac without a trackpad always shows.
  open -n "$APP" --stderr "$TMP/$scene.log" --args -screenshot "$scene" -screenshot-region "$region" \
    -ApplePersistenceIgnoreState YES -AppleShowScrollBars WhenScrolling
  while [ ! -s "$region" ] && [ "$waited" -lt 60 ]; do
    sleep 1
    waited=$((waited + 1))
  done
  if [ -s "$region" ]; then
    echo "$scene is at $(cat "$region")"
    screencapture -x -R "$(cat "$region")" "$file" || true
  else
    echo "$scene did not get ready" >&2
    tail -n 20 "$TMP/$scene.log" >&2 || true
  fi
  pkill -f "$APP/Contents/MacOS/$SCHEME" || true
  sleep 1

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
