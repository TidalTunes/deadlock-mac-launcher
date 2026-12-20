#!/bin/bash
set -euo pipefail
umask 077

runtime=$1
applications=$2
stage=$3
payload_dir=$4
runner="$payload_dir/Windows Steam.app/Contents/Resources/run-wine.sh"
install_log="$runtime/install.log"

say() { printf '%s\n' "$*" | /usr/bin/tee -a "$install_log"; }
fail() { say "Windows Steam setup: $*" >&2; exit 1; }

download() {
    /usr/bin/curl --fail --location --proto '=https' --tlsv1.2 --retry 2 --connect-timeout 20 --speed-time 30 --speed-limit 1024 \
        --progress-bar --output "$2" "$1" || fail "Could not download ${2##*/}. Check your connection and paste the install command again."
}

verify_sha() {
    printf '%s  %s\n' "$2" "$1" | /usr/bin/shasum -a 256 -c --status || \
        fail "${1##*/} did not match its expected checksum. The installation can be retried with the same command."
}

guard_idle_runtime() {
    local component
    for component in "$runtime/engine-10/wswine.bundle/bin/wineserver" \
        "$runtime/prefix/drive_c/Program Files (x86)/Steam/steam.exe" \
        "$runtime/prefix/drive_c/Program Files (x86)/Steam/Steam.exe" \
        "$runtime/prefix/drive_c/Program Files/Steam/steam.exe" \
        "$runtime/prefix/drive_c/Program Files/Steam/Steam.exe"; do
        if [ -f "$component" ] && /usr/sbin/lsof -w -t -a -d txt -- "$component" >/dev/null 2>&1; then
            fail 'Close your game and choose Steam → Exit in Windows Steam. Then paste the same install command again.'
        fi
    done
}

[ ! -L "$install_log" ] && { [ ! -e "$install_log" ] || [ -f "$install_log" ]; } || {
    printf 'Windows Steam setup: the installer log is not a regular file.\n' >&2
    exit 1
}
[ -x "$runner" ] || fail 'The launcher archive is incomplete.'
export WINDOWS_STEAM_RUNTIME="$runtime"

. "$payload_dir/install-runtime.sh"
. "$payload_dir/install-apps.sh"

guard_idle_runtime
install_runtime
install_apps
