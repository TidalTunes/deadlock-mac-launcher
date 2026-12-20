#!/bin/sh
set -eu

source_dir=$(cd "$(dirname "$0")" && pwd)
workspace=$(dirname "$source_dir")
output=${1:-"$workspace"}
mkdir -p "$output"
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/deadlock-launcher.XXXXXXXX")
trap 'rm -rf "$build_dir"' EXIT
sign_identity=${WINDOWS_STEAM_SIGN_IDENTITY:-}

/usr/bin/swiftc -O -target arm64-apple-macos15.0 -module-cache-path "$build_dir/module-cache" \
    "$source_dir/main.swift" -o "$build_dir/launcher"

build_app() {
    app_name=$1
    bundle_identifier=$2
    staged_app="$build_dir/$app_name.app"
    plist="$staged_app/Contents/Info.plist"

    mkdir -p "$staged_app/Contents/MacOS" "$staged_app/Contents/Resources"
    cp "$build_dir/launcher" "$staged_app/Contents/MacOS/$app_name"
    cp "$source_dir/Info.plist" "$plist"
    cp "$source_dir/run-wine.sh" "$source_dir/stop-idle-steam.sh" "$staged_app/Contents/Resources/"
    /usr/libexec/PlistBuddy -c "Set :CFBundleName $app_name" \
        -c "Set :CFBundleIdentifier $bundle_identifier" \
        -c "Set :CFBundleExecutable $app_name" "$plist"
    if [ -n "$sign_identity" ]; then
        /usr/bin/codesign --force --options runtime --timestamp --sign "$sign_identity" "$staged_app"
    else
        /usr/bin/codesign --force --sign - "$staged_app"
    fi
    /usr/bin/ditto "$staged_app" "$output/$app_name.app"
}

build_app Deadlock local.deadlock.launcher
build_app 'Windows Steam' local.deadlock.windows-steam
