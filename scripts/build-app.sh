#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "Building universal macOS binary (arm64 + x86_64)…"
swift build -c release --arch arm64 --arch x86_64 >/dev/null

BIN="$ROOT/.build/out/Products/Release/CodexLens"
APP="$ROOT/dist/Codex Lens.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/CodexLens"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
chmod +x "$APP/Contents/MacOS/CodexLens"

codesign --force --sign - --requirements '=designated => identifier "com.supdeme.codexlens"' "$APP" >/dev/null

ARCHIVE="$ROOT/dist/Codex-Lens-0.1.4-macOS-universal.zip"
mkdir -p "$ROOT/dist"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ARCHIVE"

echo "App:   $APP"
echo "Zip:   $ARCHIVE"
file "$APP/Contents/MacOS/CodexLens"
codesign --verify --deep --strict "$APP" && echo "Signature: ad-hoc, verified"
