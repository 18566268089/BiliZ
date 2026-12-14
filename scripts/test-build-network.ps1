$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'build-network.ps1')
$plain = ConvertTo-BuildProxy '127.0.0.1:7890'
if ($plain.Host -ne '127.0.0.1' -or $plain.Port -ne 7890) { throw 'Plain HTTP proxy parse failed.' }
$windows = ConvertFrom-WindowsBuildProxy $true 'http=127.0.0.1:7891;https=127.0.0.1:7892;socks=127.0.0.1:7893'
if ($windows.Port -ne 7892) { throw 'Windows HTTPS proxy selection failed.' }
if ($null -ne (ConvertFrom-WindowsBuildProxy $false '127.0.0.1:7890')) { throw 'Disabled Windows proxy should not be used.' }
foreach ($bad in @('socks5://127.0.0.1:7890', 'http://user:password@127.0.0.1:7890', 'http://127.0.0.1:7890/path')) {
    $rejected = $false
    try { ConvertTo-BuildProxy $bad | Out-Null } catch { $rejected = $true }
    if (-not $rejected) { throw 'Invalid proxy was accepted.' }
}
Write-Host 'PASS: HTTP / Windows proxy parsing, disabled proxy and invalid proxy handling'
$saved = @{}
foreach ($key in @('BILIVIDEO_PROXY','HTTP_PROXY','HTTPS_PROXY','NO_PROXY','JAVA_TOOL_OPTIONS')) { $saved[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
try {
    $env:BILIVIDEO_PROXY = 'http://127.0.0.1:7890'
    $env:JAVA_TOOL_OPTIONS = '-Dfile.encoding=UTF-8'
    Enable-BuildNetwork
    foreach ($option in @('-Dfile.encoding=UTF-8','-Dhttps.proxyHost=127.0.0.1','-Dhttps.proxyPort=7890','-Dhttp.nonProxyHosts=localhost|127.*|[::1]')) {
        if (-not $env:JAVA_TOOL_OPTIONS.Contains($option)) { throw "Missing Java proxy option: $option" }
    }
    if (-not $env:NO_PROXY.Contains('127.0.0.1')) { throw 'Loopback was not excluded from proxying.' }
    Write-Host 'PASS: Java options are preserved and loopback traffic bypasses the proxy'
} finally {
    foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key], 'Process') }
}
