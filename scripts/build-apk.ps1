param(
    [ValidateSet('aliyun', 'official')][string]$Repositories = 'aliyun',
    [switch]$Release,
    [string]$TargetPlatform = ''
)
function Get-BiliApkSha256([string]$Path) {
    # Windows PowerShell may run without the Get-FileHash module on its module path.
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $stream = [System.IO.File]::OpenRead($Path)
        try { return [BitConverter]::ToString($sha.ComputeHash($stream)) }
        finally { $stream.Dispose() }
    } finally { $sha.Dispose() }
}
Write-Host '[BiliZ build-apk r7 - Android dependency compatibility preflight]'
Write-Host "Script: $PSCommandPath"
Write-Host ('Started: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
. (Join-Path $PSScriptRoot 'env.ps1') -ForBuild
. (Join-Path $PSScriptRoot 'build-network.ps1')
Enable-BuildNetwork
$env:BILIVIDEO_REPOSITORIES = $Repositories
Write-Host "Build repositories: $Repositories (HTTPS; certificate validation enabled)"
$initDirectory = Join-Path $env:GRADLE_USER_HOME 'init.d'
New-Item -ItemType Directory -Path $initDirectory -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot 'platform-config\gradle-repositories.init.gradle') -Destination (Join-Path $initDirectory 'bilivideo-repositories.gradle') -Force
if (-not $flutter) { throw 'Flutter not found. Run setup-android.cmd first.' }
Push-Location $projectRoot
try {
    & (Join-Path $PSScriptRoot 'init-project.ps1') -HostOnly
    Write-Host "Building BiliZ using JDK: $javaRoot"
    Write-Host "Android SDK: $sdkRoot"
    if (-not (Test-Path -LiteralPath (Join-Path $sdkRoot 'platforms\android-36\android.jar'))) {
        throw 'Flutter 3.50 requires Android SDK 36. Run setup-build.cmd to install build packages only (no emulator or system image).'
    }
    Write-Host '[1/4] Resolving Flutter dependencies...'
    Invoke-Checked $flutter @('pub', 'get')
    & (Join-Path $PSScriptRoot 'check-android-plugins.ps1')
    # Complete the known native build tool requirements in the same invocation.
    # Android SDK 35 is required by several dependencies; jni uses CMake 3.22.1
    # (AGP 9.3.1's default). Reuse already installed packages.
    . (Join-Path $PSScriptRoot 'build-packages.ps1')
    $missingPackages = @(Get-BuildPackagePlan | Where-Object { -not (Test-BuildPackage $sdkRoot $_) })
    if ($missingPackages.Count) {
        Write-Host ('Preparing missing native build packages: ' + (($missingPackages | ForEach-Object Id) -join ', '))
        & (Join-Path $PSScriptRoot 'setup-build.ps1')
    }
    Write-Host '[2/4] Analyzing current project sources...'
    Invoke-Checked $flutter @('analyze')
    Write-Host '[3/4] Running Flutter tests...'
    Invoke-Checked $flutter @('test')
    if ($Release) {
        if ([string]::IsNullOrWhiteSpace($TargetPlatform)) {
            $TargetPlatform = 'android-arm64'
        }
        $userDir = Join-Path $toolsRoot 'android-user'
        New-Item -ItemType Directory -Path $userDir -Force | Out-Null
        $keystore = Join-Path $userDir 'biliz-release.jks'
        $propsPath = Join-Path $userDir 'release-signing.properties'
        if (-not (Test-Path -LiteralPath $keystore) -or -not (Test-Path -LiteralPath $propsPath)) {
            $keytool = Join-Path $javaRoot 'bin\keytool.exe'
            if (-not (Test-Path -LiteralPath $keytool)) {
                throw "keytool not found at $keytool"
            }
            $bytes = New-Object byte[] 18
            [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
            $password = [Convert]::ToBase64String($bytes) -replace '[^A-Za-z0-9]', 'A'
            if (Test-Path -LiteralPath $keystore) { Remove-Item -LiteralPath $keystore -Force }
            Write-Host "Generating persistent release keystore: $keystore"
            Invoke-Checked $keytool @(
                '-genkeypair', '-v',
                '-keystore', $keystore,
                '-storetype', 'PKCS12',
                '-keyalg', 'RSA',
                '-keysize', '2048',
                '-validity', '10000',
                '-alias', 'biliz',
                '-storepass', $password,
                '-keypass', $password,
                '-dname', 'CN=BiliZ, OU=Personal, O=BiliZ, L=Local, ST=Local, C=CN'
            )
            $escapedKeystore = $keystore.Replace('\', '/')
            $propsContent = "storeFile=$escapedKeystore`r`nstorePassword=$password`r`nkeyAlias=biliz`r`nkeyPassword=$password`r`n"
            [System.IO.File]::WriteAllText($propsPath, $propsContent, (New-Object System.Text.UTF8Encoding($false)))
        }
        Write-Host "[4/4] Building release APK ($TargetPlatform)..."
    } else {
        Write-Host '[4/4] Building debug APK...'
    }
    $logDir = Join-Path $toolsRoot 'logs'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $logFile = if ($Release) { 'apk-release-latest.log' } else { 'apk-build-latest.log' }
    $buildLog = Join-Path $logDir $logFile
    Write-Host "Build log: $buildLog"
    if ($Release) {
        Invoke-Checked $flutter @('build', 'apk', '--release', '--no-pub', '--target-platform', $TargetPlatform) -LogPath $buildLog
        $apk = Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-release.apk'
    } else {
        Invoke-Checked $flutter @('build', 'apk', '--debug', '--no-pub') -LogPath $buildLog
        $apk = Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-debug.apk'
    }
    if (-not (Test-Path -LiteralPath $apk)) { throw 'Build finished without the expected APK.' }
    $dist = Join-Path $projectRoot 'dist'
    New-Item -ItemType Directory -Path $dist -Force | Out-Null
    $aapt = Join-Path $sdkRoot 'build-tools\36.0.0\aapt2.exe'
    # Check the packaged Android resources, including those from the audio plugin.
    $cardResources = & $aapt dump resources $apk | Select-String 'resource .* (layout/bz_(compact|expanded)|id/bz_(details|progress|clock|duration))\b'
    if ($LASTEXITCODE -ne 0 -or -not ($cardResources -match 'layout/bz_compact\b') -or
        ($cardResources -match 'layout/bz_expanded\b|id/bz_')) {
        throw 'Expected only the compact BiliZ playback card in the APK.'
    }
    Write-Host 'PASS: compact-only BiliZ notification resources'
    $packageLine = (& $aapt dump badging $apk | Select-String '^package:').Line
    if ($LASTEXITCODE -ne 0 -or $packageLine -notmatch "versionName='([0-9A-Za-z][0-9A-Za-z.+_-]*)'") {
        throw 'Cannot read a valid versionName from the built APK.'
    }
    $variantSuffix = if ($Release) {
        if ($TargetPlatform -eq 'android-arm64') { 'arm64-release' } else { 'release' }
    } else {
        'debug'
    }
    $outputApk = Join-Path $dist "BiliZ-v$($Matches[1])-$variantSuffix.apk"
    Copy-Item -LiteralPath $apk -Destination $outputApk -Force
    $latest = Join-Path $dist 'latest'
    New-Item -ItemType Directory -Path $latest -Force | Out-Null
    $current = Join-Path $latest (Split-Path -Leaf $outputApk)
    Copy-Item -LiteralPath $outputApk -Destination $current -Force
    if ((Get-BiliApkSha256 $current) -ne (Get-BiliApkSha256 $outputApk)) {
        throw 'Latest APK copy verification failed.'
    }
    $cleanupPattern = if ($Release) {
        '^Bili(?:Video|Z)-v[0-9A-Za-z.+_-]+-(?:arm64-)?release[.]apk$'
    } else {
        '^Bili(?:Video|Z)-v[0-9A-Za-z.+_-]+-debug[.]apk$'
    }
    foreach ($previous in Get-ChildItem -LiteralPath $latest -File -Filter '*.apk' | Where-Object { $_.Name -match $cleanupPattern }) {
        if ($previous.FullName -eq $current) { continue }
        $original = Join-Path $dist $previous.Name
        if ((Test-Path -LiteralPath $original) -and
            (Get-BiliApkSha256 $original) -eq (Get-BiliApkSha256 $previous.FullName)) {
            Remove-Item -LiteralPath $previous.FullName
        }
    }
    $sizeMb = [Math]::Round((Get-Item -LiteralPath $outputApk).Length / 1MB, 2)
    Write-Host "Latest APK: $current ($sizeMb MB)"
    Write-Host "APK: $outputApk"
} finally { Pop-Location }
