# Windows Steam Launcher for Mac

This started as a way to play Deadlock on a Mac. It now runs Valve’s Windows Steam client through Wine, so you can install and play compatible Windows games from your Steam Library. **Deadlock.app** is still a one-click shortcut for Deadlock.

## Set up

You’ll need an Apple silicon Mac with macOS 15 or later, a Steam account, and space for your games.

1. Install the Xcode Command Line Tools with `xcode-select --install` and Rosetta with `softwareupdate --install-rosetta` if you don’t already have them.
2. Clone this repository and build the apps in Terminal.

   ```sh
   git clone https://github.com/TidalTunes/deadlock-mac-launcher.git
   cd deadlock-mac-launcher
   ./launcher/build.sh
   ```

3. Complete the [one-time runtime setup](#one-time-runtime-setup) below. If you already have a working Deadlock launcher from this project, both apps use that same Windows Steam installation.
4. Open **Windows Steam.app** from the repository folder, sign in, and install or play games from your Steam Library. Open **Deadlock.app** for a direct launch once Deadlock is installed. You can also copy both apps to `~/Applications`.

After you exit your game, click **X** on the Windows Steam window or choose **Steam → Exit**. The launcher gives Steam time to sync and stops Wine if it lingers. Minimizing Steam keeps it open.

## One-time runtime setup

1. Download the two runtime archives and [Valve’s Windows Steam installer](https://cdn.fastly.steamstatic.com/client/installer/SteamSetup.exe) into `~/Downloads`.
2. Run `shasum -a 256 ~/Downloads/WS12WineSikarugir10.0_8.tar.xz ~/Downloads/Template-1.0.26.tar.xz` and compare the output with the hashes below.

   | Download | SHA-256 |
   | --- | --- |
   | [Sikarugir Wine 10.0, revision 8](https://github.com/Sikarugir-App/Engines/releases/download/v1.0/WS12WineSikarugir10.0_8.tar.xz) | `2a6bcf2a3bf13cddf825599b6bc1e3659cbf71e1282c6d77141a92f6ac8d4c68` |
   | [Template 1.0.26 with DXMT v0.80-244-g7c8dee1](https://github.com/Sikarugir-App/Template/releases/download/v1.0/Template-1.0.26.tar.xz) | `547ae98121ca80ce1c259eff44c4365d62c915ac47d5453e9480ef1f3f51eb9f` |
3. Run these commands from the repository folder. Set `downloads` to the folder where you saved the files if you used a different location.

   ```sh
   downloads="$HOME/Downloads"
   runtime="$HOME/Library/Application Support/Deadlock Launcher"
   mkdir -p "$runtime/engine-10"
   tar -xf "$downloads/WS12WineSikarugir10.0_8.tar.xz" -C "$runtime/engine-10"
   tar -xf "$downloads/Template-1.0.26.tar.xz" -C "$runtime" \
     Template-1.0.26.app/Contents/Frameworks \
     Template-1.0.26.app/Contents/SharedSupport/renderer/dxmt

   WINEDLLOVERRIDES='mscoree,mshtml=' ./launcher/run-wine.sh wineboot --init
   cp "$downloads/SteamSetup.exe" "$runtime/prefix/drive_c/SteamSetup.exe"
   ./launcher/run-wine.sh 'C:\SteamSetup.exe' /S
   ```

## Compatibility and logs

Sikarugir Wine runs Windows software under Rosetta, and DXMT translates Direct3D 10 and 11 to Metal. Compatibility varies by game. Deadlock was verified on an Apple M4 Pro running macOS 15.6. [Sikarugir](https://github.com/Sikarugir-App/Sikarugir) · [DXMT](https://github.com/3Shain/dxmt)

Both apps use the Steam installation in `~/Library/Application Support/Deadlock Launcher`. Look there for `launcher.log` if a launch fails. The original setup drew on the [Qabrix Deadlock project](https://github.com/Qabrix/deadlock-mac).
