# WSAApkInstaller
# Version: 0.0.1a
#
#
# This file is part of the WSABuilds project.
#
# WSAApkInstaller is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as
# published by the Free Software Foundation, either version 3 of the
# License, or (at your option) any later version.
#
# WSAApkInstaller is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with WSAApkInstaller.  If not, see <https://www.gnu.org/licenses/>.
#
# Copyright (C) 2026 NotMe2007
#
#
# What it does:
#   Opens the user's Downloads folder showing only .apk files, then installs
#   the chosen APK(s) into Windows Subsystem for Android with adb and shows
#   whether each install worked.
#
# Why:
#   The WSA Settings app has no "Install app" button, and WsaSettings.exe is
#   a closed-source Microsoft binary, so one cannot be added to it. Sideloading
#   otherwise means typing adb commands (see ADB-Sideloading.md). This gives
#   users a one-click way to do the same thing.
#
# Usage:
#   WSAApkInstaller.bat                     Pick APK(s) from Downloads
#   WSAApkInstaller.bat app1.apk app2.apk   Install the given files (drag and drop works)
#   powershell -ExecutionPolicy Bypass -File WSAApkInstaller.ps1 -AddShortcut
#                                           Add "Install Android app" to the Start menu
#
# Requirements:
#   - adb (winget install Google.PlatformTools)
#   - WSA Settings > Advanced settings > Developer mode enabled

param(
    [switch]$AddShortcut,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Apk
)

$Title = 'WSA APK Installer'
$WsaAdb = '127.0.0.1:58526'

Add-Type -AssemblyName System.Windows.Forms
[System.Windows.Forms.Application]::EnableVisualStyles()

Function Show-Message {
    Param ([string]$Text, [string]$Icon = 'Information')
    [void][System.Windows.Forms.MessageBox]::Show($Text, $Title, 'OK', $Icon)
}

# Looks for adb on PATH, then in the usual install locations (winget, Android SDK).
Function Find-Adb {
    $Cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    If ($Cmd) { RETURN $Cmd.Source }
    $Candidates = @(
        "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Google.PlatformTools_Microsoft.Winget.Source_8wekyb3d8bbwe\platform-tools\adb.exe",
        "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
        "$PSScriptRoot\platform-tools\adb.exe"
    )
    ForEach ($C in $Candidates) { If (Test-Path $C) { RETURN $C } }
    $Found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter adb.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    If ($Found) { RETURN $Found.FullName }
    RETURN $null
}

# Uses the real Downloads location, which may be moved (for example into OneDrive).
Function Get-DownloadsFolder {
    Try {
        $Path = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
        If ($Path -And (Test-Path $Path)) { RETURN $Path }
    }
    Catch { }
    RETURN Join-Path $env:USERPROFILE 'Downloads'
}

Function Test-WsaPort {
    Try {
        $Client = New-Object System.Net.Sockets.TcpClient
        $Ok = $Client.ConnectAsync('127.0.0.1', 58526).Wait(1000)
        $Client.Close()
        RETURN $Ok
    }
    Catch { RETURN $false }
}

# -AddShortcut: create a Start menu entry (no admin needed).
If ($AddShortcut) {
    $LnkPath = Join-Path ([Environment]::GetFolderPath('Programs')) 'Install Android app.lnk'
    $Icon = "$env:SystemRoot\System32\shell32.dll,162"
    $Wsa = Get-AppxPackage -Name MicrosoftCorporationII.WindowsSubsystemForAndroid -ErrorAction SilentlyContinue
    If ($Wsa -And (Test-Path (Join-Path $Wsa.InstallLocation 'WsaSettings.exe'))) {
        $Icon = (Join-Path $Wsa.InstallLocation 'WsaSettings.exe') + ',0'
    }
    $Shell = New-Object -ComObject WScript.Shell
    $Lnk = $Shell.CreateShortcut($LnkPath)
    $Lnk.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $Lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
    $Lnk.WorkingDirectory = $PSScriptRoot
    $Lnk.IconLocation = $Icon
    $Lnk.Description = 'Pick an APK from Downloads and install it into Windows Subsystem for Android'
    $Lnk.Save()
    Write-Output "Shortcut created: $LnkPath"
    exit 0
}

# 1. Pick the APK(s) if none were passed in
If (-Not $Apk -Or $Apk.Count -Eq 0) {
    $Dialog = New-Object System.Windows.Forms.OpenFileDialog
    $Dialog.Title = 'Choose Android app(s) to install'
    $Dialog.InitialDirectory = Get-DownloadsFolder
    $Dialog.Filter = 'Android apps (*.apk)|*.apk'
    $Dialog.Multiselect = $true
    If ($Dialog.ShowDialog() -Ne [System.Windows.Forms.DialogResult]::OK) { exit 0 }
    $Apk = $Dialog.FileNames
}

# 2. Find adb
$Adb = Find-Adb
If (-Not $Adb) {
    Show-Message "adb was not found.`n`nInstall it with:  winget install Google.PlatformTools" 'Error'
    exit 1
}

# 3. Start WSA if needed and wait for its adb port (only open when Developer mode is on)
If (-Not (Test-WsaPort)) {
    Start-Process 'wsa://system' -ErrorAction SilentlyContinue
    $Deadline = (Get-Date).AddSeconds(90)
    While (-Not (Test-WsaPort) -And (Get-Date) -Lt $Deadline) { Start-Sleep -Seconds 2 }
}
If (-Not (Test-WsaPort)) {
    Show-Message "Could not reach WSA on $WsaAdb.`n`nOpen WSA Settings > Advanced settings and enable Developer mode, then try again." 'Error'
    exit 1
}

& $Adb connect $WsaAdb | Out-Null
$State = (& $Adb -s $WsaAdb get-state 2>&1) -join ' '
If ($State -NotMatch 'device') {
    Show-Message "WSA has not allowed this PC yet ($State).`n`nLook for the 'Allow USB debugging' popup, tick 'Always allow', click Allow, then try again." 'Warning'
    exit 1
}

# 4. Install each APK (-r so a newer APK updates an installed app)
$Results = ForEach ($File in $Apk) {
    $Name = Split-Path $File -Leaf
    $Out = (& $Adb -s $WsaAdb install -r "$File" 2>&1) -join "`n"
    If ($Out -Match 'Success') { "OK      $Name" }
    Else {
        $Reason = ($Out -split "`n" | Where-Object { $_ -Match 'Failure|error' } | Select-Object -First 1)
        If (-Not $Reason) { $Reason = $Out.Trim() }
        "FAILED  $Name`n        $Reason"
    }
}

$Text = ($Results -join "`n")
If ($Text -Match 'FAILED') { Show-Message $Text 'Warning'; exit 1 }
Show-Message "$Text`n`nThe app is now in your Start menu." 'Information'
