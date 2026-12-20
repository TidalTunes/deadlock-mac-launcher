#!/bin/sh
set -eu

session=$1
shift
mode=$1
runner=$2
windows_steam=$3
steam_executable=$4
game_executable=$5
server_executable=$6
launch_lock=$7
keep_open=$8
steam_dir=${steam_executable%/*}
steamapps=$steam_dir/steamapps

owns_session() {
    if [ "$session" = library ]; then
        [ -e "$keep_open" ]
    else
        [ ! -e "$keep_open" ]
    fi
}

is_running() {
    /usr/sbin/lsof -w -t -a -d txt -- "$1" >/dev/null 2>&1
}

mapped_pids() {
    /usr/sbin/lsof -w -t -a -d txt -- "$1" 2>/dev/null || true
}

steam_window_state() {
    # Wine lists window styles without attaching to Steam. WS_MINIMIZE and
    # WS_VISIBLE distinguish the two actions that Steam logs as hidden.
    windows=$(cd "$steam_dir" && "$runner" winedbg.exe --command 'info wnd' 2>/dev/null) || return 1
    printf '%s\n' "$windows" | /usr/bin/awk '
        $1 == "Window" && $2 == "handle" { table = 1 }
        $2 == "SDL_app" && $6 == "Steam" && NF == 6 && length($3) == 8 {
            found = 1
            high = tolower(substr($3, 1, 1))
            if (high ~ /[2367abef]/) minimized = 1
            else if (high ~ /[13579bdf]/) visible = 1
        }
        END {
            if (!table || !found) exit 1
            if (visible) print "visible"
            else if (minimized) print "minimized"
            else print "hidden"
        }
    '
}

library_has_no_games() {
    ! is_running "$game_executable" || return 1
    if [ "${1:-running}" = running ]; then
        for manifest in "$steamapps"/appmanifest_*.acf; do
            [ -f "$manifest" ] || continue
            [ "${manifest##*/}" != appmanifest_1422450.acf ] || continue
            /usr/bin/awk -F '"' '$2 == "StateFlags" && int($4 / 64) % 2 { exit 1 }' "$manifest" || return 1
        done
    fi
    game_log=$steam_dir/logs/gameprocess_log.txt
    [ -f "$game_log" ] || return 0
    /usr/bin/awk '
        $3 == "AppID" && $5 == "adding" && $6 == "PID" { active[$7] = $4 }
        $3 == "AppID" && $5 == "no" && $7 == "tracking" && $8 == "PID" { delete active[$9] }
        $3 == "Remove" && $5 == "from" && $6 == "running" {
            for (pid in active) if (active[pid] == $4) delete active[pid]
        }
        END { for (pid in active) if (active[pid] != "1422450") exit 1 }
    ' "$game_log"
}

library_has_no_updates() {
    # The default library has an activity manifest for each installed game.
    library_count=$(/usr/bin/awk -F '"' '$2 == "path" { count++ } END { print count + 0 }' \
        "$steamapps/libraryfolders.vdf") || return 1
    [ "$library_count" = 1 ] || return 1
    for manifest in "$steamapps"/appmanifest_*.acf; do
        [ -f "$manifest" ] || continue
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
}

