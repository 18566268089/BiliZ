$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$errorsFound = @()
Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' | ForEach-Object {
    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$tokens, [ref]$parseErrors) | Out-Null
    $errorsFound += $parseErrors
}
if ($errorsFound.Count) { $errorsFound | Format-List; throw 'PowerShell syntax errors found.' }
Write-Host 'PASS: PowerShell syntax'
[xml]$manifest = Get-Content -LiteralPath (Join-Path $projectRoot 'platform-config\AndroidManifest.xml') -Raw -Encoding UTF8
[xml]$security = Get-Content -LiteralPath (Join-Path $projectRoot 'platform-config\network_security_config.xml') -Raw -Encoding UTF8
$permissions = @($manifest.manifest.'uses-permission' | ForEach-Object { $_.GetAttribute('name', 'http://schemas.android.com/apk/res/android') })
if ('android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK' -notin $permissions) { throw 'Media playback permission missing.' }
if ($security.'network-security-config'.'base-config'.cleartextTrafficPermitted -ne 'false') { throw 'Global cleartext must be disabled.' }
Write-Host 'PASS: Android XML / media service permission / network policy'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'setup-android.ps1') -Check
if ($LASTEXITCODE -ne 0) { throw 'Environment inspection failed.' }
Write-Host 'Flutter tests and APK build require setup-android.cmd; not run by this check.'
