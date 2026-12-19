#!/bin/bash
# Builds a Release copy of the app, signed ad hoc with the hardened runtime,
# and zips it into dist/. The app is not notarized: on first launch, use
# Control-click → Open (or System Settings → Privacy & Security → Open Anyway).
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

DERIVED=build/release
xcodegen -q
xcodebuild -project Notepad.xcodeproj -scheme Notepad -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$DERIVED" \
    ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build | tail -1

APP="$DERIVED/Build/Products/Release/Notepad.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")

codesign --verify --deep --strict "$APP"
codesign -d --entitlements - "$APP" 2>/dev/null | grep -q "com.apple.security.app-sandbox" || { echo "app is not sandboxed" >&2; exit 1; }

mkdir -p dist
ZIP="dist/Notepad-for-macOS-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
shasum -a 256 "$ZIP"
echo "Wrote $ZIP"
