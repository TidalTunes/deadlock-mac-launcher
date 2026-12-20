#!/bin/sh
set -eu

source_dir=$(cd "$(dirname "$0")" && pwd)
workspace=$(dirname "$source_dir")
output=${1:-"$workspace"}
mkdir -p "$output"
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/windows-steam-launcher.XXXXXXXX")
trap 'rm -rf "$build_dir"' EXIT
sign_identity=${WINDOWS_STEAM_SIGN_IDENTITY:-}

staged_app="$build_dir/Windows Steam.app"
mkdir -p "$staged_app/Contents/MacOS" "$staged_app/Contents/Resources"
/usr/bin/swiftc -O -target arm64-apple-macos15.0 -module-cache-path "$build_dir/module-cache" \
    "$source_dir/main.swift" -o "$staged_app/Contents/MacOS/Windows Steam"
cp "$source_dir/Info.plist" "$staged_app/Contents/Info.plist"
cp "$source_dir/run-wine.sh" "$source_dir/stop-idle-steam.sh" "$staged_app/Contents/Resources/"
if [ -n "$sign_identity" ]; then
    /usr/bin/codesign --force --options runtime --timestamp --sign "$sign_identity" "$staged_app"
else
    /usr/bin/codesign --force --sign - "$staged_app"
fi
/usr/bin/ditto "$staged_app" "$output/Windows Steam.app"
