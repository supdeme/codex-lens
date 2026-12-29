#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
VERSION="0.7.0"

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

ARCHIVE="$ROOT/dist/Codex-Lens-${VERSION}-macOS-universal.zip"
mkdir -p "$ROOT/dist"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ARCHIVE"
(cd "$ROOT/dist" && shasum -a 256 "Codex-Lens-${VERSION}-macOS-universal.zip" > "Codex-Lens-${VERSION}-SHA256.txt")

echo "App:   $APP"
echo "Zip:   $ARCHIVE"
echo "SHA:   $(cat "$ROOT/dist/Codex-Lens-${VERSION}-SHA256.txt")"
file "$APP/Contents/MacOS/CodexLens"
codesign --verify --deep --strict "$APP" && echo "Signature: ad-hoc, verified"
