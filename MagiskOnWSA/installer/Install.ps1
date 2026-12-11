# This file is part of MagiskOnWSALocal.
#
# MagiskOnWSALocal is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as
# published by the Free Software Foundation, either version 3 of the
# License, or (at your option) any later version.
#
# MagiskOnWSALocal is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with MagiskOnWSALocal.  If not, see <https://www.gnu.org/licenses/>.
#
# Copyright (C) 2024 LSPosed Contributors
#

$Host.UI.RawUI.WindowTitle = "Installing MagiskOnWSA...."
function Test-Administrator {
    [OutputType([bool])]
    param()
    process {
        [Security.Principal.WindowsPrincipal]$user = [Security.Principal.WindowsIdentity]::GetCurrent();
        return $user.IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator);
    }
}

function Get-InstalledDependencyVersion {
    param (
        [string]$Name,
        [string]$ProcessorArchitecture
    )
    PROCESS {
        If ($null -Ne $ProcessorArchitecture) {
            return Get-AppxPackage -Name $Name | ForEach-Object { if ($_.Architecture -Eq $ProcessorArchitecture) { $_ } } | Sort-Object -Property Version | Select-Object -ExpandProperty Version -Last 1;
        }
    }
}

Function Check-Windows11 {
    RETURN (Get-ComputerInfo | Select-Object -expand OsName) -match 11
}

Function Test-CommandExist {
    Param ($Command)
    $OldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'stop'
    try { if (Get-Command $Command) { RETURN $true } }
    Catch { RETURN $false }
    Finally { $ErrorActionPreference = $OldPreference }
} #end function Test-CommandExist

Function Finish {
    Clear-Host
    Start-Process "wsa://com.topjohnwu.magisk"
    Start-Process "wsa://com.android.vending"
}

# ---------------------------------------------------------------------------
# WSABuilds: pre-flight checks, error help, resume after restart and log file
#
# What it does:
#   - Before anything is installed, checks the requirements listed in the
#     README (Windows build, CPU architecture, NTFS drive, free space, RAM,
#     virtualization, Windows features, admin account). Anything the script
#     can fix itself is offered with "Press y to ...". Anything it cannot fix
#     points to the matching Fix Guide.
#   - If Add-AppxPackage fails, matches the 0x80073xxx error code against the
#     Fix Guides and offers to open the right one.
#   - When a restart is needed, registers Run.bat in RunOnce so the installer
#     starts again by itself after the user signs back in.
#   - Saves everything shown in this window to Install.log, so it can be
#     attached to a bug report.
#
# Why:
#   Most install problems people report are already covered by a Fix Guide
#   (old Windows build, exFAT drive, features turned off, wrong package...).
#   Catching them before Add-AppxPackage runs saves users from reading raw
#   HRESULTs and from opening issues for known problems.
# ---------------------------------------------------------------------------

$FixGuides = "https://github.com/MustardChef/WSABuilds/blob/master/Documentation/Fix%20Guides"

# Error code -> Fix Guide (path under Documentation/Fix Guides)
$KnownErrors = [ordered]@{
    "0x80073B17" = "Pre-Install Issues/NamedResource Not Found - Fix Error 0x80073B17.md"
    "0x80073CF0" = "Pre-Install Issues/Fix Error 0x80073CF0.md"
    "0x80073CF6" = "Pre-Install Issues/Fix Error 0x80073CF6.md"
    "0x80073CF9" = "Pre-Install Issues/Fix Error 0x80073CF9.md"
    "0x80073CFB" = "Pre-Install Issues/Fix Error 0x80073CFB.md"
    "0x80073CFD" = "Pre-Install Issues/Fix Error 0x80073CFD.md"
    "0x80073D10" = "Pre-Install Issues/Fix Error 0x80073D10.md"
    "0x80073D28" = "Pre-Install Issues/Fix Error 0x80073D28.md"
}

Function Get-FixGuideUrl {
    Param ([string]$Guide)
    RETURN "$FixGuides/$($Guide -Replace ' ', '%20')"
}

Function Read-YesKey {
    Param ([string]$Message)
    Write-Warning $Message
    $Key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    RETURN ("y" -Eq $Key.Character)
}

Function Exit-Installer {
    Param ([int]$Code)
    Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
    exit $Code
}

Function Get-WindowsBuild {
    # Get-ComputerInfo and [Environment]::OSVersion do not include the update
    # revision (UBR), which the README's minimum builds need
    $CurrentVersion = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
    RETURN [Version]"10.0.$($CurrentVersion.CurrentBuild).$($CurrentVersion.UBR)"
}

