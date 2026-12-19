#!/bin/bash
# Regenerates the AppIcon PNGs from scripts/make-icon.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
SET=Notepad/Resources/Assets.xcassets/AppIcon.appiconset
TMP=$(mktemp -d)
swift scripts/make-icon.swift "$TMP/icon_1024.png" >/dev/null
for size in 16 32 128 256 512; do
    sips -z $size $size "$TMP/icon_1024.png" --out "$SET/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) "$TMP/icon_1024.png" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null
done
rm -rf "$TMP"
echo "Wrote $SET"
