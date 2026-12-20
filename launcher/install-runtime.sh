# Sourced by the installer after it has locked the runtime and checked that Wine is idle.

wine_support_libraries=(
    libinotify.0.dylib libSDL2-2.0.0.dylib libgnutls.30.dylib libMacportsLegacySupport.dylib libz.1.dylib
    libzstd.1.dylib libbrotlienc.1.dylib libbrotlidec.1.dylib libbrotlicommon.1.dylib libintl.8.dylib
    libp11-kit.0.dylib libffi.8.dylib libidn2.0.dylib libunistring.5.dylib libiconv.2.dylib libtasn1.6.dylib
    libhogweed.6.dylib libnettle.8.dylib libgmp.10.dylib
)

runtime_file_matches() {
    local path=$1 expected=$2 actual
    [ -f "$path" ] || return 1
    actual=$(/usr/bin/shasum -a 256 < "$path") || return 1
    [ "${actual%% *}" = "$expected" ]
}

runtime_engine_ready() {
    local engine=$1/wswine.bundle
    [ -x "$engine/bin/wine" ] && [ -x "$engine/bin/wineserver" ] &&
        runtime_file_matches "$engine/version" 39dd4a67cc6e3557aa56fffc092683aa1eb1ae695ac70898aaf4ed7b18f17932 &&
        runtime_file_matches "$engine/bin/wine" 44f32defb3bde419e08a8d4d2a64633c8522e218e02fd5ad7ca0241fc1c45a5e &&
        runtime_file_matches "$engine/bin/wineserver" 9ff32b0c77da11635ae2eb602b4c8cb8e1307c0ed9bc850fcb706932dcd6d920 &&
        runtime_file_matches "$engine/lib/wine/x86_64-unix/ntdll.so" 76c86e42859579d4176bf32879bd90b5f0f82eb6b4f74d1b4ce1a06e63af806c &&
        runtime_file_matches "$engine/lib/wine/x86_64-unix/winemac.so" 40ac732abaa0a44716d944cc9982c04bcc56c0a206b66c313fe7cc3837404f94 &&
        runtime_file_matches "$engine/lib/wine/x86_64-unix/win32u.so" e55a9b2582d319d93eb3e86fe75953867a6edf92445759b00a2e6c15bc82f9bb &&
        runtime_file_matches "$engine/lib/wine/x86_64-unix/winegstreamer.so" 433ef426ac017f84ce12da65391084ee017b4c50d6187cce81d0e9774a854f38 &&
        runtime_file_matches "$engine/lib/wine/x86_64-unix/winecoreaudio.so" 7a6bdb2f75cf8555873cee041f0c7a515e49f822d9ffd27aa7ca0f23206cac10 &&
        runtime_file_matches "$engine/lib/wine/x86_64-windows/wineboot.exe" fa6338a729d25c2bc11ceffa491338c73c76f35915622e8cdb831bac46b21def
}

runtime_template_ready() {
    local contents=$1/Contents
    local gst="$contents/Frameworks/GStreamer.framework/Versions/1.0"
    local scanner="$gst/libexec/gstreamer-1.0/gst-plugin-scanner"
    local dxmt="$contents/SharedSupport/renderer/dxmt"
    [ -x "$scanner" ] && [ -s "$contents/Frameworks/libgnutls.30.dylib" ] &&
        runtime_media_dependencies_ready "$gst" &&
        runtime_file_matches "$scanner" 2117f7b9d8b6ab34e327f92dc822c323a15fd0e76397c66998765004de762871 &&
        runtime_file_matches "$contents/Frameworks/libinotify.0.dylib" 38ce29a0bc0339b346b5b43bbc65b42c1e317495437bd8455087f1298d95ce5c &&
        runtime_file_matches "$dxmt/version" 7a3b07886764285794d9fb49cc9efcd81cb04131ef0d4197a7c73c31e5b782b2 &&
        runtime_file_matches "$dxmt/wine/x86_64-windows/d3d11.dll" 90bf11b791af80da3936fd02870331d397a9efd70f2c0b2172eb83e7c5a81185 &&
        runtime_file_matches "$dxmt/wine/x86_64-windows/dxgi.dll" 34f7279c15a29a32b3d988e808826f3a9a18635a483b84d80b8fbbeea4a9e5a5 &&
        runtime_file_matches "$dxmt/wine/x86_64-unix/winemetal.so" 62dbce6c66f23308fcdf58fba7371271b0412a71074ad7add87a801516ce473a
}

