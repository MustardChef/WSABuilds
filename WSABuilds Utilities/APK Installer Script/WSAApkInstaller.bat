:: This file is part of the WSABuilds project.
:: Launcher for WSAApkInstaller.ps1 (see that file for details and license).
::
:: Double-click to pick APK(s) from Downloads, or drag .apk files onto it.
::
:: Copyright (C) 2026 NotMe2007
::

@echo off
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0WSAApkInstaller.ps1" %*
