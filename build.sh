#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP=build/SelectCopy.app
SIGN_ID="${SIGN_ID:-Apple Development}"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
swiftc -O -o "$APP/Contents/MacOS/SelectCopy" Sources/*.swift
cp Resources/Info.plist "$APP/Contents/Info.plist"

if ! codesign --force --sign "$SIGN_ID" "$APP"; then
    echo "warning: signing with '$SIGN_ID' failed, using ad-hoc. The accessibility permission will not survive rebuilds." >&2
    codesign --force --sign - "$APP"
fi

if [ "${1:-}" = "install" ]; then
    osascript -e 'quit app id "com.watahiki.selectcopy"' 2>/dev/null || true
    sleep 1
    mkdir -p ~/Applications
    rm -rf ~/Applications/SelectCopy.app
    ditto "$APP" ~/Applications/SelectCopy.app
fi
