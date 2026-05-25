#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIGURATION="${CONFIGURATION:-debug}"
CODE_SIGN_IDENTITY="${CODE_SIGN_IDENTITY:--}"
APP_VERSION="${STARLINK_STATUS_VERSION:-0.1.1}"
BUILD_NUMBER="${STARLINK_STATUS_BUILD_NUMBER:-2}"
APP_NAME="StarlinkStatus"
APP_DISPLAY_NAME="Starlink Status"
APP_DIR="$ROOT_DIR/build/$APP_DISPLAY_NAME.app"

cd "$ROOT_DIR"
swift build \
  -c "$CONFIGURATION" \
  --product "$APP_NAME" \
  -Xcc "-fmodules-cache-path=.build/clang-module-cache" \
  -Xswiftc "-module-cache-path" \
  -Xswiftc ".build/swift-module-cache"

BINARY_PATH="$ROOT_DIR/.build/$(uname -m)-apple-macosx/$CONFIGURATION/$APP_NAME"
if [[ ! -x "$BINARY_PATH" ]]; then
  BINARY_PATH="$ROOT_DIR/.build/$CONFIGURATION/$APP_NAME"
fi

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BINARY_PATH" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Packaging/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/Sources/StarlinkStatus/Resources/starlink-dish-icon.png" "$APP_DIR/Contents/Resources/starlink-dish-icon.png"
cp "$ROOT_DIR/Sources/StarlinkStatus/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$APP_DIR/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP_DIR/Contents/Info.plist"

codesign --force --deep --sign "$CODE_SIGN_IDENTITY" "$APP_DIR"

echo "$APP_DIR"
