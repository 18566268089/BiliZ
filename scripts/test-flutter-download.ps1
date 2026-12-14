# Exercise the real setup script with mocked network calls. No SDK download or installation.
$ErrorActionPreference = 'Stop'
$setup = Join-Path $PSScriptRoot 'setup-android.ps1'
$savedStorage = $env:FLUTTER_STORAGE_BASE_URL
try {
    foreach ($origin in @('https://storage.googleapis.com', 'https://storage.flutter-io.cn')) {
        & {
            $env:FLUTTER_STORAGE_BASE_URL = $origin
            $calls = @{ Manifest = $false; Archive = $false }
            function Invoke-RestMethod {
                param([string]$Uri, [int]$TimeoutSec)
                if ($Uri -ne "$origin/flutter_infra_release/releases/releases_windows.json") { throw "Wrong manifest URL: $Uri" }
                $calls.Manifest = $true
                return [pscustomobject]@{
                    current_release = [pscustomobject]@{ stable = 'fixture-stable-hash' }
                    releases = @([pscustomobject]@{
                        hash = 'fixture-stable-hash'; version = '3.50.0'
                        archive = 'stable/windows/flutter_windows_3.50.0-stable.zip'; sha256 = ('a' * 64)
                    })
                }
            }
            function Invoke-WebRequest {
                param([string]$Uri, [string]$OutFile, [switch]$UseBasicParsing)
                if ($Uri -ne "$origin/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.0-stable.zip") { throw "Wrong archive URL: $Uri" }
                if (-not $UseBasicParsing) { throw 'Windows PowerShell basic parsing flag missing.' }
                $calls.Archive = $true
                throw 'DOWNLOAD_TEST_STOP'
            }
            try { & $setup; throw 'Expected mocked download stop.' }
            catch { if ($_.Exception.Message -ne 'DOWNLOAD_TEST_STOP') { throw } }
            if (-not $calls.Manifest -or -not $calls.Archive) { throw 'Download path was not exercised. Run this test before installing Flutter.' }
            Write-Host "PASS: manifest and archive URLs for $origin"
        }
    }
} finally {
    $env:FLUTTER_STORAGE_BASE_URL = $savedStorage
}
