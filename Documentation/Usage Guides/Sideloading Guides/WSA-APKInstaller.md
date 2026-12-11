# WSABuilds &nbsp; &nbsp; <img src="https://img.shields.io/github/downloads/MustardChef/WSABuilds/total?label=Total%20Downloads&style=for-the-badge"/> &nbsp; 

# WSA APK Installer Usage Guide
#### WSA APK Installer is a small script from [WSABuilds Utilities](https://github.com/MustardChef/WSABuilds/tree/master/WSABuilds%20Utilities/APK%20Installer%20Script). It opens your Downloads folder showing only .apk files, installs the ones you pick into WSA, and tells you whether each install worked.
#### It does the same thing as [sideloading with ADB](https://github.com/MustardChef/WSABuilds/blob/master/Documentation/Usage%20Guides/Sideloading%20Guides/ADB-Sideloading.md), without typing any commands.

<br />

## Setup

***Step 1. Install ADB by opening PowerShell and running:***

```powershell
winget install Google.PlatformTools
```

<br />

***Step 2. Open WSA Settings from the start menu, go to Advanced settings and enable Developer mode.***

<br />

***Step 3. Download the [APK Installer Script](https://github.com/MustardChef/WSABuilds/tree/master/WSABuilds%20Utilities/APK%20Installer%20Script) folder and keep it somewhere permanent (for example ``C:\WSA-Tools\APK Installer Script``).***

<br />

***Step 4. (Optional) Add an "Install Android app" entry to your Start menu by opening PowerShell in that folder and running:***

```powershell
powershell -ExecutionPolicy Bypass -File .\WSAApkInstaller.ps1 -AddShortcut
```

<br />

## Installing an APK

***Step 1. Open "Install Android app" from the Start menu, or double-click ``WSAApkInstaller.bat``.***

***Step 2. Your Downloads folder opens, showing only .apk files. Pick one or more and click Open.***

***Step 3. The first time, WSA shows an "Allow USB debugging" popup. Tick "Always allow from this computer" and click Allow.***

***Step 4. A message shows whether each app was installed. Installed apps appear in your Start menu.***

> [!NOTE]
> You can also drag .apk files onto ``WSAApkInstaller.bat``. Picking a newer APK of an app you already have updates it.

> [!NOTE]
> Only .apk files are supported. For XAPK, APKM and APKS files, use [WSA Sideloader](https://github.com/MustardChef/WSABuilds/blob/master/Documentation/Usage%20Guides/Sideloading%20Guides/WSA-Sideloader.md).

<br />

---

## Have futher question or need help?

#### Join the Discord if you have any other questions or need help!

[<img src="https://invidget.switchblade.xyz/2thee7zzHZ" style="width: 400px;"/>](https://discord.gg/2thee7zzHZ)
