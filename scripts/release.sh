#!/bin/bash
# Builds a Release copy of the app, signed ad hoc with the hardened runtime,
# and packages it into dist/ as a zip and as a disk image (drag the app onto
# the Applications link to install). The app is not notarized: if macOS blocks
# the first launch, open System Settings → Privacy & Security → Open Anyway.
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

DMG="dist/Notepad-for-macOS-$VERSION.dmg"
STAGING=$(mktemp -d)
trap 'rm -rf "$STAGING"' EXIT
ditto "$APP" "$STAGING/Notepad.app"
ln -s /Applications "$STAGING/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "Notepad for macOS $VERSION" -srcfolder "$STAGING" \
    -fs HFS+ -format UDZO -imagekey zlib-level=9 -ov "$DMG"
hdiutil verify -quiet "$DMG"

shasum -a 256 "$ZIP" "$DMG"
echo "Wrote $ZIP and $DMG"
