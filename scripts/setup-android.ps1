param([switch]$Check, [switch]$SkipFlutter, [string]$Avd = 'BiliVideo_API35')
Write-Host '[BiliVideo setup 2026-12-13-r3]'
Write-Host "Script: $PSCommandPath"
. (Join-Path $PSScriptRoot 'env.ps1')
. (Join-Path $PSScriptRoot 'android-packages.ps1')
if ($Check) {
    [pscustomobject]@{
        Java = $javaRoot; Flutter = $flutter; AndroidSdk = $sdkRoot
        EmulatorInstalled = (Test-Path -LiteralPath $emulator)
        SdkManagerInstalled = (Test-Path -LiteralPath $sdkmanager)
        AndroidCliInstalled = (Test-Path -LiteralPath $androidCli)
    } | Format-List
    exit 0
}
New-Item -ItemType Directory -Force -Path $toolsRoot, $sdkRoot, $env:ANDROID_AVD_HOME | Out-Null
if (-not $SkipFlutter -and -not $flutter) {
    Write-Host 'Downloading official Flutter stable SDK (large download)...'
    $ProgressPreference = 'SilentlyContinue'
    $storageBase = if ($env:FLUTTER_STORAGE_BASE_URL) { $env:FLUTTER_STORAGE_BASE_URL.TrimEnd('/') } else { 'https://storage.googleapis.com' }
    $storageUri = [uri]$storageBase
    if (-not $storageUri.IsAbsoluteUri -or $storageUri.Scheme -ne 'https') { throw 'FLUTTER_STORAGE_BASE_URL must be an absolute HTTPS URL.' }
    $manifestUrl = "$storageBase/flutter_infra_release/releases/releases_windows.json"
    Write-Host "Release manifest: $manifestUrl"
    $manifest = Invoke-RestMethod -Uri $manifestUrl -TimeoutSec 60
    $release = $manifest.releases | Where-Object hash -eq $manifest.current_release.stable | Select-Object -First 1
    if (-not $release -or $release.archive -notmatch '^stable/windows/flutter_windows_[a-zA-Z0-9.+_-]+\.zip$' -or $release.sha256 -notmatch '^[a-fA-F0-9]{64}$') {
        throw 'Unexpected Flutter release metadata.'
    }
    $archive = Join-Path $toolsRoot 'flutter-sdk.zip'
    # Keep manifest and archive on the same selected origin, including mirrors.
    $downloadUrl = "$storageBase/flutter_infra_release/releases/$($release.archive)"
    Write-Host "Flutter $($release.version): $downloadUrl"
    Invoke-WebRequest -Uri $downloadUrl -OutFile $archive -UseBasicParsing
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $release.sha256) { throw 'Flutter SDK checksum mismatch.' }
    Expand-Archive -LiteralPath $archive -DestinationPath $toolsRoot -Force
    $flutterRoot = Join-Path $toolsRoot 'flutter'
    $flutter = Join-Path $flutterRoot 'bin\flutter.bat'
    $release | ConvertTo-Json | Set-Content (Join-Path $toolsRoot 'flutter-release.json') -Encoding UTF8
}
if (-not (Test-Path -LiteralPath $sdkmanager)) {
    $existingSdks = @($env:BILIVIDEO_SEED_SDK, "$env:LOCALAPPDATA\AndroidTools\android-sdk", "$env:LOCALAPPDATA\Android\Sdk")
    $seed = $existingSdks | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'cmdline-tools\latest\bin\sdkmanager.bat')) } | Select-Object -First 1
    if (-not $seed) { throw 'Android command-line tools not found. Set BILIVIDEO_SEED_SDK to an existing SDK.' }
    New-Item -ItemType Directory -Force -Path (Join-Path $sdkRoot 'cmdline-tools') | Out-Null
    Copy-Item -LiteralPath (Join-Path $seed 'cmdline-tools\latest') -Destination (Join-Path $sdkRoot 'cmdline-tools\latest') -Recurse -Force
}
$image = 'system-images;android-35;google_apis;x86_64'
Install-AndroidPackages -SdkRoot $sdkRoot -AndroidCli $androidCli -SdkManager $sdkmanager
if ($Avd -notmatch '^[a-zA-Z0-9_-]+$') { throw 'Use letters, digits, underscores or hyphens for AVD names.' }
$names = @(& $emulator -list-avds)
if ($LASTEXITCODE -ne 0) { throw 'Could not list Android virtual devices.' }
if ($Avd -notin $names) {
    Invoke-Checked $avdmanager @('create', 'avd', '--name', $Avd, '--package', $image, '--device', 'pixel_6') -InputText 'no'
    $created = @(& $emulator -list-avds)
    if ($LASTEXITCODE -ne 0 -or $Avd -notin $created) { throw 'AVD creation did not produce the expected virtual device.' }
}
if (-not $SkipFlutter) {
    & (Join-Path $PSScriptRoot 'init-project.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'Flutter project initialization failed.' }
}
Write-Host 'Ready. Run start-android.cmd for emulator debugging.'