runtime_wine_libraries_ready() {
    local libraries=$1 library
    for library in "${wine_support_libraries[@]}"; do
        [ -s "$libraries/$library" ] || return 1
    done
    runtime_file_matches "$libraries/libinotify.0.dylib" 0565014c42c3506fb5635aeb12f09bad3a4eef8f7ff3e6c9cf9d9e9e6b339df8 &&
        runtime_file_matches "$libraries/libgnutls.30.dylib" bd77ffb9ed2485d543b3640c458d2c6646eeca47c13f8f4b5a6a77edbfdf6200 &&
        runtime_file_matches "$libraries/libnettle.8.dylib" 623cc95dc2d8c5823c653a991347616991c50a0f6f0e45641984a296a1a05fce &&
        runtime_file_matches "$libraries/libSDL2-2.0.0.dylib" fef935ed11857267750d1e80ae38d14412c7e89a14a8a0d449ac10cc1d63dfd8
}

runtime_media_dependencies_ready() {
    local gst=$1 library
    for library in libgstvideo-1.0.0.dylib libgstaudio-1.0.0.dylib libgstbase-1.0.0.dylib \
        libgsttag-1.0.0.dylib libgobject-2.0.0.dylib libglib-2.0.0.dylib; do
        [ -s "$gst/lib/$library" ] || return 1
    done
}

runtime_media_ready() {
    local gst="$1/Versions/1.0"
    local scanner="$gst/libexec/gstreamer-1.0/gst-plugin-scanner"
    [ -x "$scanner" ] &&
        runtime_media_dependencies_ready "$gst" &&
        runtime_file_matches "$scanner" db3224764a96c6ec1fa7a6ac0ffb039406e9a6dcc7b4dc7b05b03aa9e995144d &&
        runtime_file_matches "$gst/lib/libgstreamer-1.0.0.dylib" 1fe03865c8bfa126ed2813e88271456ec1f5cc63e9c94de4830a31a80e8b7949 &&
        runtime_file_matches "$gst/lib/libfreetype.6.dylib" 9a600327c2f49cc1fab9ce49072f5d46b60c81212440be758c1050b11d9c6306 &&
        runtime_file_matches "$gst/lib/libintl.8.dylib" 3c6ff15d13b20f0cd08dff6cce2a13e0597b186d6223ce2d3e5f87b5c317734c &&
        runtime_file_matches "$gst/lib/gstreamer-1.0/libgstlibav.dylib" ba1c9f976b3f7ebdcdefdbbe52a33c59afed3ac9691dc6b0adc45b0d97ed1aef
}

runtime_graphics_ready() {
    local dxmt=$1
    runtime_file_matches "$dxmt/x86_64-windows/d3d11.dll" f7a88e0c970063bc5919966e6831ae24a000242c0e4591a2770a07c69ae72dbe &&
        runtime_file_matches "$dxmt/x86_64-windows/dxgi.dll" 92ed6ac27f7c8de575aae0f947df63c7b006b8530ea6cec325f31711af5c21a2 &&
        runtime_file_matches "$dxmt/x86_64-unix/winemetal.so" e45f6c936ac61e241c40b86a49f1ac59706de68bb392b32d5be5b8e1ed585ca0
}

runtime_support_ready() {
    [ -d "$1" ] && [ ! -L "$1" ] &&
        runtime_wine_libraries_ready "$1/wine-libs" && runtime_media_ready "$1/GStreamer.framework" &&
        runtime_graphics_ready "$1/dxmt"
}

install_wine_support_libraries() {
    local unpack=$1 destination=$2 library
    local archive='wine-stable-11.0_1-macos-x64.tar.xz' source='Wine Stable.app/Contents/Resources/wine/lib'

    say "Downloading verified networking and file notification libraries."
    download "https://github.com/Gcenx/macOS_Wine_builds/releases/download/11.0_1/$archive" "$stage/$archive"
    verify_sha "$stage/$archive" b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388
    /usr/bin/tar --exclude "$source/wine" -xf "$stage/$archive" -C "$unpack" "$source" ||
        fail "Couldn’t extract Wine’s support libraries."
    /bin/mkdir "$destination" || fail "Couldn’t stage Wine’s support libraries."
    # Keep this GnuTLS build and its @loader_path dependencies together.
    for library in "${wine_support_libraries[@]}"; do
        /bin/cp -L "$unpack/$source/$library" "$destination/" || fail "Couldn’t stage $library."
    done
}