if [ "$mode" != watch ]; then
    # Recheck ownership and requests that arrived during the shutdown grace period.
    owns_session && [ "$(mapped_pids "$server_executable")" = "${10}" ] || exit 0
    [ "$(/usr/bin/stat -f '%Fm' "$launch_lock")" = "${11}" ] || exit 10
    current_steam=$(mapped_pids "$steam_executable")
    if [ "$current_steam" != "$9" ]; then
        [ -z "$current_steam" ] && ! kill -0 "$9" 2>/dev/null || exit 0
    fi
    if [ -n "$current_steam" ]; then
        library_has_no_games || exit 10
    else
        library_has_no_games stopped || exit 10
    fi
    if [ "$session" = deadlock ]; then
        last_launch=$(/usr/bin/stat -f '%m' "$launch_lock")
        now=$(/bin/date +%s)
        [ "$((now - last_launch))" -ge 21 ] || exit 10
        library_has_no_updates || exit 10
    elif [ -n "$current_steam" ] && [ "$mode" != quit ]; then
        # Steam can pause its own downloads on request. A forced exit must wait.
        library_has_no_updates || exit 10
    fi
    case $mode in
        quit)
            if [ -n "$current_steam" ] && kill -0 "$9" 2>/dev/null; then
                printf 'Asking Windows Steam to quit.\n'
                "$runner" "$windows_steam" -shutdown &
            fi
            exit 11
            ;;
        drain)
            printf 'Stopping Wine in the Windows Steam session.\n'
            "$runner" --stop-wineserver || true
            exit 12
            ;;
        force-drain)
            printf 'Force-stopping the unresponsive Windows Steam Wine server.\n'
            exec "$runner" --force-stop-wineserver
            ;;
    esac
    exit 1
fi

# Allow Steam to start, including its client updater, before watching it for exit.
attempts=0
observed_steam_pid=$(mapped_pids "$steam_executable")
while [ -z "$observed_steam_pid" ]; do
    owns_session || exit 0
    [ "$attempts" -lt 20 ] || exit 0
    attempts=$((attempts + 1))
    /bin/sleep 3
    observed_steam_pid=$(mapped_pids "$steam_executable")
done
case $observed_steam_pid in *[!0-9]*) exit 0 ;; esac
observed_server_pid=$(mapped_pids "$server_executable")
case $observed_server_pid in ''|*[!0-9]*) exit 0 ;; esac

run_shutdown_stage() {
    if [ "$session" = library ] && kill -0 "$observed_steam_pid" 2>/dev/null; then
        # Confirm that nobody reopened the window, without holding the launch lock across Wine calls.
        [ "$(steam_window_state)" = hidden ] || return 10
    fi
    /usr/bin/lockf -s -k -t 0 "$launch_lock" /bin/sh "$0" "$session" "$1" "$runner" "$windows_steam" \
        "$steam_executable" "$game_executable" "$server_executable" "$launch_lock" "$keep_open" \
        "$observed_steam_pid" "$observed_server_pid" "$shutdown_request"
}

game_seen=false
window_seen=false
last_launch_seen=
idle_checks=0
idle_limit=7
if [ "$session" = library ]; then idle_limit=1; fi
while owns_session && kill -0 "$observed_server_pid" 2>/dev/null; do
    launch_seen=$(/usr/bin/stat -f '%Fm' "$launch_lock")
    if [ "$launch_seen" != "$last_launch_seen" ]; then
        window_seen=false
        idle_checks=0
        last_launch_seen=$launch_seen
    fi
    should_quit=false
    if [ "$session" = library ]; then
        if ! kill -0 "$observed_steam_pid" 2>/dev/null; then
            replacement=$(mapped_pids "$steam_executable")
            case $replacement in
                '') should_quit=true ;;
                *[!0-9]*) exit 0 ;;
                *) observed_steam_pid=$replacement; window_seen=false ;;
            esac
        elif library_has_no_games; then
            case $(steam_window_state || true) in
                visible|minimized) window_seen=true ;;
                hidden) should_quit=$window_seen ;;
            esac
        fi
    elif is_running "$game_executable"; then
        game_seen=true
    elif [ "$game_seen" = true ] || ! kill -0 "$observed_steam_pid" 2>/dev/null; then
        should_quit=true
    fi

    if [ "$should_quit" = true ]; then
        if [ "$idle_checks" -eq 0 ]; then shutdown_request=$launch_seen; fi
        if [ "$idle_checks" -ge "$idle_limit" ]; then
            status=0
            run_shutdown_stage quit || status=$?
            if [ "$status" = 11 ]; then
                for check in 1 2 3 4 5 6 7 8; do
                    owns_session && kill -0 "$observed_server_pid" 2>/dev/null || exit 0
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
    else
        idle_checks=0
    fi
    /bin/sleep 3
done