Function Get-CpuArchitecture {
    # Win32_Processor reports the real CPU, even from an emulated x64 PowerShell on arm64
    Switch ((Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1).Architecture) {
        9 { RETURN "x64" }
        12 { RETURN "arm64" }
        Default { RETURN "unsupported" }
    }
}

Function Get-MissingFeatures {
    # README "Windows Features Needed": Virtual Machine Platform and Windows Hypervisor Platform
    RETURN @("VirtualMachinePlatform", "HypervisorPlatform") | Where-Object {
        $(Get-WindowsOptionalFeature -Online -FeatureName $_).State -Ne "Enabled"
    }
}

Function Request-Restart {
    Param ([string]$Reason)
    If (Read-YesKey "$Reason`r`nPress y to restart now (the installer will start again after you sign in) or press any key to exit") {
        # RunOnce runs Run.bat once at the next sign-in, then Windows removes the entry
        Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce" -Name "WSABuildsInstaller" -Value "`"$PSScriptRoot\Run.bat`""
        Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
        # Pressing y above is the confirmation, so no second -Confirm prompt here.
        # A second prompt that the user declines would leave the RunOnce entry behind.
        Restart-Computer
    }
    Exit-Installer 1
}

Function Test-Prerequisites {
    Param ([string]$PackageArchitecture)
    $ComputerSystem = Get-CimInstance -ClassName Win32_ComputerSystem

    # Windows build (README "Windows Build Number")
    $Build = Get-WindowsBuild
    Write-Output "Windows build: $Build, CPU: $(Get-CpuArchitecture), package: $PackageArchitecture"
    If ($Build -Lt [Version]"10.0.19041.264") {
        If (Read-YesKey "Windows $Build is too old to run WSA (Error 0x80073CFD). Update Windows and run the installer again.`r`n$(Get-FixGuideUrl $KnownErrors["0x80073CFD"])`r`nPress y to open Windows Update or press any key to exit") {
            Start-Process "ms-settings:windowsupdate"
        }
        Exit-Installer 1
    }
    ElseIf ((($Build.Build -Lt 22000) -And ($Build -Lt [Version]"10.0.19045.2311")) -Or (($Build.Build -Ge 22000) -And ($Build -Lt [Version]"10.0.22000.526"))) {
        Write-Warning "Windows $Build is older than the build WSA is tested on (Windows 10 19045.2311 / Windows 11 22000.526). WSA may still work, but updating Windows is recommended."
    }

    # CPU architecture (Error 0x80073D10)
    $CpuArchitecture = Get-CpuArchitecture
    If ($CpuArchitecture -Ne $PackageArchitecture) {
        Write-Warning "This is the $PackageArchitecture build of WSA, but this PC has a $CpuArchitecture CPU (Error 0x80073D10). Download the $CpuArchitecture build instead.`r`n$(Get-FixGuideUrl $KnownErrors["0x80073D10"])`r`nPress any key to exit"
        $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        Exit-Installer 1
    }

    # NTFS drive (README "Partition"). Cannot be fixed here: the folder has to be moved.
    $DriveRoot = [IO.Path]::GetPathRoot($PSScriptRoot)
    If ($DriveRoot -Match "^[A-Za-z]:\\$") {
        $FileSystem = (Get-Volume -DriveLetter $DriveRoot[0] -ErrorAction SilentlyContinue).FileSystem
        If (($null -Ne $FileSystem) -And ($FileSystem -Ne "NTFS")) {
            Write-Warning "WSA can only be installed from an NTFS drive, but $DriveRoot is $FileSystem.`r`nMove this folder to an NTFS drive (for example C:\WSA) and run Run.bat again.`r`nPress any key to exit"
            $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
            Exit-Installer 1
        }
    }

    # Free space and RAM (README "Storage" and "RAM"). Warnings only.
    $SystemDrive = Get-PSDrive -Name $env:SystemDrive.TrimEnd(":")
    If ($SystemDrive.Free -Lt 10GB) {
        Write-Warning "Only $([Math]::Round($SystemDrive.Free / 1GB, 1)) GB is free on $env:SystemDrive. WSA needs at least 10 GB free on the system drive."
    }
    If ($ComputerSystem.TotalPhysicalMemory -Lt 7GB) {
        Write-Warning "This PC has $([Math]::Round($ComputerSystem.TotalPhysicalMemory / 1GB, 1)) GB of RAM. WSA needs at least 8 GB to run well."
    }

    # Installing from a standard account with another account's admin password (Error 0x80073D28, issue #827)
    $SignedInUser = $ComputerSystem.UserName
    $InstallingUser = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    If (($null -Ne $SignedInUser) -And ($SignedInUser -Ne $InstallingUser)) {
        If (-Not (Read-YesKey "The installer is running as $InstallingUser, but $SignedInUser is signed in. WSA will then be installed for $InstallingUser only, or fail with Error 0x80073D28.`r`n$(Get-FixGuideUrl $KnownErrors["0x80073D28"])`r`nPress y to continue anyway or press any key to exit")) {
            Exit-Installer 1
        }
    }

    # Virtualization in BIOS/UEFI. Only meaningful while no hypervisor is running,
    # because Windows reports it as off once its own hypervisor has started.
    If (-Not $ComputerSystem.HypervisorPresent) {
        If ((Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1).VirtualizationFirmwareEnabled -Eq $false) {
            If (-Not (Read-YesKey "Virtualization is turned off in the BIOS/UEFI. Windows cannot turn it on, it has to be enabled in the BIOS/UEFI settings:`r`nhttps://support.microsoft.com/en-us/windows/enable-virtualization-on-windows-c5578302-6e43-4b4b-a449-8ced115f58e1`r`nPress y to continue anyway or press any key to exit")) {
                Exit-Installer 1
            }
        }
    }

    # Windows features (README "Windows Features Needed"). These can be fixed here.
    # Virtual Machine Platform is required. Windows Hypervisor Platform is recommended,
    # but WSA can run without it, so skipping it does not stop the install.
    $MissingFeatures = Get-MissingFeatures
    If ($MissingFeatures) {
        If (Read-YesKey "These Windows features are needed by WSA but are not enabled: $($MissingFeatures -Join ', ')`r`nPress y to enable them or press any key to skip") {
            $MissingFeatures | ForEach-Object {
                Write-Output "Enabling $_...."
                $null = Enable-WindowsOptionalFeature -Online -NoRestart -FeatureName $_ -WarningAction SilentlyContinue
            }
            Request-Restart "Need restart to enable $($MissingFeatures -Join ', ')"
        }
        ElseIf ($MissingFeatures -Contains "VirtualMachinePlatform") {
            Write-Warning "WSA cannot run without Virtual Machine Platform.`r`nPress any key to exit"
            $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
            Exit-Installer 1
        }
    }
}