install_graphics_libraries() {
    say "Downloading the verified DXMT graphics libraries."
    download 'https://github.com/3Shain/dxmt/releases/download/v0.81/dxmt-v0.81.tar.gz' "$stage/dxmt.tar.gz"
    verify_sha "$stage/dxmt.tar.gz" 476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3
    /usr/bin/tar -xzf "$stage/dxmt.tar.gz" -C "$1" || fail "Couldn’t extract the DXMT graphics libraries."
    /bin/mv "$1/v0.81" "$2" || fail "Couldn’t stage the DXMT graphics libraries."
}

install_media_libraries() {
    local contents="$1/gstreamer-package" framework=$2 version=1.28.10 pkg part
    pkg="gstreamer-1.0-$version-universal.pkg"

    say "Downloading the verified GStreamer media libraries."
    download "https://gstreamer.freedesktop.org/pkg/macos/$version/$pkg" "$stage/$pkg"
    verify_sha "$stage/$pkg" aefcfc170d13fdefc88823bfd0705da5e6cf7d9e99fd4c6f97145777aa3a67b9
    say "Preparing the media libraries."
    # Extract the framework into the user's runtime without running package scripts.
    /usr/sbin/pkgutil --expand-full "$stage/$pkg" "$contents" || fail "Couldn’t extract the GStreamer media libraries."
    /usr/bin/ditto "$contents/osx-framework-$version-universal.pkg/Payload" "$framework" ||
        fail "Couldn’t stage the GStreamer framework."
    for part in "$contents"/*.pkg; do
        case ${part##*/} in
            osx-framework-*|gstreamer-1.0-devtools-*|gstreamer-1.0-gtk-*|gstreamer-1.0-python-*) continue ;;
        esac
        /usr/bin/ditto "$part/Payload" "$framework/Versions/1.0" || fail "Couldn’t stage ${part##*/}."
    done
}

install_runtime_support() {
    local unpack=$1 support="$1/support" previous="$runtime/support" component check install
    /bin/mkdir "$support" || fail "Couldn’t stage the runtime support libraries."
    for component in dxmt GStreamer.framework wine-libs; do
        case $component in
            dxmt) check=runtime_graphics_ready; install=install_graphics_libraries ;;
            GStreamer.framework) check=runtime_media_ready; install=install_media_libraries ;;
            wine-libs) check=runtime_wine_libraries_ready; install=install_wine_support_libraries ;;
        esac
        if [ ! -L "$previous" ] && [ ! -L "$previous/$component" ] && "$check" "$previous/$component"; then
            /bin/cp -cRPp "$previous/$component" "$support/$component" || fail "Couldn’t stage the existing $component."
        else
            "$install" "$unpack" "$support/$component"
        fi
    done
    runtime_support_ready "$support" || fail "The verified packages are missing graphics or media files."
    install_runtime_component support "$support"
}

