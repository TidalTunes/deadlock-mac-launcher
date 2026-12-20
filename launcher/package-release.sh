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
stage=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/windows-steam-release.XXXXXXXX")
trap '/bin/rm -rf "$stage"' EXIT
payload_dir="$stage/payload"
/bin/mkdir "$payload_dir"

"$source_dir/build.sh" "$stage/build"
for app in 'Windows Steam.app' 'Deadlock.app'; do
    /usr/bin/codesign --verify --strict "$stage/build/$app"
    /usr/bin/ditto "$stage/build/$app" "$payload_dir/$app"
done
/bin/cp "$source_dir/install-main.sh" "$source_dir/install-runtime.sh" "$source_dir/install-apps.sh" "$payload_dir/"
/usr/bin/ditto -c -k --norsrc --keepParent "$payload_dir" "$stage/Windows-Steam-Mac.zip"
payload_sha=$(/usr/bin/shasum -a 256 "$stage/Windows-Steam-Mac.zip" | /usr/bin/cut -d ' ' -f 1)
/usr/bin/sed -e "s/@RELEASE_TAG@/$release_tag/g" -e "s/@PAYLOAD_SHA256@/$payload_sha/g" \
    "$source_dir/install-bootstrap.sh" > "$stage/install.sh"
/bin/bash -n "$stage/install.sh"
/bin/mv "$stage/Windows-Steam-Mac.zip" "$stage/install.sh" "$destination/"
printf 'Release assets written to %s\n' "$destination"
