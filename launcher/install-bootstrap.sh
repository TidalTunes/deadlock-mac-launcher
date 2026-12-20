#!/bin/bash
set -euo pipefail
umask 077

release_tag='@RELEASE_TAG@'
payload_sha='@PAYLOAD_SHA256@'
archive=

say() { printf '%s\n' "$*"; }
fail() { printf 'Windows Steam setup: %s\n' "$*" >&2; exit 1; }

say 'Windows Steam setup'
case $# in
    0) ;;
    2) [ "$1" = --archive ] && [ -f "$2" ] || fail 'The installer archive is missing.'
       archive=$2 ;;
    *) fail 'The installer was started with unsupported options.' ;;
esac
[ "$(/usr/bin/id -u)" != 0 ] || fail 'Run the installer from your regular macOS account.'
/usr/bin/arch -arm64 /usr/bin/true >/dev/null 2>&1 || fail 'This launcher requires a Mac with Apple silicon.'
macos=$(/usr/bin/sw_vers -productVersion)
[ "${macos%%.*}" -ge 15 ] || fail 'This launcher requires macOS 15 or later.'
[[ $release_tag == v* && $payload_sha =~ ^[0-9a-f]{64}$ ]] || fail 'Use the installer linked in the README.'

if ! /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
    [ -z "$archive" ] || fail 'Rosetta is required. Reopen the installer and follow the macOS prompt.'
    say 'Installing Rosetta. Follow the Apple prompts to continue.'
    /usr/sbin/softwareupdate --install-rosetta || fail 'Rosetta is required. Paste the install command again when Rosetta is available.'
    /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1 || fail 'Rosetta did not finish installing. Paste the install command again to retry.'
fi

stage=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/windows-steam-setup.XXXXXXXX")
trap '/bin/rm -rf "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
asset="$stage/Windows-Steam-Mac.zip"
release_url="https://github.com/TidalTunes/windows-steam-for-mac/releases/download/$release_tag"

if [ -n "$archive" ]; then
    say 'Opening the Windows Steam installer package…'
    /bin/cp "$archive" "$asset" || fail 'Could not read the installer package. Download a fresh copy from GitHub.'
else
    say 'Downloading Windows Steam launcher…'
    /usr/bin/curl -q --fail --location --proto '=https' --tlsv1.2 --retry 2 --connect-timeout 20 --max-time 120 --speed-time 30 --speed-limit 1024 \
        --progress-bar --output "$asset" "$release_url/Windows-Steam-Mac.zip" || fail 'Could not download the launcher. Check your connection and run the installer again.'
fi
printf '%s  %s\n' "$payload_sha" "$asset" | /usr/bin/shasum -a 256 -c --status || fail 'The installer package did not match this release. Download a fresh copy from GitHub.'
/usr/bin/ditto -x -k "$asset" "$stage" || fail 'Could not open the downloaded launcher archive.'
payload_dir="$stage/payload"

runtime="$HOME/Library/Application Support/Deadlock Launcher"
applications="$HOME/Applications"
[ ! -L "$runtime" ] && { [ ! -e "$runtime" ] || [ -d "$runtime" ]; } || fail 'The launcher’s Application Support folder is redirected or is not a folder. Restore it and run setup again.'
/bin/mkdir -p "$runtime"
launch_lock="$runtime/steam-launch.lock"
[ ! -L "$launch_lock" ] && { [ ! -e "$launch_lock" ] || [ -f "$launch_lock" ]; } || fail 'The launcher’s session lock could not be used safely.'

result=0
/usr/bin/lockf -s -k -t 8 "$launch_lock" /bin/bash "$payload_dir/install-main.sh" \
    "$runtime" "$applications" "$stage" "$payload_dir" || result=$?
case $result in
    0) ;;
    75) fail 'Windows Steam is still starting or stopping. Wait a moment, then try again.' ;;
    *) exit "$result" ;;
esac

if [ -n "$archive" ]; then
    say 'Setup complete.'
else
    say 'Setup complete. Opening Windows Steam…'
    /usr/bin/open "$applications/Windows Steam.app" || say 'Open Windows Steam from your Applications folder.'
fi
