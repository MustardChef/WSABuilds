# Adds an "Install Android app" shortcut to your Start menu (no admin needed).
# Remove it any time by deleting the shortcut from:
#   %APPDATA%\Microsoft\Windows\Start Menu\Programs\Install Android app.lnk

$script = Join-Path $PSScriptRoot 'Install-APK.ps1'
$lnkPath = Join-Path ([Environment]::GetFolderPath('Programs')) 'Install Android app.lnk'

$icon = "$env:SystemRoot\System32\shell32.dll,162"
$wsa = Get-AppxPackage -Name MicrosoftCorporationII.WindowsSubsystemForAndroid -ErrorAction SilentlyContinue
if ($wsa -and (Test-Path (Join-Path $wsa.InstallLocation 'WsaSettings.exe'))) {
    $icon = (Join-Path $wsa.InstallLocation 'WsaSettings.exe') + ',0'
}

$shell = New-Object -ComObject WScript.Shell
$lnk = $shell.CreateShortcut($lnkPath)
$lnk.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`""
$lnk.WorkingDirectory = $PSScriptRoot
$lnk.IconLocation = $icon
$lnk.Description = 'Pick an APK from Downloads and install it into Windows Subsystem for Android'
$lnk.Save()
Write-Output "Shortcut created: $lnkPath"
