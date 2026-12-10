# Starts WSA Paste Fix now and adds it to your Windows startup (no admin).
# To remove: run Install-PasteFix.ps1 -Uninstall

param([switch]$Uninstall)

$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'WSA Paste Fix.lnk'
$script = Join-Path $PSScriptRoot 'WSA-PasteFix.ps1'
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$psArgs = "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`""

# Stop a running copy
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*WSA-PasteFix.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

if ($Uninstall) {
    Remove-Item $lnk -ErrorAction SilentlyContinue
    Write-Output 'WSA Paste Fix stopped and removed from startup.'
    exit 0
}

$shell = New-Object -ComObject WScript.Shell
$s = $shell.CreateShortcut($lnk)
$s.TargetPath = $ps
$s.Arguments = $psArgs
$s.WorkingDirectory = $PSScriptRoot
$s.Description = 'Makes Ctrl+V paste into Windows Subsystem for Android apps'
$s.Save()

Start-Process $ps -ArgumentList $psArgs -WindowStyle Hidden
Write-Output "WSA Paste Fix is running and will start with Windows ($lnk)."