Function Show-FixGuide {
    Param ($InstallError)
    $ErrorText = $InstallError | Out-String
    ForEach ($Code in $KnownErrors.Keys) {
        If ($ErrorText -Match $Code) {
            $Url = Get-FixGuideUrl $KnownErrors[$Code]
            If (Read-YesKey "Installation failed with Error $Code. There is a Fix Guide for this error:`r`n$Url`r`nPress y to open it or press any key to continue") {
                Start-Process $Url
            }
            RETURN
        }
    }
    Write-Warning "Installation failed with an error that has no Fix Guide yet.`r`nPlease open an issue and attach the log file: $PSScriptRoot\Install.log`r`n$FixGuides/Troubleshooting.md"
}

If ((Check-Windows11) -And (Test-CommandExist 'pwsh.exe')) {
    $pwsh = "pwsh.exe"
} Else {
    $pwsh = "powershell.exe"
}

If (-Not (Test-Administrator)) {
    Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy Bypass -Force
    $Proc = Start-Process -PassThru -Verb RunAs $pwsh -Args "-ExecutionPolicy Bypass -Command Set-Location '$PSScriptRoot'; &'$PSCommandPath' EVAL"
    If ($null -Ne $Proc) {
        $Proc.WaitForExit()
    }
    If ($null -Eq $Proc -Or $Proc.ExitCode -Ne 0) {
        Write-Warning "Failed to launch start as Administrator`r`nPress any key to exit"
        $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown');
    }
    exit
}
ElseIf (($args.Count -Eq 1) -And ($args[0] -Eq "EVAL")) {
    Start-Process $pwsh -NoNewWindow -Args "-ExecutionPolicy Bypass -Command Set-Location '$PSScriptRoot'; &'$PSCommandPath'"
    exit
}

# Save everything shown in this window to Install.log, for bug reports
Start-Transcript -Path "$PSScriptRoot\Install.log" -Append | Out-Null

$FileList = Get-Content -Path .\filelist.txt
If (((Test-Path -Path $FileList) -Eq $false).Count) {
    Write-Error "Some files are missing in the folder. Please try to build again. Press any key to exit"
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    exit 1
}

