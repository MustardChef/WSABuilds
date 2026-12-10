@echo off
:: Opens Downloads filtered to .apk files and installs the chosen app(s) into WSA.
:: You can also drag .apk files onto this file.
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0Install-APK.ps1" %*
