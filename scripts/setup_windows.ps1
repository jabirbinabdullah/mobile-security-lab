#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Mobile Security Lab setup for Windows 11 (counterpart of setup_linux.sh / install_optional.sh).

.DESCRIPTION
  Installs the core toolchain (JDK 17, Platform Tools, Git, Python, JADX, Apktool, Frida/Objection/mitmproxy).
  Safe to re-run: anything already installed is skipped.

.PARAMETER IncludeOptional
  Also install Ghidra, Docker Desktop (for MobSF) and Burp Suite Community.

.EXAMPLE
  Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
  .\scripts\setup_windows.ps1 -IncludeOptional
#>
[CmdletBinding()]
param([switch]$IncludeOptional)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'   # makes Invoke-WebRequest much faster

$ToolsDir = Join-Path $HOME 'tools'
$VenvPath = Join-Path $HOME '.mobile-lab-venv'
$JadxVersion   = '1.5.0'
$ApktoolVersion = '2.9.3'
$GhidraVersion = '11.1.2_PUBLIC'
$GhidraDate    = '20240709'

function Write-Step($msg) { Write-Host "`n$msg" -ForegroundColor Yellow }
function Write-Ok($msg)   { Write-Host "[ok] $msg" -ForegroundColor Green }

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machine;$user"
}

function Add-UserPath([string]$Dir) {
    $current = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($current -split ';') -notcontains $Dir) {
        [Environment]::SetEnvironmentVariable('Path', "$current;$Dir", 'User')
        Write-Ok "Added to user PATH: $Dir"
    }
}

function Install-WingetPackage([string]$Id) {
    winget list --id $Id -e --accept-source-agreements *> $null
    if ($LASTEXITCODE -eq 0) { Write-Ok "$Id already installed"; return }
    winget install --id $Id -e --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { Write-Warning "winget install $Id exited with code $LASTEXITCODE" }
}

function Save-Download([string]$Url, [string]$OutFile) {
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $OutFile
}

Write-Host '=== Mobile Security Lab Setup (Windows 11) ===' -ForegroundColor Cyan

# 1. Packages via winget -------------------------------------------------------
Write-Step '[1/6] Installing JDK 17, Platform Tools, Git, Python via winget...'
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget not found. Install "App Installer" from the Microsoft Store, then re-run.'
}
foreach ($id in 'EclipseAdoptium.Temurin.17.JDK', 'Google.PlatformTools', 'Git.Git', 'Python.Python.3.12') {
    Install-WingetPackage $id
}
Update-SessionPath

# 2. Python venv ---------------------------------------------------------------
Write-Step '[2/6] Setting up Python virtual environment (Frida, Objection, mitmproxy)...'
if (-not (Test-Path (Join-Path $VenvPath 'Scripts\python.exe'))) {
    if (Get-Command py -ErrorAction SilentlyContinue) { py -3.12 -m venv $VenvPath } else { python -m venv $VenvPath }
}
$VenvPython = Join-Path $VenvPath 'Scripts\python.exe'
& $VenvPython -m pip install --upgrade pip
& $VenvPython -m pip install frida frida-tools objection mitmproxy

# 3. JADX ----------------------------------------------------------------------
Write-Step "[3/6] Installing JADX $JadxVersion..."
New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
$JadxDir = Join-Path $ToolsDir 'jadx'
if (-not (Test-Path (Join-Path $JadxDir 'bin\jadx-gui.bat'))) {
    $zip = Join-Path $env:TEMP 'jadx.zip'
    Save-Download "https://github.com/skylot/jadx/releases/download/v$JadxVersion/jadx-$JadxVersion.zip" $zip
    Expand-Archive -Path $zip -DestinationPath $JadxDir -Force
    Remove-Item $zip
}
Add-UserPath (Join-Path $JadxDir 'bin')
Write-Ok "JADX in $JadxDir"

# 4. Apktool -------------------------------------------------------------------
Write-Step "[4/6] Installing Apktool $ApktoolVersion..."
$ApktoolDir = Join-Path $ToolsDir 'apktool'
New-Item -ItemType Directory -Force -Path $ApktoolDir | Out-Null
if (-not (Test-Path (Join-Path $ApktoolDir 'apktool.jar'))) {
    Save-Download "https://bitbucket.org/iBotPeaches/apktool/downloads/apktool_$ApktoolVersion.jar" (Join-Path $ApktoolDir 'apktool.jar')
}
Set-Content -Path (Join-Path $ApktoolDir 'apktool.cmd') -Encoding Ascii -Value "@echo off`r`njava -jar `"%~dp0apktool.jar`" %*"
Add-UserPath $ApktoolDir
Write-Ok "Apktool in $ApktoolDir"

# 5. Hypervisor features (for Android Studio AVD) -----------------------------
Write-Step '[5/6] Enabling Windows Hypervisor Platform / Virtual Machine Platform...'
$needsReboot = $false
foreach ($feature in 'HypervisorPlatform', 'VirtualMachinePlatform') {
    $state = (Get-WindowsOptionalFeature -Online -FeatureName $feature).State
    if ($state -eq 'Enabled') { Write-Ok "$feature already enabled"; continue }
    $result = Enable-WindowsOptionalFeature -Online -FeatureName $feature -NoRestart
    if ($result.RestartNeeded) { $needsReboot = $true }
}

# 6. Optional components -------------------------------------------------------
if ($IncludeOptional) {
    Write-Step '[6/6] Installing optional components (Ghidra, Docker Desktop, Burp Suite)...'
    $GhidraDir = Join-Path $ToolsDir 'ghidra'
    if (-not (Test-Path (Join-Path $GhidraDir 'ghidraRun.bat'))) {
        $zip = Join-Path $env:TEMP 'ghidra.zip'
        Save-Download "https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_11.1.2_build/ghidra_${GhidraVersion}_${GhidraDate}.zip" $zip
        $tmp = Join-Path $env:TEMP 'ghidra_extract'
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
        Move-Item (Join-Path $tmp "ghidra_$GhidraVersion") $GhidraDir
        Remove-Item $zip, $tmp -Recurse -Force
    }
    Add-UserPath $GhidraDir
    Write-Ok "Ghidra in $GhidraDir (launch with ghidraRun.bat)"

    Install-WingetPackage 'Docker.DockerDesktop'
    Install-WingetPackage 'PortSwigger.BurpSuite.Community'
    Write-Host 'MobSF: after Docker Desktop is running, use:' -ForegroundColor Cyan
    Write-Host '  docker run -it --rm -p 127.0.0.1:8000:8000 opensecurity/mobile-security-framework-mobsf:latest'
} else {
    Write-Step '[6/6] Skipping optional components (re-run with -IncludeOptional to install them).'
}

Write-Host "`nSetup finished." -ForegroundColor Green
Write-Host "Activate the dynamic-analysis venv with:  & `"$VenvPath\Scripts\Activate.ps1`""
Write-Host 'Open a NEW terminal so PATH changes (jadx, apktool, adb, java) take effect.'
if ($needsReboot) { Write-Warning 'A restart is required to finish enabling the hypervisor features.' }
