. (Join-Path $PSScriptRoot 'env.ps1') -ForBuild
if (-not $flutterRoot) { throw 'Flutter SDK not found.' }
$preload = Join-Path $flutterRoot '.pub-preload-cache'
$marker = Join-Path $env:PUB_CACHE '.bili-flutter-preloaded'
if ((Test-Path -LiteralPath $preload) -and -not (Test-Path -LiteralPath $marker)) {
    $archives = @(Get-ChildItem -LiteralPath $preload -Filter '*.tar.gz' -File)
    $dart = Join-Path $flutterRoot 'bin\cache\dart-sdk\bin\dart.exe'
    Write-Host "Preparing $($archives.Count) bundled Dart packages in the project cache..."
    for ($offset = 0; $offset -lt $archives.Count; $offset += 20) {
        $last = [Math]::Min($offset + 19, $archives.Count - 1)
        $arguments = @('pub', 'cache', 'preload') + @($archives[$offset..$last] | ForEach-Object { $_.FullName })
        Invoke-Checked $dart $arguments
    }
    New-Item -ItemType Directory -Path $env:PUB_CACHE -Force | Out-Null
    Set-Content -LiteralPath $marker -Value $flutterRoot -Encoding UTF8
}
