# Windows Steam for Mac

Run Valve’s Windows Steam client on an Apple silicon Mac and play compatible Windows games from your Steam Library. Deadlock was the original reason for building the launcher.

## Install

You’ll need an Apple silicon Mac running macOS 15 or later, a Steam account, and room for your games. Both options install or repair **Windows Steam.app** and reuse any existing Steam library.

### 1. Terminal

Copy this one line into Terminal and press **Return**. It installs Windows Steam and opens it when setup finishes. If Apple asks to install Rosetta, follow the prompt.

```sh
( installer="$(/usr/bin/mktemp -t windows-steam)" && trap '/bin/rm -f "$installer"' EXIT && /usr/bin/curl -q -fsSL --proto '=https' https://github.com/TidalTunes/windows-steam-for-mac/releases/latest/download/install.sh -o "$installer" && /bin/bash "$installer" )
```

### 2. Double-click installer

This option runs setup in a Mac window.

1. Download [Windows-Steam-Installer.zip](https://github.com/TidalTunes/windows-steam-for-mac/releases/latest/download/Windows-Steam-Installer.zip) and open it in Downloads.
2. Double-click **Windows Steam Installer**. If macOS asks to install Rosetta, follow the Apple prompt.
3. Click **Install or Repair**. When setup finishes, click **Open Windows Steam**.

macOS may ask for one-time approval on the first launch. If it blocks the installer, dismiss the alert, then go to **System Settings → Privacy & Security → Open Anyway**. Approve the installer you downloaded from this release. [Apple’s guide to opening downloaded apps](https://support.apple.com/en-us/102445)

First-time setup downloads several runtime packages. Allow a few gigabytes of free space for setup, plus room for your games. Steam may update before the sign-in screen appears. Next time, open **Windows Steam** from Spotlight.

After you exit your game, click **X** on the Windows Steam window or choose **Steam → Exit**. The launcher gives Steam time to sync and stops Wine if it lingers. Minimizing Steam keeps it open.

## Repair or update

Close Windows Steam, then paste the same Terminal command or choose **Install or Repair** in the latest installer. Setup reuses working components, downloads the ones it needs to repair, and keeps backups of the files it replaces. If setup says another app has the same name, move it aside in Finder and try again.

## Compatibility and logs

Sikarugir Wine runs Windows software under Rosetta, and DXMT translates Direct3D 10 and 11 to Metal. Compatibility varies by game. [Sikarugir](https://github.com/Sikarugir-App/Sikarugir) · [DXMT](https://github.com/3Shain/dxmt)

The installer verifies its release archive and downloads specific versions of Wine, DXMT, GStreamer, and the Windows Steam installer from their upstream sources. The graphical installer’s **Show Log** button opens the current attempt. For launch errors, look for `launcher.log` in `~/Library/Application Support/Deadlock Launcher`, the original data folder that also holds your Steam library.

## Build from source

On Apple silicon with the Xcode Command Line Tools installed, run `./launcher/build.sh` from the repository root. To create the installer ZIP and the command-line release assets, run `./launcher/package-release.sh v1.3.0 /path/to/output` with the version from `launcher/Info.plist`. For a notarized release, set `WINDOWS_STEAM_SIGN_IDENTITY` to a Developer ID Application identity and `WINDOWS_STEAM_NOTARY_PROFILE` to a configured `notarytool` profile before packaging.

Run the offline repair checks with `./tests/runtime-repair.sh`.
