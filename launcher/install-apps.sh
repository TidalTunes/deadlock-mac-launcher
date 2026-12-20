#!/bin/sh

install_app_identifier() {
    case $1 in
        'Windows Steam') printf '%s\n' local.deadlock.windows-steam ;;
        Deadlock) printf '%s\n' local.deadlock.launcher ;;
        *) return 1 ;;
    esac
}

install_app_exists() {
    [ -e "$1" ] || [ -L "$1" ]
}

install_app_has_identity() {
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    [ -d "$1/Contents" ] && [ ! -L "$1/Contents" ] || return 1
    [ -f "$1/Contents/Info.plist" ] && [ ! -L "$1/Contents/Info.plist" ] || return 1
    [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$1/Contents/Info.plist" 2>/dev/null)" = "$3" ] &&
        [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$1/Contents/Info.plist" 2>/dev/null)" = "$2" ] &&
        [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundlePackageType' "$1/Contents/Info.plist" 2>/dev/null)" = APPL ]
}

install_app_has_executable() {
    [ -d "$1/Contents/MacOS" ] && [ ! -L "$1/Contents/MacOS" ] &&
        [ -f "$1/Contents/MacOS/$2" ] && [ ! -L "$1/Contents/MacOS/$2" ] &&
        [ -x "$1/Contents/MacOS/$2" ]
}

install_app_verify() {
    install_app_has_identity "$@" && install_app_has_executable "$1" "$2" &&
        /usr/bin/codesign --verify --deep --strict --all-architectures -R="identifier \"$3\"" "$1"
}

install_app_recognized() {
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    [ -d "$1/Contents" ] && [ ! -L "$1/Contents" ] || return 1
    if install_app_exists "$1/Contents/Info.plist"; then
        install_app_has_identity "$@"
    else
        # An incomplete bundle cannot verify, but its executable can still identify it.
        install_app_has_executable "$1" "$2" &&
            [ "$(/usr/bin/codesign --display --verbose=1 "$1/Contents/MacOS/$2" 2>&1 |
                /usr/bin/awk -F= '$1 == "Identifier" { print $2 }')" = "$3" ]
    fi
}

install_apps() (
    [ ! -L "$applications" ] || fail "The Applications directory is a symbolic link: $applications"
    /bin/mkdir -p "$applications" || fail "Couldn’t create $applications."

    stage=
    backup=
    trap 'if [ -n "$stage" ]; then /bin/rm -rf "$stage"; fi' EXIT
    trap 'exit 1' HUP INT TERM

    for name in 'Windows Steam' Deadlock; do
        identifier=$(install_app_identifier "$name") || fail "Unknown app: $name"
        bundled_app="$payload_dir/$name.app"
        installed_app="$applications/$name.app"
        install_app_verify "$bundled_app" "$name" "$identifier" || fail "The package copy of $name.app failed verification."

        if install_app_exists "$installed_app"; then
            install_app_recognized "$installed_app" "$name" "$identifier" ||
                fail "An unrelated item already exists at $installed_app. Move it aside and run the installer again."
            if install_app_verify "$installed_app" "$name" "$identifier" 2>/dev/null &&
                /usr/bin/diff -qr "$bundled_app" "$installed_app" >/dev/null; then
                continue
            fi
        fi

        if [ -z "$stage" ]; then
            stage=$(/usr/bin/mktemp -d "$applications/.windows-steam-stage.XXXXXXXX") || fail "Couldn’t stage the apps in $applications."
        fi
        /usr/bin/ditto "$bundled_app" "$stage/$name.app" || fail "Couldn’t stage $name.app."
        install_app_verify "$stage/$name.app" "$name" "$identifier" || fail "The staged copy of $name.app failed verification."
    done

    [ -n "$stage" ] || exit 0
    for name in 'Windows Steam' Deadlock; do
        staged_app="$stage/$name.app"
        [ -d "$staged_app" ] || continue
        identifier=$(install_app_identifier "$name") || fail "Unknown app: $name"
        installed_app="$applications/$name.app"
        saved_app=

        if install_app_exists "$installed_app"; then
            install_app_recognized "$installed_app" "$name" "$identifier" ||
                fail "An unrelated item appeared at $installed_app."
            if [ -z "$backup" ]; then
                backup=$(/usr/bin/mktemp -d "$applications/.windows-steam-backup.XXXXXXXX") || fail "Couldn’t create an app backup in $applications."
            fi
            /bin/mv -n "$installed_app" "$backup/" && ! install_app_exists "$installed_app" ||
                fail "Couldn’t back up $installed_app. Check $backup for the prior app."
            saved_app="$backup/$name.app"
            say "Previous $name.app saved to $saved_app"
        fi

        # Use the parent directory so mv cannot nest the staged bundle in an existing app.
        if ! /bin/mv -n "$staged_app" "$applications/" || install_app_exists "$staged_app"; then
            if [ -n "$saved_app" ] && ! install_app_exists "$installed_app"; then
                if /bin/mv -n "$saved_app" "$applications/" && ! install_app_exists "$saved_app"; then
                    say "Restored the previous $name.app."
                fi
            fi
            fail "Couldn’t install $installed_app."
        fi
        say "Installed $installed_app"
    done
)
