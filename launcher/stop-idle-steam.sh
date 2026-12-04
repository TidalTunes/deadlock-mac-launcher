#!/bin/sh
set -eu

runner=$1
windows_steam=$2
steam_executable=$3
game_executable=$4

is_running() {
    /usr/sbin/lsof -t -a -d txt -- "$1" >/dev/null 2>&1
}

# Allow Steam to start, including its client updater, before watching it for exit.
attempts=0
until is_running "$steam_executable"; do
    [ "$attempts" -lt 20 ] || exit 0
    attempts=$((attempts + 1))
    /bin/sleep 3
done

game_seen=false
idle_checks=0
while is_running "$steam_executable"; do
    if is_running "$game_executable"; then
        game_seen=true
        idle_checks=0
    elif [ "$game_seen" = true ]; then
        # Leave time for Steam Cloud and a quick relaunch. Steam handles the quit.
        if [ "$idle_checks" -ge 7 ]; then
            printf 'Deadlock exited. Asking its Windows Steam session to quit.\n'
            exec "$runner" "$windows_steam" -shutdown
        fi
        idle_checks=$((idle_checks + 1))
    fi
    /bin/sleep 3
done