If (((Test-Path -Path "MakePri.ps1") -And (Test-Path -Path "makepri.exe")) -Eq $true) {
    $ProcMakePri = Start-Process $pwsh -PassThru -NoNewWindow -Args "-ExecutionPolicy Bypass -File MakePri.ps1" -WorkingDirectory $PSScriptRoot
    $null = $ProcMakePri.Handle
    $ProcMakePri.WaitForExit()
    If ($ProcMakePri.ExitCode -Ne 0) {
        Write-Warning "Failed to merge resources, WSA Seetings will always be in English`r`nPress any key to continue"
        $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    }
    $Host.UI.RawUI.WindowTitle = "Installing MagiskOnWSA...."
}

reg add "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" /t REG_DWORD /f /v "AllowDevelopmentWithoutDevLicense" /d "1"

# When using PowerShell which is installed with MSIX
# Get-WindowsOptionalFeature and Enable-WindowsOptionalFeature will fail
# See https://github.com/PowerShell/PowerShell/issues/13866
if ($PSHOME.contains("8wekyb3d8bbwe")) {
    Import-Module DISM -UseWindowsPowerShell
}

[xml]$Xml = Get-Content ".\AppxManifest.xml";
$Name = $Xml.Package.Identity.Name;
Write-Output "Installing $Name version: $($Xml.Package.Identity.Version)"
$ProcessorArchitecture = $Xml.Package.Identity.ProcessorArchitecture;

Test-Prerequisites -PackageArchitecture $ProcessorArchitecture

$Dependencies = $Xml.Package.Dependencies.PackageDependency;
$Dependencies | ForEach-Object {
    $InstalledVersion = Get-InstalledDependencyVersion -Name $_.Name -ProcessorArchitecture $ProcessorArchitecture;
    If ( $InstalledVersion -Lt $_.MinVersion ) {
        If ($env:WT_SESSION) {
            $env:WT_SESSION = $null
            Write-Output "Dependency should be installed but Windows Terminal is in use. Restarting to conhost.exe"
            Start-Process conhost.exe -Args "powershell.exe -ExecutionPolicy Bypass -Command Set-Location '$PSScriptRoot'; &'$PSCommandPath'"
            exit 1
        }
        Write-Output "Dependency package $($_.Name) $ProcessorArchitecture required minimum version: $($_.MinVersion). Installing...."
        Add-AppxPackage -ForceApplicationShutdown -ForceUpdateFromAnyVersion -Path "$($_.Name)_$ProcessorArchitecture.appx"
    }
    Else {
        Write-Output "Dependency package $($_.Name) $ProcessorArchitecture current version: $InstalledVersion. Nothing to do."
    }
}

$Installed = $null
$Installed = Get-AppxPackage -Name $Name

If (($null -Ne $Installed) -And (-Not ($Installed.IsDevelopmentMode))) {
    Write-Warning "There is already one installed WSA. Please uninstall it first.`r`nPress y to uninstall existing WSA or press any key to exit"
    $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    If ("y" -Eq $key.Character) {
        Clear-Host
        Remove-AppxPackage -Package $Installed.PackageFullName
    }
    Else {
        exit 1
    }
}

If (Test-CommandExist WsaClient) {
    Write-Output "Shutting down WSA...."
    Start-Process WsaClient -Wait -Args "/shutdown"
}
Stop-Process -Name "WsaClient" -ErrorAction SilentlyContinue
Write-Output "Installing MagiskOnWSA...."
Add-AppxPackage -ForceApplicationShutdown -ForceUpdateFromAnyVersion -Register .\AppxManifest.xml -ErrorVariable InstallError
If ($?) {
    Finish
}
ElseIf ($null -Ne $Installed) {
    Write-Error "Failed to update.`r`nPress any key to uninstall existing installation while preserving user data.`r`nTake in mind that this will remove the Android apps' icon from the start menu.`r`nIf you want to cancel, close this window now."
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    Clear-Host
    Remove-AppxPackage -PreserveApplicationData -Package $Installed.PackageFullName
    Add-AppxPackage -ForceApplicationShutdown -ForceUpdateFromAnyVersion -Register .\AppxManifest.xml -ErrorVariable InstallError
    If ($?) {
        Finish
    }
    Else {
        Show-FixGuide $InstallError
    }
}
Else {
    Show-FixGuide $InstallError
}
Write-Output "All Done!`r`nPress any key to exit"
$null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
