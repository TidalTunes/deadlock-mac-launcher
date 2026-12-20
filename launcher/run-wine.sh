#!/bin/sh
set -eu

runtime=${WINDOWS_STEAM_RUNTIME:-"$HOME/Library/Application Support/Deadlock Launcher"}
frameworks="$runtime/support"
if [ -d "$frameworks" ]; then
    dxmt="$frameworks/dxmt"
    gstreamer="$frameworks/GStreamer.framework/Versions/1.0"
    fallback_libraries="$gstreamer/lib:$frameworks/wine-libs"
else
    template="$runtime/Template-1.0.26.app/Contents"
    frameworks="$template/Frameworks"
    dxmt="$template/SharedSupport/renderer/dxmt/wine"
    gstreamer="$frameworks/GStreamer.framework/Versions/1.0"
    fallback_libraries="$frameworks:$gstreamer/lib"
fi

export WINEPREFIX="$runtime/prefix"
export DYLD_FALLBACK_LIBRARY_PATH="$fallback_libraries:/usr/lib"
export GST_PLUGIN_SYSTEM_PATH_1_0="$gstreamer/lib/gstreamer-1.0"
export GST_PLUGIN_SCANNER="$gstreamer/libexec/gstreamer-1.0/gst-plugin-scanner"
export GST_REGISTRY="$runtime/gstreamer-registry.bin"
export WINEDLLPATH_DXMT="$dxmt"
export WINEDEBUG=${WINEDEBUG:--all}

wine_bin="$runtime/engine-10/wswine.bundle/bin"
case ${1:-} in
    --stop-wineserver) exec "$wine_bin/wineserver" -k2 ;;
    --force-stop-wineserver) exec "$wine_bin/wineserver" -k9 ;;
    *) exec "$wine_bin/wine" "$@" ;;
esac
