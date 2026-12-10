# Install-APK.ps1
# Opens your Downloads folder showing only .apk files, then installs the
# chosen APK(s) into Windows Subsystem for Android using adb.
# Usage: run "Install APK.bat", the Start menu shortcut, or
#   powershell -ExecutionPolicy Bypass -File Install-APK.ps1 [path\to\app.apk ...]

param([string[]]$Apk)

Add-Type -AssemblyName System.Windows.Forms
[System.Windows.Forms.Application]::EnableVisualStyles()

$Title = 'Install Android app (WSA)'
$WsaAdb = '127.0.0.1:58526'

function Show-Box([string]$Text, [string]$Icon = 'Information') {
    [void][System.Windows.Forms.MessageBox]::Show($Text, $Title, 'OK', $Icon)
}

function Find-Adb {
    $cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Google.PlatformTools_Microsoft.Winget.Source_8wekyb3d8bbwe\platform-tools\adb.exe",
        "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
        "$PSScriptRoot\platform-tools\adb.exe"
    )
    foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
    $found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter adb.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { return $found.FullName }
    return $null
}

function Get-DownloadsFolder {
    try {
        $p = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
        if ($p -and (Test-Path $p)) { return $p }
    } catch { }
    return Join-Path $env:USERPROFILE 'Downloads'
}

function Test-WsaPort {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $ok = $c.ConnectAsync('127.0.0.1', 58526).Wait(1000)
        $c.Close()
        return $ok
    } catch { return $false }
}

# 1. Pick APK(s)
if (-not $Apk -or $Apk.Count -eq 0) {
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = 'Choose Android app(s) to install'
    $dlg.InitialDirectory = Get-DownloadsFolder
    $dlg.Filter = 'Android apps (*.apk)|*.apk'
    $dlg.Multiselect = $true
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit 0 }
    $Apk = $dlg.FileNames
}

# 2. Find adb
$adb = Find-Adb
if (-not $adb) {
    Show-Box "adb was not found.`n`nInstall it with:  winget install Google.PlatformTools" 'Error'
    exit 1
}

# 3. Make sure the subsystem is running and its debug port is open
if (-not (Test-WsaPort)) {
    Start-Process 'wsa://system' -ErrorAction SilentlyContinue
    $deadline = (Get-Date).AddSeconds(90)
    while (-not (Test-WsaPort) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }
}
if (-not (Test-WsaPort)) {
    Show-Box "Could not reach the subsystem on $WsaAdb.`n`nOpen Windows Subsystem for Android Settings > Advanced settings and turn on Developer mode, then try again." 'Error'
    exit 1
}

& $adb connect $WsaAdb | Out-Null
$state = (& $adb -s $WsaAdb get-state 2>&1) -join ' '
if ($state -notmatch 'device') {
    Show-Box "The subsystem has not allowed this PC yet ($state).`n`nLook for the 'Allow USB debugging' popup, tick 'Always allow', click Allow, then try again." 'Warning'
    exit 1
}

# 4. Install each APK
$results = foreach ($file in $Apk) {
    $name = Split-Path $file -Leaf
    $out = (& $adb -s $WsaAdb install -r "$file" 2>&1) -join "`n"
    if ($out -match 'Success') { "OK      $name" }
    else {
        $reason = ($out -split "`n" | Where-Object { $_ -match 'Failure|error' } | Select-Object -First 1)
        if (-not $reason) { $reason = $out.Trim() }
        "FAILED  $name`n        $reason"
    }
}

$text = ($results -join "`n")
if ($text -match 'FAILED') { Show-Box $text 'Warning'; exit 1 }
Show-Box "$text`n`nThe app is now in your Start menu." 'Information'
