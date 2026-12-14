$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'android-packages.ps1')
$testRoot = Join-Path (Split-Path -Parent $PSScriptRoot) '.tools\sdk package tests'
$fixture = Join-Path $testRoot ([guid]::NewGuid().ToString('N'))
$sdk = Join-Path $fixture 'sdk'
$fakeCli = Join-Path $fixture 'android.exe'
$legacyCli = Join-Path $fixture 'sdkmanager.bat'
New-Item -ItemType Directory -Path $fixture -Force | Out-Null
Set-Content -LiteralPath $fakeCli -Value 'test fixture only'
$payload = @('platform-tools\adb.exe', 'emulator\emulator.exe', 'platforms\android-36\android.jar', 'build-tools\36.0.0\aapt2.exe', 'system-images\android-35\google_apis\x86_64\system.img', 'system-images\android-35\google_apis\x86_64\package.xml')
foreach ($path in $payload) {
    $file = Join-Path $sdk $path
    New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force | Out-Null
    Set-Content -LiteralPath $file -Value 'test fixture only'
}
$calls = New-Object 'System.Collections.Generic.List[object]'
function Invoke-Checked {
    param([string]$File, [string[]]$Arguments = @())
    $calls.Add([pscustomobject]@{ File = $File; Arguments = $Arguments })
}
Install-AndroidPackages -SdkRoot $sdk -AndroidCli $fakeCli -SdkManager $legacyCli
$expected = @("--sdk=$sdk", 'sdk', 'install', 'platform-tools', 'emulator', 'platforms/android-36', 'build-tools/36.0.0', 'system-images/android-35/google_apis/x86_64')
if ($calls.Count -ne 1 -or ($calls[0].Arguments -join '|') -ne ($expected -join '|')) { throw 'Modern Android CLI received incorrect arguments.' }
Write-Host 'PASS: modern Android CLI gets intact slash-delimited SDK paths'
$calls.Clear()
Install-AndroidPackages -SdkRoot $sdk -AndroidCli (Join-Path $fixture 'missing.exe') -SdkManager $legacyCli
if ($calls.Count -ne 2 -or '--licenses' -notin $calls[0].Arguments -or 'system-images;android-35;google_apis;x86_64' -notin $calls[1].Arguments) { throw 'Legacy SDK fallback received incorrect arguments.' }
Write-Host 'PASS: legacy SDK fallback preserves full system image ID'
$blocked = $false
try { Install-AndroidPackages -SdkRoot (Join-Path $fixture 'empty-sdk') -AndroidCli $fakeCli -SdkManager $legacyCli }
catch {
    if ($_.Exception.Message -notmatch 'installation incomplete') { throw }
    $blocked = $true
}
if (-not $blocked) { throw 'Missing SDK payload was not rejected.' }
Write-Host 'PASS: missing SDK packages stop setup even if the installer reports success'
