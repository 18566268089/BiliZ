param([ValidateSet('aliyun', 'official')][string]$Repositories = 'aliyun')
Write-Host '[BiliZ build-apk r6 - Android dependency compatibility preflight]'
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
    Write-Host '[4/4] Building debug APK...'
    $logDir = Join-Path $toolsRoot 'logs'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $buildLog = Join-Path $logDir 'apk-build-latest.log'
    Write-Host "Build log: $buildLog"
    Invoke-Checked $flutter @('build', 'apk', '--debug', '--no-pub') -LogPath $buildLog
    $apk = Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-debug.apk'
    if (-not (Test-Path -LiteralPath $apk)) { throw 'Build finished without the expected APK.' }
    $dist = Join-Path $projectRoot 'dist'
    New-Item -ItemType Directory -Path $dist -Force | Out-Null
    $aapt = Join-Path $sdkRoot 'build-tools\36.0.0\aapt2.exe'
    $packageLine = (& $aapt dump badging $apk | Select-String '^package:').Line
    if ($LASTEXITCODE -ne 0 -or $packageLine -notmatch "versionName='([0-9A-Za-z][0-9A-Za-z.+_-]*)'") {
        throw 'Cannot read a valid versionName from the built APK.'
    }
    $outputApk = Join-Path $dist "BiliZ-v$($Matches[1])-debug.apk"
    Copy-Item -LiteralPath $apk -Destination $outputApk -Force
    $latest = Join-Path $dist 'latest'
    New-Item -ItemType Directory -Path $latest -Force | Out-Null
    $current = Join-Path $latest (Split-Path -Leaf $outputApk)
    Copy-Item -LiteralPath $outputApk -Destination $current -Force
    if ((Get-FileHash -LiteralPath $current).Hash -ne (Get-FileHash -LiteralPath $outputApk).Hash) {
        throw 'Latest APK copy verification failed.'
    }
    foreach ($previous in Get-ChildItem -LiteralPath $latest -File -Filter '*-debug.apk' | Where-Object { $_.Name -match '^Bili(?:Video|Z)-v[0-9A-Za-z.+_-]+-debug[.]apk$' }) {
        if ($previous.FullName -eq $current) { continue }
        $original = Join-Path $dist $previous.Name
        if ((Test-Path -LiteralPath $original) -and
            (Get-FileHash -LiteralPath $original).Hash -eq (Get-FileHash -LiteralPath $previous.FullName).Hash) {
            Remove-Item -LiteralPath $previous.FullName
        }
    }
    Write-Host "Latest APK: $current"
    Write-Host "APK: $outputApk"
} finally { Pop-Location }
