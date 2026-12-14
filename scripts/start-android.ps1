param([string]$Device = '', [string]$Avd = 'BiliVideo_API35', [int]$Port = 5554)
. (Join-Path $PSScriptRoot 'env.ps1')
if (-not $flutter) { throw 'Flutter not found. Run setup-android.cmd first.' }
if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'android\gradlew.bat'))) {
    & (Join-Path $PSScriptRoot 'init-project.ps1')
}
if (-not $Device) {
    # Use a separate process because the emulator script has explicit exit codes.
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'start-emulator.ps1') -Avd $Avd -Port $Port
    if ($LASTEXITCODE -ne 0) { throw 'Emulator startup failed.' }
    $Device = "emulator-$Port"
}
Push-Location $projectRoot
try { Invoke-Checked $flutter @('run', '-d', $Device) } finally { Pop-Location }
