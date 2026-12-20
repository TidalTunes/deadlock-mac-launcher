# Windows Steam for Mac

Run Valve’s Windows Steam client on an Apple silicon Mac and play compatible Windows games from your Steam Library. The project started with Deadlock, which still has a direct-launch shortcut.

## Install

You’ll need a Mac with an Apple chip, macOS 15 or later, a Steam account, and room for the games you want to install.

1. Download [Windows-Steam-Installer.zip](https://github.com/TidalTunes/windows-steam-for-mac/releases/latest/download/Windows-Steam-Installer.zip) and open it in Downloads.
2. Double-click **Windows Steam Installer**. If macOS asks to install Rosetta, follow the Apple prompt.
3. Click **Install or Repair**. When setup finishes, click **Open Windows Steam**, then sign in and install a game from your Library.

macOS may ask for one-time approval on the first launch. If it blocks the installer, dismiss the alert, then go to **System Settings → Privacy & Security → Open Anyway**. Approve the installer you downloaded from this release. [Apple’s guide to opening downloaded apps](https://support.apple.com/en-us/102445)

Steam may update before the sign-in screen appears. Next time, open **Windows Steam** from Spotlight. Search for **Deadlock** to open it directly after Steam installs the game.

After you exit your game, click **X** on the Windows Steam window or choose **Steam → Exit**. The launcher gives Steam time to sync and stops Wine if it lingers. Minimizing Steam keeps it open.

## Repair or update

Close Windows Steam, open the latest **Windows Steam Installer**, and click **Install or Repair**. Setup reuses your existing Steam library and repairs missing components. It keeps backups of the app and runtime files it replaces. If setup says another app has the same name, move that app aside in Finder and try again.

## Compatibility and logs

Sikarugir Wine runs Windows software under Rosetta, and DXMT translates Direct3D 10 and 11 to Metal. Compatibility varies by game. Deadlock was verified on an Apple M4 Pro running macOS 15.6. [Sikarugir](https://github.com/Sikarugir-App/Sikarugir) · [DXMT](https://github.com/3Shain/dxmt)

The installer verifies its release archive and downloads specific versions of Wine, DXMT, GStreamer, and the Windows Steam installer from their upstream sources. Both apps use the Steam installation in `~/Library/Application Support/Deadlock Launcher`. Look there for `install.log` if setup fails or `launcher.log` if Steam fails to open. [Qabrix Deadlock project](https://github.com/Qabrix/deadlock-mac)

## Build from source

On Apple silicon with the Xcode Command Line Tools installed, run `./launcher/build.sh` from the repository root. The source build uses the same local runtime as the release. To create the installer ZIP and the command-line release assets, run `./launcher/package-release.sh v1.2.0 /path/to/output`. For a notarized release, set `WINDOWS_STEAM_SIGN_IDENTITY` to a Developer ID Application identity and `WINDOWS_STEAM_NOTARY_PROFILE` to a configured `notarytool` profile before packaging.