install_runtime_component() (
    local component=$1 source=$2
    local target="$runtime/$component" incoming backup=
    # Move staged files to the destination volume before touching the active component.
    incoming=$(/usr/bin/mktemp -d "$runtime/.incoming-runtime.XXXXXXXX") || fail "Couldn’t stage $component."
    finish_component_install() {
        local status=$1 saved="$backup/$component"
        trap - EXIT
        trap '' HUP INT TERM
        if [ "$status" -ne 0 ] && [ -n "$backup" ] && { [ -e "$saved" ] || [ -L "$saved" ]; } &&
            [ ! -e "$target" ] && [ ! -L "$target" ]; then
            /bin/mv -n "$saved" "$runtime/" || true
            if [ -e "$saved" ] || [ -L "$saved" ]; then
                printf 'The previous %s is still in %s.\n' "$component" "$backup" >&2
            else
                /bin/rmdir "$backup" 2>/dev/null || true
            fi
        fi
        /bin/rm -rf "$incoming" || true
        exit "$status"
    }
    trap 'finish_component_install "$?"' EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    /bin/mv "$source" "$incoming/$component" || fail "Couldn’t stage $component in $incoming."
    if [ -e "$target" ] || [ -L "$target" ]; then
        backup=$(/usr/bin/mktemp -d "$runtime/.replaced-runtime.XXXXXXXX") || fail "Couldn’t back up $component."
        /bin/mv "$target" "$backup/$component" || fail "Couldn’t back up $component in $backup."
    fi
    /bin/mv -n "$incoming/$component" "$runtime/" &&
        [ ! -e "$incoming/$component" ] && [ ! -L "$incoming/$component" ] || fail "Couldn’t install $component."
    if [ -n "$backup" ]; then
        say "Kept the previous $component in $backup."
    fi
)

runtime_registry_ready() {
    local header
    [ -f "$1" ] && IFS='' read -r header < "$1" && [ "$header" = 'WINE REGISTRY Version 2' ]
}

runtime_c_drive_ready() {
    local path=$1 prefix_dir drive mapped_drive
    [ ! -L "$path/drive_c" ] && [ ! -L "$path/dosdevices" ] || return 1
    prefix_dir=$(CDPATH='' cd -- "$path" && pwd -P) || return 1
    drive=$(CDPATH='' cd -- "$path/drive_c" && pwd -P) || return 1
    mapped_drive=$(CDPATH='' cd -- "$path/dosdevices/c:" 2>/dev/null && pwd -P) || return 1
    [ "$drive" = "$prefix_dir/drive_c" ] && [ "$mapped_drive" = "$drive" ]
}

runtime_prefix_can_write() {
    local path=$1 entry c_drive="$1/dosdevices/c:"
    for entry in "$path" "$path/drive_c" "$path/dosdevices" "$path/system.reg" "$path/user.reg" "$path/userdef.reg"; do
        [ ! -L "$entry" ] || return 1
    done
    if [ -e "$c_drive" ] || [ -L "$c_drive" ]; then
        runtime_c_drive_ready "$path" || { [ -L "$c_drive" ] && [ "$(/usr/bin/readlink "$c_drive")" = ../drive_c ]; }
    fi
}

runtime_prefix_known() {
    local path=$1
    [ -d "$path/drive_c" ] &&
        { runtime_registry_ready "$path/system.reg" || runtime_registry_ready "$path/user.reg" ||
          [ -d "$path/drive_c/windows" ] || runtime_c_drive_ready "$path"; }
}

runtime_prefix_ready() {
    local path=$1
    runtime_registry_ready "$path/system.reg" && runtime_registry_ready "$path/user.reg" &&
        [ -f "$path/drive_c/windows/system32/kernel32.dll" ] && runtime_c_drive_ready "$path"
}

runtime_find_steam() {
    local path=$1 directory executable
    for directory in "$path/drive_c/Program Files (x86)/Steam" "$path/drive_c/Program Files/Steam"; do
        for executable in "$directory/steam.exe" "$directory/Steam.exe"; do
            if [ -s "$executable" ] && /usr/bin/file -b "$executable" | /usr/bin/grep -q '^PE32'; then
                printf '%s\n' "$executable"
                return 0
            fi
        done
    done
    return 1
}

