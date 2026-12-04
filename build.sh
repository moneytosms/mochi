#!/usr/bin/env bash
# Builds Mochi.app and installs it to /Applications.
#   ./build.sh               build, install, launch
#   ./build.sh --no-install  just build into ./build/Mochi.app
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Mochi"
APP="build/$APP_NAME.app"
INSTALL=1

for arg in "$@"; do
  case "$arg" in
    --no-install) INSTALL=0 ;;
    -h|--help) sed -n '2,4p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg"; exit 1 ;;
  esac
done

if ! xcode-select -p >/dev/null 2>&1 || ! command -v swift >/dev/null 2>&1; then
  echo "x Swift isn't installed yet."
  echo "  Run:  xcode-select --install"
  echo "  Then run ./build.sh again."
  exit 1
fi
echo "> $(swift --version 2>&1 | head -n 1)"

echo "> Compiling (release)"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/$APP_NAME"

echo "> Bundling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP/Contents/Info.plist"

echo "> Drawing the app icon"
TMP="$(mktemp -d)"
if "$BIN" --render-icon "$TMP/icon.png" 2>/dev/null && [ -f "$TMP/icon.png" ]; then
  ICONSET="$TMP/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for s in 16 32 128 256 512; do
    sips -z "$s" "$s" "$TMP/icon.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z "$((s * 2))" "$((s * 2))" "$TMP/icon.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
else
  echo "  (skipped, the app still works without it)"
fi
rm -rf "$TMP"

echo "> Signing (ad-hoc)"
codesign --force --deep --sign - "$APP" >/dev/null

if [ "$INSTALL" = 1 ]; then
  echo "> Installing to /Applications"
  pkill -x "$APP_NAME" 2>/dev/null || true
  sleep 0.5
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP" /Applications/
  open "/Applications/$APP_NAME.app"
  echo "Done. Mochi is in your menu bar."
else
  echo "Done. Built $APP"
fi
