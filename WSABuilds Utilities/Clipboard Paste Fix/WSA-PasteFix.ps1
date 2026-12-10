# WSA-PasteFix.ps1
# Runs in the background and makes Ctrl+V paste the Windows clipboard into
# Android apps (Roblox and other apps that ignore Ctrl+V). See README.md.
# Needs: adb (winget install Google.PlatformTools) and WSA Developer mode on.

$ErrorActionPreference = 'Stop'

# Only one copy at a time
$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\WsaPasteFix', [ref]$created)
if (-not $created) { exit 0 }

function Find-Adb {
    $cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($c in @(
        "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Google.PlatformTools_Microsoft.Winget.Source_8wekyb3d8bbwe\platform-tools\adb.exe",
        "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe")) { if (Test-Path $c) { return $c } }
    $f = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter adb.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($f) { return $f.FullName }
    return $null
}

$adb = Find-Adb
if (-not $adb) {
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show("adb was not found.`n`nInstall it with:  winget install Google.PlatformTools", 'WSA Paste Fix', 'OK', 'Error')
    exit 1
}

$logDir = Join-Path $env:LOCALAPPDATA 'WsaPasteFix'
New-Item -ItemType Directory -Force $logDir | Out-Null
$log = Join-Path $logDir 'paste.log'
if ((Test-Path $log) -and (Get-Item $log).Length -gt 1MB) { Remove-Item $log }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -Path (Join-Path $PSScriptRoot 'WsaPasteFix.cs') -ReferencedAssemblies System.Windows.Forms
[WsaPasteFix]::Run($adb, '127.0.0.1:58526', $log)
