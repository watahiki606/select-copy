#!/bin/bash
# usage:
#   ./build.sh           build/SelectCopy.app を作る
#   ./build.sh install   作ったうえで ~/Applications に入れる
#   ./build.sh release   Developer ID で署名し、公証を通した配布用 zip を作る
#                        NOTARY_PROFILE に notarytool のキーチェーンプロファイル名を渡す
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:-build}"
APP=build/SelectCopy.app

if [ "$MODE" = "release" ]; then
    : "${NOTARY_PROFILE:?NOTARY_PROFILE に notarytool のプロファイル名を指定してください}"
    SIGN_ID="${SIGN_ID:-Developer ID Application}"
else
    SIGN_ID="${SIGN_ID:-Apple Development}"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
swiftc -O -o "$APP/Contents/MacOS/SelectCopy" Sources/*.swift
cp Resources/Info.plist "$APP/Contents/Info.plist"

if [ "$MODE" = "release" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$APP"
elif ! codesign --force --options runtime --sign "$SIGN_ID" "$APP"; then
    echo "warning: signing with '$SIGN_ID' failed, using ad-hoc. The accessibility permission will not survive rebuilds." >&2
    codesign --force --sign - "$APP"
fi

case "$MODE" in
install)
    osascript -e 'quit app id "com.watahiki.selectcopy"' 2>/dev/null || true
    sleep 1
    mkdir -p ~/Applications
    rm -rf ~/Applications/SelectCopy.app
    ditto "$APP" ~/Applications/SelectCopy.app
    ;;
release)
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
    ZIP="build/SelectCopy-$VERSION.zip"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$APP"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
    spctl --assess --type execute -v "$APP"
    shasum -a 256 "$ZIP"
    ;;
esac
