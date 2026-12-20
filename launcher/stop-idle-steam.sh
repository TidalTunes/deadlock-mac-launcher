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
    lookup_status=0
    lookup=$(/usr/sbin/lsof -w -t -a -d txt -- "$1" 2>&1) || lookup_status=$?
    if [ "$lookup_status" -eq 1 ] && [ -z "$lookup" ]; then return 0; fi
    [ "$lookup_status" -eq 0 ] || return 1
    printf '%s\n' "$lookup"
}

steam_window_state() {
    # Wine lists window styles without attaching to Steam. WS_MINIMIZE and
    # WS_VISIBLE distinguish the two actions that Steam logs as hidden.
    # Redirect the probe to a temporary file so Wine descendants cannot hold the output pipe open.
    windows=$(cd "$steam_dir" && /usr/bin/perl -MFile::Temp=tempfile -MPOSIX=WNOHANG -e '
        my ($output) = tempfile(UNLINK => 1);
        my $pid = fork();
        exit 1 unless defined $pid;
        if (!$pid) {
            open STDOUT, ">&", $output or exit 1;
            open STDERR, ">", "/dev/null" or exit 1;
            exec {$ARGV[0]} @ARGV or exit 1;
        }
        local $SIG{ALRM} = sub {
            if (waitpid($pid, WNOHANG) == 0) {
                kill "KILL", $pid;
                waitpid($pid, 0);
            }
            exit 1;
        };
        alarm 2;
        my $waited = waitpid($pid, 0);
        my $result = $?;
        alarm 0;
        exit 1 unless $waited == $pid && $result == 0;
        seek $output, 0, 0 or exit 1;
        print while <$output>;
    ' "$runner" winedbg.exe --command 'info wnd') || return 1
    printf '%s\n' "$windows" | /usr/bin/awk '
        $1 == "Window" && $2 == "handle" { table = 1 }
        $2 == "SDL_app" && $6 == "Steam" && NF == 6 && length($3) == 8 {
            if ($3 !~ /^[[:xdigit:]]+$/) { invalid = 1; next }
            found = 1
            high = tolower(substr($3, 1, 1))
            if (high ~ /[2367abef]/) minimized = 1
            else if (high ~ /[13579bdf]/) visible = 1
        }
        END {
            if (!table || !found || invalid) exit 1
            if (visible) print "visible"
            else if (minimized) print "minimized"
            else print "hidden"
        }
    '
}

library_manifests_are_idle() {
    manifest_check=$1
    shift
    for manifest in "$steamapps"/appmanifest_*.acf; do
        [ -e "$manifest" ] || continue
        [ -f "$manifest" ] && [ -s "$manifest" ] || return 1
        set -- "$@" "$manifest"
    done
    [ "$#" -gt 0 ] || return 0
    /usr/bin/awk -F '"' -v check="$manifest_check" -v legacy="$legacy_manifest" '
        FNR == 1 {
            if (NR != 1 && !flags) exit 1
            flags = 0
        }
        $2 == "StateFlags" {
            if (flags++ || $4 !~ /^[0-9]+$/) exit 1
            if (check == "games" && FILENAME != legacy && int($4 / 64) % 2) exit 1
            if (check == "updates" && $4 != 4 && !(FILENAME == legacy && $4 == 68)) exit 1
        }
        END { if (!flags) exit 1 }
    ' "$@"
}

library_has_no_games() {
    legacy_app=
    legacy_manifest=
    if [ -f "$game_executable" ]; then
        legacy_pids=$(mapped_pids "$game_executable") || return 1
        [ -z "$legacy_pids" ] || return 1
        # Older Deadlock sessions can leave stale records. Ignore only the known local copy.
        legacy_app=1422450
        legacy_manifest="$steamapps/appmanifest_$legacy_app.acf"
    fi
    library_manifests_are_idle games || return 1
    game_log=$steam_dir/logs/gameprocess_log.txt
    [ -f "$game_log" ] || return 0
    /usr/bin/awk -v legacy="$legacy_app" '
        $3 == "AppID" && $5 == "adding" && $6 == "PID" { active[$7] = $4 }
        $3 == "AppID" && $5 == "no" && $7 == "tracking" && $8 == "PID" { delete active[$9] }
        $3 == "Remove" && $5 == "from" && $6 == "running" {
            for (pid in active) if (active[pid] == $4) delete active[pid]
        }
        END { for (pid in active) if (active[pid] != legacy) exit 1 }
    ' "$game_log"
}

library_has_no_updates() {
    # The default library has an activity manifest for each installed game.
    library_count=$(/usr/bin/awk -F '"' '$2 == "path" { count++ } END { print count + 0 }' \
        "$steamapps/libraryfolders.vdf") || return 1
    [ "$library_count" = 1 ] || return 1
    library_manifests_are_idle updates || return 1
    for download in "$steamapps"/downloading/* "$steamapps"/workshop/downloads/* \
        "$steamapps"/workshop/temp/*; do
        [ ! -e "$download" ] || return 1
    done
}

if [ "$mode" != watch ]; then
    # Recheck ownership and requests that arrived during the shutdown grace period.
    owns_session || exit 0
    current_server=$(mapped_pids "$server_executable") || exit 10
    [ "$current_server" = "${10}" ] || exit 0
    [ "$(/usr/bin/stat -f '%Fm' "$launch_lock")" = "${11}" ] || exit 10
    current_steam=$(mapped_pids "$steam_executable") || exit 10
    if [ "$current_steam" != "$9" ]; then
        [ -z "$current_steam" ] && ! kill -0 "$9" 2>/dev/null || exit 0
    fi
    # A Steam process exit does not establish that its games have exited.
    library_has_no_games || exit 10
    if [ "$session" = deadlock ]; then
        last_launch=$(/usr/bin/stat -f '%m' "$launch_lock")
        now=$(/bin/date +%s)
        [ "$((now - last_launch))" -ge 21 ] || exit 10
        library_has_no_updates || exit 10
    elif [ -n "$current_steam" ] && [ "$mode" != quit ]; then
        # Steam can pause its own downloads on request. A forced exit must wait.
        library_has_no_updates || exit 10
    fi
    confirmed_steam=$(mapped_pids "$steam_executable") || exit 10
    [ "$confirmed_steam" = "$current_steam" ] || exit 10
    confirmed_server=$(mapped_pids "$server_executable") || exit 10
    [ "$confirmed_server" = "${10}" ] || exit 0
    if [ "$session" = library ] && [ -n "$current_steam" ]; then
        # Reopening through Steam itself does not update the launch generation.
        [ "$(steam_window_state)" = hidden ] || exit 10
        kill -0 "$9" 2>/dev/null && kill -0 "${10}" 2>/dev/null || exit 10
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
observed_steam_pid=$(mapped_pids "$steam_executable") || observed_steam_pid=
while [ -z "$observed_steam_pid" ]; do
    owns_session || exit 0
    [ "$attempts" -lt 20 ] || exit 0
    attempts=$((attempts + 1))
    /bin/sleep 3
    observed_steam_pid=$(mapped_pids "$steam_executable") || observed_steam_pid=
done
case $observed_steam_pid in *[!0-9]*) exit 0 ;; esac
observed_server_pid=$(mapped_pids "$server_executable") || exit 0
case $observed_server_pid in ''|*[!0-9]*) exit 0 ;; esac

run_shutdown_stage() {
    /usr/bin/lockf -s -k -t 0 "$launch_lock" /bin/sh "$0" "$session" "$1" "$runner" "$windows_steam" \
        "$steam_executable" "$game_executable" "$server_executable" "$launch_lock" "$keep_open" \
        "$observed_steam_pid" "$observed_server_pid" "$shutdown_request"
}

game_seen=false
window_seen=false
last_launch_seen=
idle_checks=0
idle_limit=7
shutdown_stage=quit
stage_wait=0
if [ "$session" = library ]; then idle_limit=1; fi
while owns_session && kill -0 "$observed_server_pid" 2>/dev/null; do
    launch_seen=$(/usr/bin/stat -f '%Fm' "$launch_lock")
    if [ "$launch_seen" != "$last_launch_seen" ]; then
        window_seen=false
        idle_checks=0
        shutdown_stage=quit
        stage_wait=0
        last_launch_seen=$launch_seen
    fi
    should_quit=false
    if [ "$session" = library ]; then
        if ! kill -0 "$observed_steam_pid" 2>/dev/null; then
            if replacement=$(mapped_pids "$steam_executable"); then
                case $replacement in
                    '') should_quit=true ;;
                    *[!0-9]*) exit 0 ;;
                    *) observed_steam_pid=$replacement; window_seen=false; shutdown_stage=quit; stage_wait=0 ;;
                esac
            fi
        else
            # Observe the Steam window even during a game. Shutdown stages check activity themselves.
            case $(steam_window_state || true) in
                visible|minimized) window_seen=true; shutdown_stage=quit; stage_wait=0 ;;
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
        if [ "$idle_checks" -ge "$idle_limit" ] && [ "$stage_wait" -eq 0 ]; then
            status=0
            run_shutdown_stage "$shutdown_stage" || status=$?
            # A veto retries the current stage, without sending the graceful quit request again.
            case $status in
                10|75) idle_checks=0; stage_wait=2 ;;
                11) shutdown_stage=drain; stage_wait=8 ;;
                12) shutdown_stage=force-drain; stage_wait=2 ;;
                *) exit "$status" ;;
            esac
        fi
        idle_checks=$((idle_checks + 1))
    else
        idle_checks=0
    fi
    /bin/sleep 3
    if [ "$stage_wait" -gt 0 ]; then stage_wait=$((stage_wait - 1)); fi
done
