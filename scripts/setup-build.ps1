param([switch]$Check, [ValidateRange(1, 10)][int]$Attempts = 3)
Write-Host '[BiliVideo setup-build r2 - per-package retry]'
Write-Host "Script: $PSCommandPath"
Write-Host "Maximum attempts per missing package: $Attempts"
. (Join-Path $PSScriptRoot 'env.ps1') -ForBuild
. (Join-Path $PSScriptRoot 'build-packages.ps1')
Write-Host '[BiliVideo build tools - no emulator or system images]'
Write-Host "JDK: $javaRoot"
Write-Host "SDK: $sdkRoot"
Write-Host "Flutter: $flutter"
$required = @((Get-BuildPackagePlan) | ForEach-Object { $_.Probes })
$missing = @($required | Where-Object { -not (Test-Path -LiteralPath (Join-Path $sdkRoot $_)) })
if ($Check) {
    if ($missing.Count) { Write-Host ('Missing build packages: ' + ($missing -join ', ')) }
    else { Write-Host 'Required build packages are installed.' }
    exit 0
}
if (-not $flutter) { throw 'Flutter SDK is missing. Set BILIVIDEO_FLUTTER_HOME to the installed Flutter SDK.' }
if ($missing.Count) {
    if (-not (Test-Path -LiteralPath $sdkmanager)) {
        $seeds = @($env:BILIVIDEO_SEED_SDK, "$env:LOCALAPPDATA\AndroidTools\android-sdk", "$env:LOCALAPPDATA\Android\Sdk")
        $seed = $seeds | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'cmdline-tools\latest\bin\sdkmanager.bat')) } | Select-Object -First 1
        if (-not $seed) { throw 'Android command-line tools not found. Set BILIVIDEO_SEED_SDK.' }
        New-Item -ItemType Directory -Force -Path (Join-Path $sdkRoot 'cmdline-tools') | Out-Null
        Copy-Item -LiteralPath (Join-Path $seed 'cmdline-tools\latest') -Destination (Join-Path $sdkRoot 'cmdline-tools\latest') -Recurse -Force
    }
    Write-Host 'Installing build packages only; Gradle is managed by the Flutter project wrapper.'
    if (Test-Path -LiteralPath $androidCli) {
        Initialize-AndroidCliCache
    } else {
        Write-Host 'Review Android SDK licenses and accept only if you agree.'
        Invoke-Checked $sdkmanager @("--sdk_root=$sdkRoot", '--licenses')
    }
    Install-BuildPackages -SdkRoot $sdkRoot -AndroidCli $androidCli -SdkManager $sdkmanager -Attempts $Attempts
    foreach ($path in $required) {
        if (-not (Test-Path -LiteralPath (Join-Path $sdkRoot $path))) { throw "Build package missing after installation: $path" }
    }
}
Write-Host 'Build tools are ready. Run build-apk.cmd.'
