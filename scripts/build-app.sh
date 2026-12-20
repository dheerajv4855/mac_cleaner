#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${CONFIG:-release}"
UNIVERSAL="${UNIVERSAL:-1}"

if [[ ! -f Resources/AppIcon.icns ]]; then
    ./scripts/make-icns.sh
fi

BUNDLE_BIN_DIR="$ROOT/.build/app-bundle"
mkdir -p "$BUNDLE_BIN_DIR"

if [[ "$UNIVERSAL" == "1" ]]; then
    echo "Building universal release (arm64 + x86_64)…"
    if swift build -c "$CONFIG" --arch arm64 --arch x86_64 >/dev/null 2>&1; then
        BIN="$(swift build -c "$CONFIG" --arch arm64 --arch x86_64 --show-bin-path)/MacCleaner"
    else
        echo "Combined universal build is unavailable with this toolchain; building each architecture separately…"
        swift build -c "$CONFIG" --arch arm64
        swift build -c "$CONFIG" --arch x86_64
        ARM_BIN="$(swift build -c "$CONFIG" --arch arm64 --show-bin-path)/MacCleaner"
        X86_BIN="$(swift build -c "$CONFIG" --arch x86_64 --show-bin-path)/MacCleaner"
        BIN="$BUNDLE_BIN_DIR/MacCleaner"
        lipo -create "$ARM_BIN" "$X86_BIN" -output "$BIN"
    fi
else
    echo "Building $CONFIG for the current architecture…"
    swift build -c "$CONFIG"
    BIN="$(swift build -c "$CONFIG" --show-bin-path)/MacCleaner"
fi

APP="$ROOT/dist/MacCleaner.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN" "$APP/Contents/MacOS/MacCleaner"
chmod +x "$APP/Contents/MacOS/MacCleaner"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"

codesign --force --deep --sign - "$APP" >/dev/null
codesign --verify --deep --strict "$APP"

rm -f "$ROOT/dist/MacCleaner.zip"
ditto -c -k --keepParent "$APP" "$ROOT/dist/MacCleaner.zip"

echo "Built $APP"
echo "Created $ROOT/dist/MacCleaner.zip"
echo "Architectures: $(lipo -archs "$APP/Contents/MacOS/MacCleaner")"
