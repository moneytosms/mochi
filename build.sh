#!/usr/bin/env bash
# Builds Mochi.app.
#   ./build.sh               build, install to /Applications, launch
#   ./build.sh --no-install  just build into ./build/Mochi.app
#   ./build.sh --dmg         also make ./build/Mochi.dmg (implies --no-install)
#   ./build.sh --universal   Apple Silicon + Intel binary (needs full Xcode)
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Mochi"
APP="build/$APP_NAME.app"
INSTALL=1
DMG=0
ARCH_FLAGS=()

for arg in "$@"; do
  case "$arg" in
    --no-install) INSTALL=0 ;;
    --dmg) DMG=1; INSTALL=0 ;;
    --universal) ARCH_FLAGS=(--arch arm64 --arch x86_64) ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg"; exit 1 ;;
  esac
done

if ! xcode-select -p >/dev/null 2>&1 || ! command -v swift >/dev/null 2>&1; then
  echo "x Swift isn't installed yet. Run: xcode-select --install"
  exit 1
fi
echo "> $(swift --version 2>&1 | head -n 1)"

echo "> Compiling (release)"
swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}
BIN="$(swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)/$APP_NAME"

echo "> Bundling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
strip -x "$APP/Contents/MacOS/$APP_NAME" # drop debug symbols, roughly halves the size
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Stamp the real version from git: tag v0.1.2 -> 0.1.2, commits after it -> 0.1.2-dev.
PLIST="$APP/Contents/Info.plist"
if git rev-parse --git-dir >/dev/null 2>&1; then
  TAG="$(git describe --tags --abbrev=0 2>/dev/null || true)"
  if [ -n "$TAG" ]; then
    VERSION="${TAG#v}"
    git describe --tags --exact-match >/dev/null 2>&1 || VERSION="$VERSION-dev"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
  fi
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(git rev-list --count HEAD)" "$PLIST"
  /usr/libexec/PlistBuddy -c "Add :MochiCommit string $(git rev-parse --short HEAD)" "$PLIST"
fi
echo "  version $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST") (build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST"))"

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
echo "  $(du -sh "$APP" | cut -f1) on disk"

if [ "$DMG" = 1 ]; then
  echo "> Making build/$APP_NAME.dmg"
  STAGE="$(mktemp -d)"
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  rm -f "build/$APP_NAME.dmg"
  hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO "build/$APP_NAME.dmg" >/dev/null
  rm -rf "$STAGE"
  echo "Done. build/$APP_NAME.dmg"
elif [ "$INSTALL" = 1 ]; then
  echo "> Installing to /Applications"
  pkill -x "$APP_NAME" 2>/dev/null || true
  sleep 0.5
  rm -rf "/Applications/$APP_NAME.app"
  cp -R "$APP" /Applications/
  open "/Applications/$APP_NAME.app"
  echo "Done. Mochi is in your menu bar and Dock."
else
  echo "Done. Built $APP"
fi
