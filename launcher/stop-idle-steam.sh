#!/bin/sh
set -eu

mode=$1
runner=$2
windows_steam=$3
steam_executable=$4
game_executable=$5
server_executable=$6
launch_lock=$7
keep_open=$8

is_running() {
    /usr/sbin/lsof -w -t -a -d txt -- "$1" >/dev/null 2>&1
}

mapped_pids() {
    /usr/sbin/lsof -w -t -a -d txt -- "$1" 2>/dev/null || true
}

library_is_idle() {
    steam_dir=${steam_executable%/*}
    steamapps=$steam_dir/steamapps
    [ -f "$steamapps/appmanifest_1422450.acf" ] || return 1

    # The default library has an activity manifest for each installed game.
    library_count=$(/usr/bin/awk -F '"' '$2 == "path" { count++ } END { print count + 0 }' \
        "$steamapps/libraryfolders.vdf") || return 1
    [ "$library_count" = 1 ] || return 1
    for manifest in "$steamapps"/appmanifest_*.acf; do
        state=$(/usr/bin/awk -F '"' '$2 == "StateFlags" { print $4 }' "$manifest") || return 1
        case ${manifest##*/}:$state in
            *:4|appmanifest_1422450.acf:68) ;;
            *) return 1 ;;
        esac
    done
    for download in "$steamapps"/downloading/* "$steamapps"/workshop/downloads/* \
        "$steamapps"/workshop/temp/*; do
        [ ! -e "$download" ] || return 1
    done
    /usr/bin/awk '
        $3 == "AppID" && $5 == "adding" && $6 == "PID" { active[$7] = $4 }
        $3 == "AppID" && $5 == "no" && $7 == "tracking" && $8 == "PID" { delete active[$9] }
        $3 == "Remove" && $5 == "from" && $6 == "running" {
            for (pid in active) if (active[pid] == $4) delete active[pid]
        }
        END { for (pid in active) if (active[pid] != "1422450") exit 1 }
    ' "$steam_dir/logs/gameprocess_log.txt"
}

if [ "$mode" != watch ]; then
    # Both shutdown stages run under the lock the Library launcher uses to claim the session.
    [ ! -e "$keep_open" ] && [ "$(mapped_pids "$server_executable")" = "${10}" ] || exit 0
    current_steam=$(mapped_pids "$steam_executable")
    if [ "$current_steam" != "$9" ]; then
        [ -z "$current_steam" ] && ! kill -0 "$9" 2>/dev/null || exit 0
    fi
    last_launch=$(/usr/bin/stat -f '%m' "$launch_lock")
    now=$(/bin/date +%s)
    if [ "$((now - last_launch))" -lt 21 ] || is_running "$game_executable"; then
        exit 10
    fi
    library_is_idle || exit 10
    case $mode in
        quit)
            if [ -n "$current_steam" ] && kill -0 "$9" 2>/dev/null; then
                printf 'Deadlock exited. Asking its Windows Steam session to quit.\n'
                "$runner" "$windows_steam" -shutdown &
            fi
            exit 11
            ;;
        drain)
            printf 'Stopping Wine in the dedicated Deadlock session.\n'
            "$runner" --stop-wineserver || true
            exit 12
            ;;
        force-drain)
            printf 'Force-stopping an unresponsive Wine server in the dedicated Deadlock session.\n'
            exec "$runner" --force-stop-wineserver
            ;;
    esac
    exit 1
fi

# Allow Steam to start, including its client updater, before watching it for exit.
attempts=0
observed_steam_pid=$(mapped_pids "$steam_executable")
while [ -z "$observed_steam_pid" ]; do
    [ ! -e "$keep_open" ] || exit 0
    [ "$attempts" -lt 20 ] || exit 0
    attempts=$((attempts + 1))
    /bin/sleep 3
    observed_steam_pid=$(mapped_pids "$steam_executable")
done
case $observed_steam_pid in *[!0-9]*) exit 0 ;; esac
observed_server_pid=$(mapped_pids "$server_executable")
case $observed_server_pid in ''|*[!0-9]*) exit 0 ;; esac

run_shutdown_stage() {
    /usr/bin/lockf -s -k -t 10 "$launch_lock" /bin/sh "$0" "$1" "$runner" "$windows_steam" \
        "$steam_executable" "$game_executable" "$server_executable" "$launch_lock" "$keep_open" \
        "$observed_steam_pid" "$observed_server_pid"
}

game_seen=false
idle_checks=0
while [ ! -e "$keep_open" ] && kill -0 "$observed_server_pid" 2>/dev/null; do
    if is_running "$game_executable"; then
        game_seen=true
        idle_checks=0
    elif [ "$game_seen" = true ] || ! kill -0 "$observed_steam_pid" 2>/dev/null; then
        # Leave time for Steam Cloud, including when Steam has been closed by the user.
        if [ "$idle_checks" -ge 7 ]; then
            status=0
            run_shutdown_stage quit || status=$?
            if [ "$status" = 11 ]; then
                for check in 1 2 3 4 5 6 7 8; do
                    [ ! -e "$keep_open" ] && kill -0 "$observed_server_pid" 2>/dev/null || exit 0
                    /bin/sleep 3
                done
                status=0
                run_shutdown_stage drain || status=$?
            fi
            if [ "$status" = 12 ]; then
                /bin/sleep 6
                status=0
                run_shutdown_stage force-drain || status=$?
            fi
            case $status in
                10|75) idle_checks=0 ;;
                *) exit "$status" ;;
            esac
        fi
        idle_checks=$((idle_checks + 1))
    fi
    /bin/sleep 3
done
