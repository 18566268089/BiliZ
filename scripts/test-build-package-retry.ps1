$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'build-packages.ps1')
$fixture = Join-Path (Split-Path -Parent $PSScriptRoot) ('.tools\build-retry-tests\' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixture -Force | Out-Null
$cli = Join-Path $fixture 'android.exe'
Set-Content -LiteralPath $cli -Value 'fixture, never executed'
function Add-FixturePackage {
    param([hashtable]$Package)
    foreach ($probe in $Package.Probes) {
        $file = Join-Path $fixture $probe
        New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force | Out-Null
        Set-Content -LiteralPath $file -Value 'fixture, never executed'
    }
}
$plan = @(Get-BuildPackagePlan)
foreach ($package in $plan | Where-Object Id -ne 'ndk/28.2.13676358') { Add-FixturePackage $package }
$calls = New-Object 'System.Collections.Generic.List[object]'
function Invoke-Checked {
    param([string]$File, [string[]]$Arguments)
    $calls.Add($Arguments)
    if ($calls.Count -eq 1) { throw 'Simulated download connection closed' }
    Add-FixturePackage $plan[3]
}
Install-BuildPackages -SdkRoot $fixture -AndroidCli $cli -SdkManager 'unused' -RetryDelaySeconds 0
if ($calls.Count -ne 2) { throw 'Expected exactly one retry.' }
foreach ($arguments in $calls) {
    if ($arguments[-1] -ne 'ndk/28.2.13676358' -or $arguments.Count -ne 4) { throw 'Installed packages were unnecessarily requested again.' }
}
Write-Host 'PASS: transient NDK failure is retried; installed SDK packages are skipped'
$calls.Clear()
Install-BuildPackages -SdkRoot $fixture -AndroidCli $cli -SdkManager 'unused' -RetryDelaySeconds 0
if ($calls.Count -ne 0) { throw 'A complete SDK should not trigger any installer call.' }
Write-Host 'PASS: complete SDK causes no downloads'
$failedCalls = New-Object 'System.Collections.Generic.List[object]'
function Invoke-Checked {
    param([string]$File, [string[]]$Arguments)
    $failedCalls.Add($Arguments)
    throw 'Simulated permanent network failure'
}
$caught = $false
try { Install-BuildPackages -SdkRoot (Join-Path $fixture 'empty') -AndroidCli $cli -SdkManager 'unused' -Attempts 2 -RetryDelaySeconds 0 }
catch { if ($_.Exception.Message -notmatch 'after 2 attempts') { throw }; $caught = $true }
if (-not $caught -or $failedCalls.Count -ne 2) { throw 'Retry limit was not enforced.' }
Write-Host 'PASS: retry limit is enforced and failure stops later package installation'
