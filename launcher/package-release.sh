#!/bin/bash
set -euo pipefail

[[ $# = 2 && $1 =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    printf 'Usage: %s vMAJOR.MINOR.PATCH output-directory\n' "$0" >&2
    exit 1
}
release_tag=$1
/bin/mkdir -p "$2"
destination=$(cd "$2" && pwd -P)
source_dir=$(cd "$(dirname "$0")" && pwd -P)
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$source_dir/Info.plist")
build_number=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$source_dir/Info.plist")
if [[ $release_tag != "v$version" ]]; then
    printf 'Release tag %s must match the launcher version v%s in Info.plist.\n' "$release_tag" "$version" >&2
    exit 1
fi
stage=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/windows-steam-release.XXXXXXXX")
trap '/bin/rm -rf "$stage"' EXIT
payload_dir="$stage/payload"
/bin/mkdir "$payload_dir"
sign_identity=${WINDOWS_STEAM_SIGN_IDENTITY:-}
notary_profile=${WINDOWS_STEAM_NOTARY_PROFILE:-}
if [[ -n $sign_identity && -z $notary_profile || -z $sign_identity && -n $notary_profile ]]; then
    printf 'Set both WINDOWS_STEAM_SIGN_IDENTITY and WINDOWS_STEAM_NOTARY_PROFILE for a notarized release.\n' >&2
    exit 1
fi

notarize_app() {
    local app=$1 archive="$stage/notarization.zip" result="$stage/notarization.json"
    /usr/bin/ditto -c -k --keepParent "$app" "$archive"
    /usr/bin/xcrun notarytool submit "$archive" --keychain-profile "$notary_profile" --wait --output-format json > "$result"
    if [[ $(/usr/bin/plutil -extract status raw -o - "$result") != Accepted ]]; then
        /bin/cat "$result" >&2
        return 1
    fi
    /usr/bin/xcrun stapler staple "$app"
    /usr/sbin/spctl --assess --type execute "$app"
    /bin/rm "$archive"
}

"$source_dir/build.sh" "$stage/build"
launcher_app="$stage/build/Windows Steam.app"
/usr/bin/codesign --verify --strict "$launcher_app"
if [[ -n $notary_profile ]]; then
    notarize_app "$launcher_app"
fi
/usr/bin/ditto "$launcher_app" "$payload_dir/Windows Steam.app"
/bin/cp "$source_dir/install-main.sh" "$source_dir/install-runtime.sh" "$source_dir/install-apps.sh" "$payload_dir/"
/usr/bin/ditto -c -k --keepParent "$payload_dir" "$stage/Windows-Steam-Mac.zip"
payload_sha=$(/usr/bin/shasum -a 256 "$stage/Windows-Steam-Mac.zip" | /usr/bin/cut -d ' ' -f 1)
/usr/bin/sed -e "s/@RELEASE_TAG@/$release_tag/g" -e "s/@PAYLOAD_SHA256@/$payload_sha/g" \
    "$source_dir/install-bootstrap.sh" > "$stage/install.sh"
/bin/bash -n "$stage/install.sh"

installer="$stage/Windows Steam Installer.app"
/bin/mkdir -p "$installer/Contents/MacOS" "$installer/Contents/Resources"
/bin/cp "$source_dir/installer-Info.plist" "$installer/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleShortVersionString string $version" -c "Add :CFBundleVersion string $build_number" "$installer/Contents/Info.plist"
/bin/cp "$stage/Windows-Steam-Mac.zip" "$stage/install.sh" "$installer/Contents/Resources/"
# An Intel setup app lets macOS handle first-time Rosetta setup and consent natively.
/usr/bin/xcrun swiftc -O -target x86_64-apple-macos15.0 -module-cache-path "$stage/swift-modules" "$source_dir/installer.swift" \
    -o "$installer/Contents/MacOS/Windows Steam Installer"
if [[ -n $notary_profile ]]; then
    /usr/bin/codesign --force --options runtime --timestamp --sign "$sign_identity" "$installer"
    notarize_app "$installer"
else
    /usr/bin/codesign --force --sign - "$installer"
fi
/usr/bin/codesign --verify --deep --strict "$installer"
/usr/bin/ditto -c -k --keepParent "$installer" "$stage/Windows-Steam-Installer.zip"
/bin/mv "$stage/Windows-Steam-Installer.zip" "$stage/Windows-Steam-Mac.zip" "$stage/install.sh" "$destination/"
printf 'Release assets written to %s\n' "$destination"