adopt_legacy_runtime_prefix() {
    [ "$runtime" = "$HOME/Library/Application Support/Deadlock Launcher" ] || return 0
    local checkout legacy location found= incoming steam_executable legacy_server
    checkout=$(CDPATH='' cd -- "$(/usr/bin/dirname "$runner")/.." && pwd -P) || return 0
    # Only consider the earlier layout of this launcher, with its own Wine engine beside the prefix.
    for legacy in "$PWD/.runtime" "$checkout/.runtime" "$HOME/windows-steam-for-mac/.runtime" \
        "$HOME/deadlock-mac-launcher/.runtime" "$HOME/Desktop/deadlock-mac-launcher/.runtime" \
        "$HOME/Desktop/Mac_Deadlock/.runtime"; do
        [ ! -L "$legacy" ] && [ -d "$legacy/prefix" ] && [ ! -L "$legacy/prefix" ] || continue
        runtime_file_matches "$legacy/engine-10/wswine.bundle/version" 39dd4a67cc6e3557aa56fffc092683aa1eb1ae695ac70898aaf4ed7b18f17932 || continue
        runtime_prefix_ready "$legacy/prefix" && steam_executable=$(runtime_find_steam "$legacy/prefix") || continue
        location=$(CDPATH='' cd -- "$legacy/prefix" && pwd -P) || continue
        [ "$location" != "$found" ] || continue
        if [ -n "$found" ]; then
            say "Found more than one earlier Steam prefix. They will stay in place."
            return 0
        fi
        # Avoid cloning an in-use Wine registry or partially written game data.
        legacy_server="$legacy/engine-10/wswine.bundle/bin/wineserver"
        if [ -f "$legacy_server" ]; then
            runtime_processes_idle "$steam_executable" "$legacy_server" || fail "Close Windows Steam in the earlier setup before importing it."
        else
            runtime_processes_idle "$steam_executable" || fail "Close Windows Steam in the earlier setup before importing it."
        fi
        found=$location
    done
    [ -n "$found" ] || return 0
    incoming=$(/usr/bin/mktemp -d "$runtime/.incoming-prefix.XXXXXXXX") || fail "Couldn’t stage the earlier Steam prefix."
    say "Copying the earlier Steam installation and games."
    /bin/cp -cRPp "$found" "$incoming/prefix" || fail "Couldn’t copy the earlier Steam prefix. The original is in $found."
    if ! runtime_prefix_ready "$incoming/prefix" || ! runtime_find_steam "$incoming/prefix" >/dev/null; then
        fail "Couldn’t verify the copied Steam prefix. The original is in $found."
    fi
    /bin/mv "$incoming/prefix" "$runtime/prefix" || fail "Couldn’t import the copied Steam prefix from $incoming."
    /bin/rmdir "$incoming" || true
}

run_install_wine() {
    local seconds=$1 deadline pid status=0
    shift
    deadline=$((SECONDS + seconds))
    (
        if [ -d "$runtime/prefix/drive_c" ]; then
            CDPATH='' cd -- "$runtime/prefix/drive_c" || exit 1
        fi
        export WINDOWS_STEAM_RUNTIME="$runtime"
        exec "$runner" "$@"
    ) &
    pid=$!
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$SECONDS" -ge "$deadline" ]; then
            kill -TERM "$pid" 2>/dev/null || true
            /bin/sleep 2
            kill -KILL "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
            status=124
            break
        fi
        /bin/sleep 1
    done
    if [ "$status" -eq 0 ]; then
        wait "$pid" || status=$?
    fi
    if [ "$status" -ne 0 ] && [ "$1" != --stop-wineserver ]; then
        # Setup owns this previously idle prefix while holding its launch lock.
        run_install_wine 10 --stop-wineserver || true
    fi
    return "$status"
}

