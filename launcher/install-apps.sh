#!/bin/sh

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
    local plist="$1/Contents/Info.plist" signature
    if install_app_exists "$plist"; then
        [ -f "$plist" ] && [ ! -L "$plist" ] || return 1
        if /usr/bin/plutil -lint -- "$plist" >/dev/null 2>&1; then
            install_app_has_identity "$@"
            return
        fi
    fi
    # The embedded identifier can identify an older app when its sealed plist is damaged.
    install_app_has_executable "$1" "$2" || return 1
    signature=$(/usr/bin/codesign --display --verbose=1 "$1/Contents/MacOS/$2" 2>&1) || return 1
    [ "$(printf '%s\n' "$signature" | /usr/bin/awk -F= '$1 == "Identifier" { print $2 }')" = "$3" ]
}

guard_steam_app_installable() {
    local name='Windows Steam' identifier=local.deadlock.windows-steam
    local bundled_app="$payload_dir/$name.app" installed_app="$applications/$name.app"
    [ ! -L "$applications" ] || fail "The Applications directory is a symbolic link: $applications"
    [ ! -e "$applications" ] || [ -d "$applications" ] || fail "The Applications path is not a directory: $applications"
    install_app_verify "$bundled_app" "$name" "$identifier" || fail "The package copy of $name.app failed verification."
    if install_app_exists "$installed_app"; then
        install_app_recognized "$installed_app" "$name" "$identifier" ||
            fail "An unrelated item already exists at $installed_app. Move it aside and run the installer again."
    fi
}

install_steam_app() (
    guard_steam_app_installable
    /bin/mkdir -p "$applications" || fail "Couldn’t create $applications."
    name='Windows Steam'
    identifier=local.deadlock.windows-steam
    bundled_app="$payload_dir/$name.app"
    installed_app="$applications/$name.app"

    if install_app_exists "$installed_app"; then
        if install_app_verify "$installed_app" "$name" "$identifier" 2>/dev/null &&
            /usr/bin/diff -qr "$bundled_app" "$installed_app" >/dev/null; then
            exit 0
        fi
    fi

    stage=$(/usr/bin/mktemp -d "$applications/.windows-steam-stage.XXXXXXXX") || fail "Couldn’t stage Windows Steam in $applications."
    saved_app=
    finish_app_install() {
        local install_result=$1
        trap - EXIT
        trap '' HUP INT TERM
        if [ "$install_result" -ne 0 ] && [ -n "$saved_app" ] && install_app_exists "$saved_app" &&
            ! install_app_exists "$installed_app"; then
            if /bin/mv -n "$saved_app" "$applications/" && ! install_app_exists "$saved_app"; then
                /bin/rmdir "$backup" 2>/dev/null || true
                say "Restored the previous $name.app." || true
            else
                say "The previous $name.app is in $saved_app." || true
            fi
        fi
        /bin/rm -rf "$stage" || true
        exit "$install_result"
    }
    trap 'finish_app_install "$?"' EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    staged_app="$stage/$name.app"
    /usr/bin/ditto "$bundled_app" "$staged_app" || fail "Couldn’t stage $name.app."
    install_app_verify "$staged_app" "$name" "$identifier" || fail "The staged copy of $name.app failed verification."

    if install_app_exists "$installed_app"; then
        install_app_recognized "$installed_app" "$name" "$identifier" ||
            fail "An unrelated item appeared at $installed_app."
        backup=$(/usr/bin/mktemp -d "$applications/.windows-steam-backup.XXXXXXXX") || fail "Couldn’t create an app backup in $applications."
        saved_app="$backup/$name.app"
        /bin/mv -n "$installed_app" "$backup/" && ! install_app_exists "$installed_app" ||
            fail "Couldn’t back up $installed_app. Check $backup for the prior app."
        say "Previous $name.app saved to $saved_app"
    fi

    # Use the parent directory so mv cannot nest the staged bundle in an existing app.
    if ! /bin/mv -n "$staged_app" "$applications/" || install_app_exists "$staged_app"; then
        fail "Couldn’t install $installed_app."
    fi
    say "Installed $installed_app"
)
