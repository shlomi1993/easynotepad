#!/bin/bash
# Captures the README screenshots (light and dark, LTR and RTL) by running the
# screenshot UI test and exporting its attachments into docs/screenshots.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

RESULT=build/screenshots.xcresult
EXPORT=build/screenshots-export
rm -rf "$RESULT" "$EXPORT"
mkdir -p "$EXPORT" docs/screenshots

xcodegen -q
xcodebuild -project Notepad.xcodeproj -scheme Notepad -destination 'platform=macOS' \
    -derivedDataPath build/dd -resultBundlePath "$RESULT" \
    test -only-testing:NotepadUITests/NotepadUITests/testCaptureScreenshots | tail -3

xcrun xcresulttool export attachments --path "$RESULT" --output-path "$EXPORT" >/dev/null
/usr/bin/python3 - "$EXPORT" <<'PY'
import json, shutil, sys, os
export = sys.argv[1]
for test in json.load(open(os.path.join(export, "manifest.json"))):
    for a in test["attachments"]:
        name = a["suggestedHumanReadableName"].split("_")[0] + ".png"
        shutil.copy(os.path.join(export, a["exportedFileName"]), os.path.join("docs/screenshots", name))
        print("docs/screenshots/" + name)
PY
