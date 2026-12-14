$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$resolved = Get-Content -LiteralPath (Join-Path $root '.flutter-plugins-dependencies') -Raw -Encoding UTF8 | ConvertFrom-Json
$expectedWebView = [IO.Path]::GetFullPath((Join-Path $root 'third_party\flutter_inappwebview_android')).TrimEnd('\','/')
$issues = @()
foreach ($plugin in $resolved.plugins.android) {
    if ($plugin.native_build -eq $false) { continue }
    $path = [IO.Path]::GetFullPath($plugin.path).TrimEnd('\','/')
    if ($plugin.name -eq 'flutter_inappwebview_android' -and $path -ne $expectedWebView) { $issues += 'WebView path override not active.' }
    $directory = Join-Path $path 'android'
    if (-not (Test-Path -LiteralPath $directory)) { $issues += "$($plugin.name): Android source missing"; continue }
    foreach ($file in Get-ChildItem -LiteralPath $directory -File -Filter 'build.gradle*') {
        $content = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        if ($content -match 'getDefaultProguardFile\s*\(\s*["'']proguard-android\.txt["'']') { $issues += "$($plugin.name): removed default ProGuard file" }
        if ($content -match '(?m)^\s*compileSdk(?:Version)?\s*(?:=\s*)?(\d+)\b') { Write-Host "  $($plugin.name): compileSdk $($Matches[1])" }
        else { Write-Host "  $($plugin.name): compileSdk from Flutter" }
        if ($content -match '(?m)^\s*(?:id\s*\(?\s*["'']|apply\s+plugin:\s*["''])(?:org\.jetbrains\.kotlin\.android|kotlin-android)["'']') { $issues += "$($plugin.name): unconditional legacy Kotlin plugin declaration" }
    }
}
if ($issues.Count) { throw ('Android dependency preflight failed: ' + ($issues -join '; ')) }
Write-Host 'PASS: resolved native plugins checked for known AGP 9 configuration conflicts'
