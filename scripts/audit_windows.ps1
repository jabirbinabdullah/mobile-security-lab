<#
.SYNOPSIS
  Collects the data for docs/audits/windows_11_baseline.md and prints it as Markdown.
  Read-only: changes nothing on the system.

.EXAMPLE
  .\scripts\audit_windows.ps1 | Tee-Object audit_windows_output.md
#>
$ErrorActionPreference = 'SilentlyContinue'

function Get-Version([string]$Cmd, [string[]]$VersionArgs) {
    $c = Get-Command $Cmd -ErrorAction SilentlyContinue
    if (-not $c) { return 'not found' }
    $out = (& $c.Source @VersionArgs 2>&1 | Select-Object -First 1)
    if ($out) { "$out".Trim() } else { $c.Source }
}

$os   = Get-CimInstance Win32_OperatingSystem
$cs   = Get-CimInstance Win32_ComputerSystem
$cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
$disk = Get-PSDrive -Name C

"- **Date:** $(Get-Date -Format 'yyyy-MM-dd')"
"- **Host / Model:** $($cs.Manufacturer) $($cs.Model)"
"- **Operating System:** $($os.Caption) (build $($os.BuildNumber)), $($os.OSArchitecture)"
""
"## 1. Hardware & System Resources"
"| Parameter | Value |"
"| :--- | :--- |"
"| CPU | $($cpu.Name) ($($cpu.NumberOfCores) cores / $($cpu.NumberOfLogicalProcessors) threads) |"
"| RAM | $([math]::Round($cs.TotalPhysicalMemory / 1GB, 1)) GiB total, $([math]::Round($os.FreePhysicalMemory / 1MB, 1)) GiB free |"
"| Disk C: | $([math]::Round(($disk.Used + $disk.Free) / 1GB)) GB total, $([math]::Round($disk.Free / 1GB)) GB free |"
""
"## 2. Virtualization / Hypervisor"
"| Feature | State |"
"| :--- | :--- |"
foreach ($f in 'HypervisorPlatform', 'VirtualMachinePlatform', 'Microsoft-Hyper-V-All') {
    "| $f | $((Get-WindowsOptionalFeature -Online -FeatureName $f).State) |"
}
"| Firmware virtualization | $($cpu.VirtualizationFirmwareEnabled) |"
""
"## 3. Installed Software & Toolchain"
"| Tool | Version / Status |"
"| :--- | :--- |"
"| Java | $(Get-Version 'java' @('-version')) |"
"| Python | $(Get-Version 'python' @('--version')) |"
"| Git | $(Get-Version 'git' @('--version')) |"
"| Node.js | $(Get-Version 'node' @('--version')) |"
"| Docker | $(Get-Version 'docker' @('--version')) |"
"| ADB | $(Get-Version 'adb' @('--version')) |"
"| Apktool | $(Get-Version 'apktool' @('--version')) |"
"| JADX | $(Get-Version 'jadx' @('--version')) |"
"| Ghidra | $(if (Test-Path (Join-Path $HOME 'tools\ghidra\ghidraRun.bat')) { 'installed (~\tools\ghidra)' } else { 'not found' }) |"
$venvPy = Join-Path $HOME '.mobile-lab-venv\Scripts\python.exe'
if (Test-Path $venvPy) {
    foreach ($p in 'frida', 'frida-tools', 'objection', 'mitmproxy') {
        $v = (& $venvPy -m pip show $p 2>$null | Select-String '^Version:' | ForEach-Object { $_.Line -replace 'Version:\s*', '' })
        "| $p (venv) | $(if ($v) { $v } else { 'not found' }) |"
    }
} else {
    "| venv (~\.mobile-lab-venv) | not found |"
}
