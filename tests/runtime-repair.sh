#!/bin/bash
set -euo pipefail

root=$(cd "$(/usr/bin/dirname "$0")/.." && pwd -P)
work=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/windows-steam-tests.XXXXXXXX")
trap '/bin/rm -rf "$work"' EXIT

say() { printf '%s\n' "$*"; }
fail() { printf '%s\n' "$*" >&2; exit 1; }

. "$root/launcher/install-runtime.sh"

prefix="$work/prefix"
/bin/mkdir -p "$prefix/drive_c" "$prefix/dosdevices" "$work/other-drive"
/bin/ln -s ../drive_c "$prefix/dosdevices/c:"
runtime_c_drive_ready "$prefix" || fail 'Rejected a normal C: mapping.'
runtime_prefix_can_write "$prefix" || fail 'Rejected a normal prefix before setup.'
/bin/rmdir "$prefix/drive_c"
/bin/ln -s "$work/other-drive" "$prefix/drive_c"
if runtime_c_drive_ready "$prefix" || runtime_prefix_can_write "$prefix"; then
    fail 'Allowed a C: drive that redirects outside the prefix.'
fi

runtime="$work/ambiguous"
for folder in 'Program Files' 'Program Files (x86)'; do
    /bin/mkdir -p "$runtime/prefix/drive_c/$folder/Steam/steamapps"
done
download() { fail 'Started a download with two ambiguous Steam folders.'; }
if diagnosis=$(install_windows_steam 2>&1); then
    fail 'Chose between two incomplete Steam installations.'
fi
[[ $diagnosis == 'Two incomplete Steam installs contain files.'* ]] || fail "$diagnosis"

runtime="$work/runtime"
unpack="$work/stage"
previous="$runtime/support"
/bin/mkdir -p "$unpack" "$previous/dxmt" "$previous/GStreamer.framework" "$previous/wine-libs"
printf 'existing graphics\n' > "$previous/dxmt/ready"
printf 'existing media\n' > "$previous/GStreamer.framework/ready"

# Simulate component verification and downloads without touching Steam or the network.
runtime_graphics_ready() { [ -s "$1/ready" ]; }
runtime_media_ready() { [ -s "$1/ready" ]; }
runtime_wine_libraries_ready() { [ -s "$1/ready" ]; }
install_graphics_libraries() { fail 'Redownloaded healthy graphics files.'; }
install_media_libraries() { fail 'Redownloaded healthy media files.'; }
install_wine_support_libraries() {
    /bin/mkdir "$2"
    printf 'repaired Wine libraries\n' > "$2/ready"
}

install_runtime_support "$unpack"
/usr/bin/grep -qx 'existing graphics' "$previous/dxmt/ready"
/usr/bin/grep -qx 'existing media' "$previous/GStreamer.framework/ready"
/usr/bin/grep -qx 'repaired Wine libraries' "$previous/wine-libs/ready"
backups=("$runtime"/.replaced-runtime.*/support)
[ "${#backups[@]}" -eq 1 ] && [ -d "${backups[0]}" ] || fail 'Missing runtime backup.'
[ ! -e "${backups[0]}/wine-libs/ready" ] || fail 'Changed the previous runtime during repair.'

say 'Runtime repair regression checks passed.'
