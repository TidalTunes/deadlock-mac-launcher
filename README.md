# Windows Steam Launcher for Mac

This started as a way to play Deadlock on a Mac. It now runs Valve’s Windows Steam client through Wine, so you can install and play compatible Windows games from your Steam Library. **Deadlock.app** is still a one-click shortcut for Deadlock.

## Install

You’ll need a Mac with an Apple chip, macOS 15 or later, a Steam account, and room for the games you want to install.

1. Press **Command–Space**, type **Terminal**, and press **Return**.
2. Copy the whole line below into Terminal and press **Return**. If Apple asks to install Rosetta, follow the prompt.

   ```sh
   ( installer="$(/usr/bin/mktemp -t windows-steam)" && trap '/bin/rm -f "$installer"' EXIT && /usr/bin/curl -fsSL --proto '=https' https://github.com/TidalTunes/deadlock-mac-launcher/releases/latest/download/install.sh -o "$installer" && /bin/bash "$installer" )
   ```

3. Give setup a few minutes to download Windows Steam and let it update. When the sign-in window opens, sign in and install a game from your Library. Next time, open **Windows Steam** from Spotlight. Search for **Deadlock** to open it directly after Steam installs the game.

After you exit your game, click **X** on the Windows Steam window or choose **Steam → Exit**. The launcher gives Steam time to sync and stops Wine if it lingers. Minimizing Steam keeps it open.

## Repair or update

Close Windows Steam, then paste the same install command again. Setup reuses your existing Steam library and repairs missing components. It keeps backups of the app and runtime files it replaces. If setup says another app has the same name, move that app aside in Finder and run setup again.

## Compatibility and logs

Sikarugir Wine runs Windows software under Rosetta, and DXMT translates Direct3D 10 and 11 to Metal. Compatibility varies by game. Deadlock was verified on an Apple M4 Pro running macOS 15.6. [Sikarugir](https://github.com/Sikarugir-App/Sikarugir) · [DXMT](https://github.com/3Shain/dxmt)

The installer verifies its release archive and downloads specific versions of Wine, DXMT, GStreamer, and the Windows Steam installer from their upstream sources. Both apps use the Steam installation in `~/Library/Application Support/Deadlock Launcher`. Look there for `install.log` if setup fails or `launcher.log` if Steam fails to open. [Qabrix Deadlock project](https://github.com/Qabrix/deadlock-mac)

## Build from source

On Apple silicon with the Xcode Command Line Tools installed, run `./launcher/build.sh` from the repository root. The source build uses the same local runtime as the release. To create installer assets, run `./launcher/package-release.sh v1.1.0 /path/to/output`.
