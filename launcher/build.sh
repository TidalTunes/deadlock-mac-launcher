#!/bin/sh
set -eu

source_dir=$(cd "$(dirname "$0")" && pwd)
workspace=$(dirname "$source_dir")
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/deadlock-launcher.XXXXXXXX")
trap 'rm -rf "$build_dir"' EXIT

staged_app="$build_dir/Deadlock.app"
mkdir -p "$staged_app/Contents/MacOS"
mkdir -p "$staged_app/Contents/Resources"
cp "$source_dir/Info.plist" "$staged_app/Contents/Info.plist"
cp "$source_dir/run-wine.sh" "$source_dir/stop-idle-steam.sh" "$staged_app/Contents/Resources/"
/usr/bin/swiftc -O -target arm64-apple-macos15.0 -module-cache-path "$build_dir/module-cache" \
    "$source_dir/main.swift" -o "$staged_app/Contents/MacOS/Deadlock"
/usr/bin/codesign --force --sign - "$staged_app"
/usr/bin/ditto "$staged_app" "$workspace/Deadlock.app"
