#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "Building DynamicNotch (release)..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/DynamicNotch"
APP_DIR="$ROOT_DIR/build/DynamicNotch.app"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/DynamicNotch"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"

if [ -d "$ROOT_DIR/agy-plugin" ]; then
    cp -R "$ROOT_DIR/agy-plugin" "$APP_DIR/Contents/Resources/agy-plugin"
fi

echo "Ad-hoc signing DynamicNotch.app..."
codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"

echo "Successfully built and signed: $APP_DIR"