harden_new_runtime_prefix() {
    local prefix=$1 prefix_dir home_dir profile name folder destination original candidate parent
    local users="$1/drive_c/users" dosdevices="$1/dosdevices" root_drive="$1/dosdevices/z:"
    [ ! -L "$prefix" ] && [ ! -L "$prefix/drive_c" ] || fail "Couldn’t verify the newly created Windows Steam prefix."
    if [ ! -L "$dosdevices" ] && [ -L "$root_drive" ] && [ "$(/usr/bin/readlink "$root_drive")" = / ]; then
        /bin/rm "$root_drive" || fail "Couldn’t remove Wine’s default host-filesystem drive."
    fi
    [ -d "$users" ] && [ ! -L "$users" ] || return 0
    home_dir=$(CDPATH='' cd -- "$HOME" && pwd -P) || fail "Couldn’t identify the Mac home folder."
    prefix_dir=$(CDPATH='' cd -- "$prefix" && pwd -P) || fail "Couldn’t identify the Windows Steam prefix."
    for profile in "$users"/*; do
        [ -d "$profile" ] && [ ! -L "$profile" ] || continue
        for name in Desktop Documents Downloads Music Pictures Videos; do
            folder="$profile/$name"
            [ -L "$folder" ] || continue
            original=$(/usr/bin/readlink "$folder") || continue
            if ! destination=$(/bin/realpath -q "$folder"); then
                # Resolve the parent when the default Mac folder itself does not exist.
                case $original in /*) candidate=$original ;; *) candidate="$profile/$original" ;; esac
                case ${candidate##*/} in ''|.|..) continue ;; esac
                parent=$(/bin/realpath -q "$(/usr/bin/dirname "$candidate")") || continue
                destination="$parent/${candidate##*/}"
            fi
            case $destination in
                "$prefix_dir"|"$prefix_dir"/*) continue ;;
                "$home_dir"|"$home_dir"/*) ;;
                *) continue ;;
            esac
            /bin/rm "$folder" || fail "Couldn’t replace the default Windows $name link."
            if ! /bin/mkdir "$folder"; then
                /bin/ln -s "$original" "$folder" || true
                fail "Couldn’t create a local Windows $name folder."
            fi
        done
    done
}

install_windows_steam() (
    local setup_dir setup_path default_data= alternate_data=
    local drive="$runtime/prefix/drive_c" default_dir alternate
    local setup_args=(/S)
    default_dir="$drive/Program Files (x86)/Steam"
    alternate="$drive/Program Files/Steam"
    if [ -L "$alternate" ] || [ -L "$drive/Program Files" ] ||
        [ -L "$default_dir" ] || [ -L "$drive/Program Files (x86)" ]; then
        fail "An existing Steam installation folder is redirected. Restore the original folder and try again."
    fi
    if [ -d "$default_dir" ]; then
        default_data=$(/usr/bin/find "$default_dir" -mindepth 1 -maxdepth 1 -print -quit) ||
            fail "Couldn’t inspect the existing Steam folder in Program Files (x86)."
    fi
    if [ -d "$alternate" ]; then
        alternate_data=$(/usr/bin/find "$alternate" -mindepth 1 -maxdepth 1 -print -quit) ||
            fail "Couldn’t inspect the existing Steam folder in Program Files."
    fi
    # Wine joins these parts into the unquoted final /D value required by NSIS.
    if [ -n "$default_data" ] && [ -n "$alternate_data" ]; then
        fail "Two incomplete Steam installs contain files. Keep the intended Steam folder in Program Files or Program Files (x86), move the other aside, and try again."
    elif [ -n "$alternate_data" ]; then
        setup_args+=('/D=C:\Program' 'Files\Steam')
    elif [ -n "$default_data" ]; then
        setup_args+=('/D=C:\Program' 'Files' '(x86)\Steam')
    fi
    say "Downloading the verified Windows Steam installer from Valve."
    download 'https://cdn.fastly.steamstatic.com/client/installer/SteamSetup.exe' "$stage/SteamSetup.exe"
    verify_sha "$stage/SteamSetup.exe" 7d3654531c32d941b8cae81c4137fc542172bfa9635f169cb392f245a0a12bcb \
        "Valve’s Windows Steam installer did not match this release. Check GitHub for a newer Windows Steam for Mac installer."
    setup_dir=$(/usr/bin/mktemp -d "$runtime/prefix/drive_c/WindowsSteamSetup.XXXXXXXX") || fail "Couldn’t stage the Windows Steam installer."
    trap '/bin/rm -f "$setup_dir/SteamSetup.exe"; /bin/rmdir "$setup_dir" 2>/dev/null || true' EXIT
    /bin/cp "$stage/SteamSetup.exe" "$setup_dir/SteamSetup.exe" || fail "Couldn’t copy the Windows Steam installer into Wine."
    setup_path="C:\\${setup_dir##*/}\\SteamSetup.exe"
    say "Installing Windows Steam."
    WINEDLLOVERRIDES='mscoree,mshtml,winemenubuilder.exe=' run_install_wine 180 "$setup_path" "${setup_args[@]}" ||
        fail "The Windows Steam installer did not finish successfully. You can retry setup."
    runtime_find_steam "$runtime/prefix" >/dev/null || fail "Steam didn’t install a runnable Windows client. You can retry setup."
)

