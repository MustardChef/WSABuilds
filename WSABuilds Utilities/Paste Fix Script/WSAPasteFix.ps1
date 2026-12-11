# WSAPasteFix
# Version: 0.0.1a
#
#
# This file is part of the WSABuilds project.
#
# WSAPasteFix is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as
# published by the Free Software Foundation, either version 3 of the
# License, or (at your option) any later version.
#
# WSAPasteFix is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with WSAPasteFix.  If not, see <https://www.gnu.org/licenses/>.
#
# Copyright (C) 2026 NotMe2007
#
#
# What it does:
#   Runs in the background. When an Android window is in front and the user
#   presses Ctrl+V, it types the Windows clipboard text into the focused
#   Android text field. Ctrl+V everywhere else is left alone.
#
# Why:
#   Some Android apps under WSA (Roblox and other apps built on a native game
#   engine, including script editors inside them) never handle Ctrl+V, so
#   pasting only works through right-click > Paste. The clipboard itself does
#   sync to Android; the app just ignores the key combo. See the guide
#   "Ctrl+V Paste Does Not Work.md" in Fix Guides/Post-Install Issues.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File WSAPasteFix.ps1 -Install
#       Start it now and at every sign-in (Startup folder shortcut, no admin)
#   powershell -ExecutionPolicy Bypass -File WSAPasteFix.ps1 -Uninstall
#       Stop it and remove the startup shortcut
#   powershell -STA -ExecutionPolicy Bypass -File WSAPasteFix.ps1
#       Run it once without installing
#
# Requirements:
#   - adb (winget install Google.PlatformTools)
#   - WSA Settings > Advanced settings > Developer mode enabled, and this PC
#     allowed on the "Allow USB debugging" popup
#
# The keyboard hook and paste logic are in WSAPasteFix.cs, compiled at start
# with Add-Type so there is no build step.

param(
    [switch]$Install,
    [switch]$Uninstall
)

$StartupLnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'WSAPasteFix.lnk'
$PowerShellExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$RunArgs = "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""

Function Stop-RunningCopy {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -Like '*WSAPasteFix.ps1*' -And $_.CommandLine -NotLike '*-Install*' -And $_.CommandLine -NotLike '*-Uninstall*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

If ($Uninstall) {
    Stop-RunningCopy
    Remove-Item $StartupLnk -ErrorAction SilentlyContinue
    Write-Output 'WSAPasteFix stopped and removed from startup.'
    exit 0
}

If ($Install) {
    Stop-RunningCopy
    $Shell = New-Object -ComObject WScript.Shell
    $Lnk = $Shell.CreateShortcut($StartupLnk)
    $Lnk.TargetPath = $PowerShellExe
    $Lnk.Arguments = $RunArgs
    $Lnk.WorkingDirectory = $PSScriptRoot
    $Lnk.Description = 'Makes Ctrl+V paste into Windows Subsystem for Android apps'
    $Lnk.Save()
    Start-Process $PowerShellExe -ArgumentList $RunArgs -WindowStyle Hidden
    Write-Output "WSAPasteFix is running and will start with Windows ($StartupLnk)."
    exit 0
}

# Run mode: only one copy at a time
$Created = $false
$Mutex = New-Object System.Threading.Mutex($true, 'Local\WSAPasteFix', [ref]$Created)
If (-Not $Created) { exit 0 }

Function Find-Adb {
    $Cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    If ($Cmd) { RETURN $Cmd.Source }
    ForEach ($C in @(
        "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Google.PlatformTools_Microsoft.Winget.Source_8wekyb3d8bbwe\platform-tools\adb.exe",
        "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe")) { If (Test-Path $C) { RETURN $C } }
    $Found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter adb.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    If ($Found) { RETURN $Found.FullName }
    RETURN $null
}

Add-Type -AssemblyName System.Windows.Forms

$Adb = Find-Adb
If (-Not $Adb) {
    [void][System.Windows.Forms.MessageBox]::Show("adb was not found.`n`nInstall it with:  winget install Google.PlatformTools", 'WSAPasteFix', 'OK', 'Error')
    exit 1
}

# Log of pastes, for troubleshooting: %LOCALAPPDATA%\WSAPasteFix\paste.log
$LogDir = Join-Path $env:LOCALAPPDATA 'WSAPasteFix'
New-Item -ItemType Directory -Force $LogDir | Out-Null
$Log = Join-Path $LogDir 'paste.log'
If ((Test-Path $Log) -And (Get-Item $Log).Length -Gt 1MB) { Remove-Item $Log }

Add-Type -Path (Join-Path $PSScriptRoot 'WSAPasteFix.cs') -ReferencedAssemblies System.Windows.Forms
[WSAPasteFix]::Run($Adb, '127.0.0.1:58526', $Log)
