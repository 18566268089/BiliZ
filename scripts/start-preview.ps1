param([ValidateRange(1024, 65535)][int]$Port = 4178, [switch]$NoBrowser, [switch]$Serve)
$ErrorActionPreference = 'Stop'
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) { throw 'Node.js is required for the preview. Android SDK and Flutter are not required.' }
Write-Host 'Starting mobile UI preview. Uses demo data and test audio only.'
if ($Serve) {
    $server = Join-Path $PSScriptRoot 'preview.mjs'
    if ($NoBrowser) { & $node.Source $server --port $Port }
    else { & $node.Source $server --port $Port --open }
    if ($LASTEXITCODE -ne 0) { throw 'Preview server stopped with an error.' }
} else {
    & $node.Source (Join-Path $PSScriptRoot 'build-preview.mjs')
    if ($LASTEXITCODE -ne 0) { throw 'Preview generation failed.' }
    $page = Join-Path (Split-Path -Parent $PSScriptRoot) 'preview\mobile-preview.html'
    if (-not $NoBrowser) { Start-Process -FilePath $page }
}
