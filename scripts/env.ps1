param([switch]$ForBuild)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$toolsRoot = Join-Path $projectRoot '.tools'
# No changes to user environment variables or other projects' SDK installations.
$javaCandidates = @($env:BILIVIDEO_JAVA_HOME, $env:JAVA_HOME, "$env:LOCALAPPDATA\AndroidTools\jdk-21")
$javaRoot = $javaCandidates | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'bin\java.exe')) } | Select-Object -First 1
if (-not $javaRoot) { throw 'JDK not found. Set BILIVIDEO_JAVA_HOME to JDK 21.' }
$sdkRoot = if ($env:BILIVIDEO_ANDROID_SDK) { $env:BILIVIDEO_ANDROID_SDK } else { Join-Path $toolsRoot 'android-sdk' }
if ($ForBuild -and -not $env:BILIVIDEO_ANDROID_SDK) {
    # Reuse a shared SDK only if the current Flutter compile platform is present.
    # Otherwise keep any additional package installation inside this project.
    $sharedCandidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\AndroidTools\android-sdk", "$env:LOCALAPPDATA\Android\Sdk")
    $sharedSdk = $sharedCandidates | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'platforms\android-36\android.jar')) -and (Test-Path -LiteralPath (Join-Path $_ 'build-tools\36.0.0\aapt2.exe')) } | Select-Object -First 1
    if ($sharedSdk) { $sdkRoot = $sharedSdk }
}
$flutterCandidates = @($env:BILIVIDEO_FLUTTER_HOME, (Join-Path $toolsRoot 'flutter'))
$flutterRoot = $flutterCandidates | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'bin\flutter.bat')) } | Select-Object -First 1
if (-not $flutterRoot) {
    $flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
    if ($flutterCommand) { $flutterRoot = Split-Path -Parent (Split-Path -Parent $flutterCommand.Source) }
}
$env:JAVA_HOME = $javaRoot
$env:ANDROID_HOME = $sdkRoot
$env:ANDROID_SDK_ROOT = $sdkRoot
$env:ANDROID_AVD_HOME = Join-Path $toolsRoot 'avd'
$env:ANDROID_USER_HOME = Join-Path $toolsRoot 'android-user'
$env:GRADLE_USER_HOME = Join-Path $toolsRoot 'gradle-home'
$env:PUB_CACHE = Join-Path $toolsRoot 'pub-cache'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
# Flutter stores tool state under APPDATA on Windows. Scope that state to the
# current child process and project; do not change the user's global settings.
$env:APPDATA = Join-Path $toolsRoot 'flutter-appdata'
New-Item -ItemType Directory -Path $env:APPDATA -Force | Out-Null
$env:PATH = "$javaRoot\bin;$sdkRoot\platform-tools;$env:PATH"
$flutter = if ($flutterRoot) { Join-Path $flutterRoot 'bin\flutter.bat' } else { $null }
$adb = Join-Path $sdkRoot 'platform-tools\adb.exe'
$emulator = Join-Path $sdkRoot 'emulator\emulator.exe'
$sdkmanager = Join-Path $sdkRoot 'cmdline-tools\latest\bin\sdkmanager.bat'
$avdmanager = Join-Path $sdkRoot 'cmdline-tools\latest\bin\avdmanager.bat'
$androidCli = Join-Path $sdkRoot 'cmdline-tools\latest\bin\android.exe'
function Initialize-AndroidCliCache {
    # Android CLI's launcher writes a bundle lock. Keep it in the writable
    # project directory and reuse an already downloaded bundle when available.
    $sourceCli = Join-Path $env:USERPROFILE '.android\cli'
    $targetCli = Join-Path $env:ANDROID_USER_HOME 'cli'
    $sourceBundles = Join-Path $sourceCli 'bundles'
    $targetBundles = Join-Path $targetCli 'bundles'
    New-Item -ItemType Directory -Path $targetBundles -Force | Out-Null
    $cachedLauncher = Join-Path $env:USERPROFILE '.android\bin\android-cli.exe'
    $localBin = Join-Path $env:ANDROID_USER_HOME 'bin'
    if ((Test-Path -LiteralPath $cachedLauncher) -and -not (Test-Path -LiteralPath (Join-Path $localBin 'android-cli.exe'))) {
        New-Item -ItemType Directory -Path $localBin -Force | Out-Null
        Copy-Item -LiteralPath $cachedLauncher -Destination $localBin
    }
    if (Test-Path -LiteralPath $sourceBundles) {
        Get-ChildItem -LiteralPath $sourceBundles -Directory | ForEach-Object {
            $target = Join-Path $targetBundles $_.Name
            if (-not (Test-Path -LiteralPath (Join-Path $target 'main.jar'))) {
                Copy-Item -LiteralPath $_.FullName -Destination $target -Recurse -Force
            }
        }
        $updateStamp = Join-Path $sourceCli 'last_update_check'
        if ((Test-Path -LiteralPath $updateStamp) -and -not (Test-Path -LiteralPath (Join-Path $targetCli 'last_update_check'))) {
            Copy-Item -LiteralPath $updateStamp -Destination $targetCli
        }
    }
}
function Invoke-Checked {
    param([string]$File, [string[]]$Arguments = @(), [string]$InputText, [switch]$CaptureOutput, [string]$LogPath)
    if ([IO.Path]::GetExtension($File) -in @('.bat', '.cmd')) {
        # cmd.exe treats unquoted semicolons as argument delimiters. Quote
        # every batch argument, even if it contains no spaces.
        foreach ($value in (@($File) + $Arguments)) {
            if ($value -match '["%!\r\n]') { throw 'Unsupported quote, expansion character or newline in batch command argument.' }
        }
        $quoted = @(@($File) + $Arguments | ForEach-Object { '"' + $_ + '"' })
        $commandLine = '"' + ($quoted -join ' ') + $(if ($LogPath) { ' 2>&1' } else { '' }) + '"'
        # ProcessStartInfo avoids a second round of PowerShell 5 native
        # argument serialization, which otherwise changes embedded quotes.
        $process = New-Object System.Diagnostics.Process
        $process.StartInfo.FileName = $env:ComSpec
        $process.StartInfo.Arguments = '/d /s /c ' + $commandLine
        $process.StartInfo.UseShellExecute = $false
        $process.StartInfo.RedirectStandardOutput = $CaptureOutput.IsPresent -or [bool]$LogPath
        $process.StartInfo.RedirectStandardInput = $PSBoundParameters.ContainsKey('InputText')
        $writer = $null
        try {
            if ($LogPath) { $writer = New-Object System.IO.StreamWriter($LogPath, $false, (New-Object System.Text.UTF8Encoding($false))); $writer.AutoFlush = $true }
            if (-not $process.Start()) { throw "Could not start $File" }
            if ($PSBoundParameters.ContainsKey('InputText')) {
                $process.StandardInput.WriteLine($InputText)
                $process.StandardInput.Close()
            }
            if ($CaptureOutput -or $LogPath) {
                while (($line = $process.StandardOutput.ReadLine()) -ne $null) {
                    if ($writer) { $writer.WriteLine($line) }
                    Write-Output $line
                }
            }
            $process.WaitForExit()
            $exitCode = $process.ExitCode
        } finally { if ($writer) { $writer.Dispose() }; $process.Dispose() }
    } elseif ($PSBoundParameters.ContainsKey('InputText')) {
        $InputText | & $File @Arguments
    } else {
        & $File @Arguments
    }
    if ([IO.Path]::GetExtension($File) -notin @('.bat', '.cmd')) { $exitCode = $LASTEXITCODE }
    if ($exitCode -ne 0) { throw "Command failed (exit $exitCode): $File" }
}
