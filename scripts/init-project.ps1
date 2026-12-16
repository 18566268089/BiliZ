param([switch]$HostOnly)
. (Join-Path $PSScriptRoot 'env.ps1') -ForBuild
if (-not $flutter) { throw 'Flutter not found. Run setup-android.cmd first.' }
& (Join-Path $PSScriptRoot 'prepare-flutter-cache.ps1')
Push-Location $projectRoot
try {
    # Generate native host files separately so Flutter never replaces application sources.
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'android\gradlew.bat'))) {
        $scaffold = Join-Path $toolsRoot 'scaffold'
        Invoke-Checked $flutter @('--no-version-check', '--suppress-analytics', 'create', '--offline', '--platforms=android', '--org=com.bilivideo', '--project-name=bili_audio', '--no-pub', $scaffold)
        Copy-Item -LiteralPath (Join-Path $scaffold 'android') -Destination $projectRoot -Recurse -Force
    }
    Copy-Item -LiteralPath (Join-Path $projectRoot 'platform-config\AndroidManifest.xml') -Destination (Join-Path $projectRoot 'android\app\src\main\AndroidManifest.xml') -Force
    $resources = Join-Path $projectRoot 'android\app\src\main\res\xml'
    New-Item -ItemType Directory -Force -Path $resources | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectRoot 'platform-config\network_security_config.xml') -Destination $resources -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'platform-config/MainActivity.kt') -Destination (Join-Path $projectRoot 'android/app/src/main/kotlin/com/bilivideo/bili_audio/MainActivity.kt') -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'platform-config/VideoSurface.kt') -Destination (Join-Path $projectRoot 'android/app/src/main/kotlin/com/bilivideo/bili_audio/VideoSurface.kt') -Force
    Copy-Item -LiteralPath (Join-Path $projectRoot 'platform-config/VideoWarmup.kt') -Destination (Join-Path $projectRoot 'android/app/src/main/kotlin/com/bilivideo/bili_audio/VideoWarmup.kt') -Force
    $drawable = Join-Path $projectRoot 'android\app\src\main\res\drawable'
    New-Item -ItemType Directory -Force -Path $drawable | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectRoot 'platform-config\ic_stat_bili_audio.xml') -Destination $drawable -Force
    Copy-Item -Path (Join-Path $projectRoot 'platform-config/icons/*') -Destination (Join-Path $projectRoot 'android/app/src/main/res') -Recurse -Force
    $gradle = Join-Path $projectRoot 'android\app\build.gradle.kts'
    $original = Get-Content -LiteralPath $gradle -Raw -Encoding UTF8
    $content = $original -replace 'minSdk = flutter.minSdkVersion', 'minSdk = 24'
    # Flutter 3.50 templates use kotlin.compilerOptions but opt out of
    # AGP 9's built-in Kotlin. The app and current audio_session /
    # shared_preferences Android plugins expect built-in Kotlin on AGP 9.
    # Retain the separate legacy Android DSL setting for older Java plugins.
    $gradleProperties = Join-Path $projectRoot 'android\gradle.properties'
    $oldProperties = Get-Content -LiteralPath $gradleProperties -Raw -Encoding UTF8
    $properties = $oldProperties -replace '(?m)^\s*android\.builtInKotlin[ \t]*=[ \t]*(?:true|false)[ \t]*\r?$', 'android.builtInKotlin=true'
    if ($properties -notmatch '(?m)^android\.builtInKotlin=true\s*$') {
        $properties = $properties.TrimEnd() + "`r`nandroid.builtInKotlin=true`r`n"
    }
    if ($properties -ne $oldProperties) {
        [System.IO.File]::WriteAllText($gradleProperties, $properties, (New-Object System.Text.UTF8Encoding($false)))
    }
    $content = $content -replace '(?m)^[ \t]*id\("(?:org\.jetbrains\.kotlin\.android|kotlin-android)"\)[ \t]*\r?\n', ''
    if (!$content.Contains('androidx.media3:media3-exoplayer:')) {
        $content += [Environment]::NewLine + 'dependencies { implementation("androidx.media3:media3-exoplayer:1.4.1") }' + [Environment]::NewLine
    }
    if ($content -ne $original) {
        [System.IO.File]::WriteAllText($gradle, $content, (New-Object System.Text.UTF8Encoding($false)))
    }
    # All dependency and build caches remain local to this project.
    $escapedSdk = $sdkRoot.Replace('\', '/')
    $escapedFlutter = $flutterRoot.Replace('\', '/')
    Set-Content -LiteralPath (Join-Path $projectRoot 'android\local.properties') -Value "sdk.dir=$escapedSdk`nflutter.sdk=$escapedFlutter" -Encoding ASCII
    if (-not $HostOnly) {
        Invoke-Checked $flutter @('pub', 'get')
        Invoke-Checked $flutter @('analyze')
        Invoke-Checked $flutter @('test')
    }
} finally { Pop-Location }
