#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

FRAMEWORKS="$(xcode-select -p)/Library/Developer/Frameworks"
INTEROP="$(xcode-select -p)/Library/Developer/usr/lib"

if [[ -d "$FRAMEWORKS/Testing.framework" ]]; then
    swift test --enable-swift-testing \
        -Xswiftc -F -Xswiftc "$FRAMEWORKS" \
        -Xlinker -F -Xlinker "$FRAMEWORKS" \
        -Xlinker -rpath -Xlinker "$FRAMEWORKS" \
        -Xlinker -rpath -Xlinker "$INTEROP" \
        -Xlinker -L -Xlinker "$INTEROP" \
        "$@"
else
    swift test "$@"
fi
