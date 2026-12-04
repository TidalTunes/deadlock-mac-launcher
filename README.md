# Deadlock Mac Launcher

A small macOS app that launches Valve’s Windows build of Deadlock through Steam. Sikarugir Wine runs the game under Rosetta, and the template’s bundled DXMT translates DirectX 11 to Metal. This setup was verified on an Apple M4 Pro running macOS 15.6.

## Build the app

Use the build script on an Apple silicon Mac with macOS 15 or later and the Xcode Command Line Tools.

```sh
./launcher/build.sh
```

The script builds and locally signs `Deadlock.app` in the repository root. Open it there or copy it to `~/Applications`. It uses the Steam installation in `~/Library/Application Support/Deadlock Launcher`. After a game session ends, the launcher gives Steam Cloud a short grace period and asks that Windows Steam client to quit.

## Recreate the local runtime

For a fresh setup, use Rosetta, a Steam account with access to Deadlock, and enough space for the game and its updates. The test installation used about 39 GB for the game alone.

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

Open `Deadlock.app`, sign in to Windows Steam, and install Deadlock. Once Steam finishes, open the app again to play. Launch diagnostics are saved to `launcher.log` in the local runtime directory.

The repository contains the launcher source and build instructions. Steam credentials, game files, and the downloaded runtime live on the Mac. The [Qabrix Deadlock compatibility project](https://github.com/Qabrix/deadlock-mac) informed the setup.
