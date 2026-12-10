# APK Installer for WSA

A one-click "Install app" for Windows Subsystem for Android. It opens your
Downloads folder showing only `.apk` files, installs the one(s) you pick with
`adb`, and tells you whether it worked.

The WSA Settings app (`WsaSettings.exe`) is Microsoft's closed-source native
binary, so a button cannot be added inside it. This tool sits next to it in
the Start menu instead.

## Setup (once)

1. Install adb: `winget install Google.PlatformTools`
2. In **Windows Subsystem for Android Settings > Advanced settings**, turn on
   **Developer mode**.
3. Run `Add-Shortcut.ps1` to add **Install Android app** to the Start menu:
   `powershell -ExecutionPolicy Bypass -File ".\Add-Shortcut.ps1"`
4. The first time, accept the **Allow USB debugging** popup (tick
   "Always allow").

## Use

- Start menu > **Install Android app**, pick one or more APKs, or
- double-click `Install APK.bat`, or drag `.apk` files onto it.

The tool starts the subsystem if it is not running and waits up to 90 seconds
for it. Apps are installed with `adb install -r`, so picking a newer APK of an
installed app updates it.
