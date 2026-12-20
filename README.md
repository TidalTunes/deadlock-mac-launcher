# Windows Steam Launcher for Mac

**Windows Steam.app** opens Valve’s Windows Steam Library so you can install, update, and launch games in Steam. **Deadlock.app** remains a one-click shortcut for Deadlock. Both apps use the same Windows Steam sign-in and library.

Sikarugir Wine runs the Windows software under Rosetta. The template’s bundled DXMT translates Direct3D 10 and 11 to Metal. Game compatibility varies. The runtime was first verified with Deadlock on an Apple M4 Pro running macOS 15.6. [Sikarugir](https://github.com/Sikarugir-App/Sikarugir) · [DXMT](https://github.com/3Shain/dxmt)

## Build the apps

Use the build script on an Apple silicon Mac with macOS 15 or later and the Xcode Command Line Tools.

```sh
./launcher/build.sh
```

The script builds and locally signs both apps in the repository root. Open them there or copy them to `~/Applications`. They share the runtime and Steam installation in `~/Library/Application Support/Deadlock Launcher`.

Open **Windows Steam** to browse your Library. Use **Steam → Exit** in the Windows client to close that session. **Deadlock** opens directly with DirectX 11. After Deadlock exits, the shortcut gives Steam time to sync and closes a session it started when the default Steam library is idle. The cleanup also covers closing Steam’s window or quitting its process after a game. It gives Steam a chance to exit first and stops lingering Wine helpers in that session if needed. Opening **Windows Steam** keeps the shared session open for browsing, games, and downloads.

## Recreate the local runtime

For a fresh setup, use Rosetta, a Steam account, and enough space for your games and their updates. The test installation used about 39 GB for Deadlock alone.

Download these release assets and compare their SHA-256 hashes with `shasum -a 256 <file>` before extracting them.

| Asset | SHA-256 |
| --- | --- |
| [Sikarugir Wine 10.0, revision 8](https://github.com/Sikarugir-App/Engines/releases/download/v1.0/WS12WineSikarugir10.0_8.tar.xz) | `2a6bcf2a3bf13cddf825599b6bc1e3659cbf71e1282c6d77141a92f6ac8d4c68` |
| [Template 1.0.26 with DXMT v0.80-244-g7c8dee1](https://github.com/Sikarugir-App/Template/releases/download/v1.0/Template-1.0.26.tar.xz) | `547ae98121ca80ce1c259eff44c4365d62c915ac47d5453e9480ef1f3f51eb9f` |

Run these commands from the repository root. Set the archive paths and the path to [Valve’s Windows Steam installer](https://cdn.fastly.steamstatic.com/client/installer/SteamSetup.exe) to match where you saved them.

```sh
runtime="$HOME/Library/Application Support/Deadlock Launcher"
mkdir -p "$runtime/engine-10"
tar -xf WS12WineSikarugir10.0_8.tar.xz -C "$runtime/engine-10"
tar -xf Template-1.0.26.tar.xz -C "$runtime" \
  Template-1.0.26.app/Contents/Frameworks \
  Template-1.0.26.app/Contents/SharedSupport/renderer/dxmt

WINEDLLOVERRIDES='mscoree,mshtml=' ./launcher/run-wine.sh wineboot --init
cp SteamSetup.exe "$runtime/prefix/drive_c/SteamSetup.exe"
./launcher/run-wine.sh 'C:\SteamSetup.exe' /S
```

Open `Windows Steam.app`, sign in, then use your Library to install and play a game. For one-click Deadlock play, open `Deadlock.app` once Steam finishes installing it. Launch diagnostics are saved to `launcher.log` in the local runtime directory.

The repository contains the launcher source and build instructions. Steam credentials, game files, and the downloaded runtime live on the Mac. The [Qabrix Deadlock compatibility project](https://github.com/Qabrix/deadlock-mac) informed the setup.