install_runtime() {
    local engine='WS12WineSikarugir10.0_8.tar.xz' prefix="$runtime/prefix" support="$runtime/support"
    local unpack="$stage/runtime-unpack" first_entry ready_deadline harden_new_prefix=false
    /bin/mkdir -p "$runtime" "$unpack" || fail "Couldn’t prepare the Windows Steam runtime directory."

    if ! runtime_engine_ready "$runtime/engine-10"; then
        say "Downloading the verified Sikarugir Wine engine."
        download "https://github.com/Sikarugir-App/Engines/releases/download/v1.0/$engine" "$stage/$engine" ||
            fail "Couldn’t download the Sikarugir Wine engine."
        verify_sha "$stage/$engine" 2a6bcf2a3bf13cddf825599b6bc1e3659cbf71e1282c6d77141a92f6ac8d4c68 ||
            fail "The Sikarugir Wine archive did not match the verified download."
        /bin/mkdir -p "$unpack/engine-10" || fail "Couldn’t stage the Wine engine."
        /usr/bin/tar -xf "$stage/$engine" -C "$unpack/engine-10" || fail "Couldn’t extract the Wine engine."
        runtime_engine_ready "$unpack/engine-10" || fail "The verified archive is missing Wine engine files."
        install_runtime_component engine-10 "$unpack/engine-10"
    fi

    if ! runtime_support_ready "$support"; then
        if [ -e "$support" ] || [ -L "$support" ] || ! runtime_template_ready "$runtime/Template-1.0.26.app"; then
            install_runtime_support "$unpack"
        fi
    fi

    if [ ! -e "$prefix" ] && [ ! -L "$prefix" ]; then
        adopt_legacy_runtime_prefix
    fi
    if [ ! -e "$prefix" ] && [ ! -L "$prefix" ]; then
        /bin/mkdir -m 700 "$prefix" || fail "Couldn’t create the Windows Steam prefix."
        : > "$prefix/.launcher-created" || fail "Couldn’t record creation of the Windows Steam prefix."
    fi
    [ -d "$prefix" ] || fail "The Windows Steam prefix path is occupied. Its contents were kept at $prefix."
    if ! runtime_prefix_ready "$prefix"; then
        runtime_prefix_can_write "$prefix" || fail "The Wine prefix has redirected system files or drives. Restore the original paths and try again."
        first_entry=$(/usr/bin/find "$prefix" -mindepth 1 -maxdepth 1 -print -quit) || fail "Couldn’t inspect the Windows Steam prefix."
        if [ -L "$prefix" ] || { [ -n "$first_entry" ] && [ ! -f "$prefix/.launcher-created" ] && ! runtime_prefix_known "$prefix"; }; then
            fail "Couldn’t recognize the existing Windows Steam prefix. Its contents were kept at $prefix."
        fi
        say "Preparing the Windows Steam prefix."
        WINEDLLOVERRIDES='mscoree,mshtml,winemenubuilder.exe=' run_install_wine 120 wineboot --init ||
            fail "Wine didn’t finish setting up the Windows Steam prefix. You can retry setup."
        # Wine can exit wineboot before wineserver has written both registry files.
        ready_deadline=$((SECONDS + 30))
        until runtime_prefix_ready "$prefix"; do
            [ "$SECONDS" -lt "$ready_deadline" ] || fail "Wine didn’t create a complete Windows Steam prefix. You can retry setup."
            /bin/sleep 1
        done
    fi
    if [ -f "$prefix/.launcher-created" ] && [ ! -L "$prefix/.launcher-created" ] &&
        [ ! -e "$prefix/.launcher-defaults-hardened" ] && [ ! -L "$prefix/.launcher-defaults-hardened" ]; then
        harden_new_prefix=true
        harden_new_runtime_prefix "$prefix"
    fi
    if ! runtime_find_steam "$prefix" >/dev/null; then
        runtime_prefix_can_write "$prefix" || fail "The Wine prefix has redirected system files or drives. Restore the original paths and try again."
        install_windows_steam || fail "Couldn’t install Windows Steam. The prefix was kept for retrying."
    fi
    if [ "$harden_new_prefix" = true ]; then
        # Steam setup can initialize Windows profile folders after the first wineboot.
        harden_new_runtime_prefix "$prefix"
        : > "$prefix/.launcher-defaults-hardened" || fail "Couldn’t record the new prefix’s folder setup."
    fi
    say "Windows Steam runtime is ready."
}
