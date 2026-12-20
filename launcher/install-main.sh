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
    /usr/bin/curl -q --fail --location --proto '=https' --tlsv1.2 --retry 2 --connect-timeout 20 --max-time 900 --speed-time 30 --speed-limit 1024 \
        --progress-bar --output "$2" "$1" || fail "Could not download ${2##*/}. Check your connection and try again."
}

verify_sha() {
    printf '%s  %s\n' "$2" "$1" | /usr/bin/shasum -a 256 -c --status || \
        fail "${3:-${1##*/} did not match its expected checksum. Try downloading the installer again.}"
}

runtime_processes_idle() {
    [ "$#" -gt 0 ] || return 0
    local diagnostics result
    if diagnostics=$(/usr/sbin/lsof -w -t -a -d txt -- "$@" 2>&1); then
        return 1
    else
        result=$?
    fi
    [ "$result" -eq 1 ] && [ -z "$diagnostics" ] ||
        fail "Couldn’t tell whether Windows Steam is running. Close it and try again. $diagnostics"
}

guard_idle_runtime() {
    local component
    local components=()
    for component in "$runtime/engine-10/wswine.bundle/bin/wineserver" \
        "$runtime/prefix/drive_c/Program Files (x86)/Steam/steam.exe" \
        "$runtime/prefix/drive_c/Program Files (x86)/Steam/Steam.exe" \
        "$runtime/prefix/drive_c/Program Files/Steam/steam.exe" \
        "$runtime/prefix/drive_c/Program Files/Steam/Steam.exe"; do
        [ ! -f "$component" ] || components+=("$component")
    done
    if [ "${#components[@]}" -gt 0 ]; then
        runtime_processes_idle "${components[@]}" || fail 'Close your game and choose Steam → Exit in Windows Steam. Then try again.'
    fi
}

[ ! -L "$install_log" ] && { [ ! -e "$install_log" ] || [ -f "$install_log" ]; } || {
    printf 'Windows Steam setup: the installer log is not a regular file.\n' >&2
    exit 1
}
[ -x "$runner" ] || fail 'The launcher archive is incomplete.'
export WINDOWS_STEAM_RUNTIME="$runtime"

. "$payload_dir/install-runtime.sh"
. "$payload_dir/install-apps.sh"

guard_steam_app_installable
guard_idle_runtime
install_runtime
install_steam_app
