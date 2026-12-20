#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "${SKIP_BUILD:-0}" != "1" ]]; then
    ./scripts/build-app.sh
fi

APP="$ROOT/dist/MacCleaner.app"
if [[ ! -d "$APP" ]]; then
    echo "Missing $APP. Run ./scripts/build-app.sh first." >&2
    exit 1
fi

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
DMG="$ROOT/dist/MacCleaner-${VERSION}.dmg"

STAGE="$(mktemp -d "${TMPDIR:-/tmp}/maccleaner-dmg.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT

ditto "$APP" "$STAGE/MacCleaner.app"
ln -s /Applications "$STAGE/Applications"

rm -f "$DMG"
hdiutil create \
    -volname "MacCleaner" \
    -srcfolder "$STAGE" \
    -fs HFS+ \
    -format UDZO \
    -ov \
    "$DMG" >/dev/null

hdiutil verify "$DMG" >/dev/null

echo "Created $DMG"
ls -lh "$DMG"
