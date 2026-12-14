param([string]$Avd = 'BiliVideo_API35', [switch]$List, [switch]$Headless, [int]$Port = 5554, [int]$TimeoutSeconds = 240)
. (Join-Path $PSScriptRoot 'env.ps1')
if (-not (Test-Path -LiteralPath $emulator)) { throw 'Android Emulator not installed. Run setup-android.cmd first.' }
$names = @(& $emulator -list-avds)
if ($LASTEXITCODE -ne 0) { throw 'Could not list Android virtual devices.' }
if ($List) { $names; exit 0 }
if ($Avd -notin $names) { throw "AVD '$Avd' not found. Run setup-android.cmd or start-emulator.cmd -List." }
if ($Avd -notmatch '^[a-zA-Z0-9_-]+$') { throw 'Invalid AVD name.' }
if ($Port -lt 5554 -or $Port -gt 5682 -or $Port % 2 -ne 0) { throw 'Emulator port must be even, between 5554 and 5682.' }
if (-not (Test-Path -LiteralPath $adb)) { throw 'adb is missing. Run setup-android.cmd first.' }
Invoke-Checked $adb @('start-server')
$serial = "emulator-$Port"
$devices = @(& $adb devices)
if ($LASTEXITCODE -ne 0) { throw 'adb devices failed.' }
$existing = $devices | Where-Object { $_ -match "^$serial\s" }
if ($existing) {
    $activeAvd = @(& $adb -s $serial emu avd name)
    if ($LASTEXITCODE -ne 0 -or $Avd -notin $activeAvd) { throw "Port $Port is occupied by another emulator. Use -Port 5556." }
} else {
    New-Item -ItemType Directory -Force -Path (Join-Path $toolsRoot 'logs') | Out-Null
    # The emulator is an interactive debugging tool explicitly requested by the user.
    $emulatorArgs = @('-avd', $Avd, '-port', $Port, '-no-boot-anim')
    $windowStyle = 'Normal'
    if ($Headless) { $emulatorArgs += '-no-window'; $windowStyle = 'Hidden' }
    Start-Process -FilePath $emulator -ArgumentList $emulatorArgs -WindowStyle $windowStyle `
        -RedirectStandardOutput (Join-Path $toolsRoot "logs\emulator-$Port.out.log") `
        -RedirectStandardError (Join-Path $toolsRoot "logs\emulator-$Port.err.log") | Out-Null
}
Write-Host "Waiting for $serial to boot..."
$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
do {
    # Windows PowerShell 5 may turn native stderr into a terminating error
    # before adb can see a newly starting emulator. Keep polling in that case.
    $booted = $false
    try {
        $ready = & $adb -s $serial shell getprop sys.boot_completed 2>$null
        $booted = $LASTEXITCODE -eq 0 -and "$ready".Trim() -eq '1'
    } catch { $booted = $false }
    if ($booted) { Write-Host "Ready: $serial"; exit 0 }
    Start-Sleep -Seconds 2
} while ((Get-Date) -lt $deadline)
throw 'Emulator boot timed out. Check .tools/logs and BIOS virtualization / Windows Hypervisor Platform.'
