function Get-BuildPackagePlan {
    @(
        @{ Id = 'platform-tools'; Probes = @('platform-tools\adb.exe') }
        @{ Id = 'platforms/android-36'; Probes = @('platforms\android-36\android.jar') }
        @{ Id = 'build-tools/36.0.0'; Probes = @('build-tools\36.0.0\aapt2.exe') }
        @{ Id = 'ndk/28.2.13676358'; Probes = @('ndk\28.2.13676358\source.properties', 'ndk\28.2.13676358\toolchains\llvm\prebuilt\windows-x86_64\bin\clang.exe') }
        @{ Id = 'platforms/android-35'; Probes = @('platforms\android-35\android.jar') }
        @{ Id = 'cmake/3.22.1'; Probes = @('cmake\3.22.1\bin\cmake.exe', 'cmake\3.22.1\bin\ninja.exe') }
    )
}

function Test-BuildPackage {
    param([string]$SdkRoot, [hashtable]$Package)
    foreach ($probe in $Package.Probes) {
        if (-not (Test-Path -LiteralPath (Join-Path $SdkRoot $probe))) { return $false }
    }
    return $true
}

function Install-BuildPackages {
    param([string]$SdkRoot, [string]$AndroidCli, [string]$SdkManager,
        [ValidateRange(1, 10)][int]$Attempts = 3,
        [ValidateRange(0, 30)][int]$RetryDelaySeconds = 3)
    $modern = Test-Path -LiteralPath $AndroidCli
    foreach ($package in (Get-BuildPackagePlan)) {
        if (Test-BuildPackage $SdkRoot $package) { Write-Host "Already installed: $($package.Id)"; continue }
        for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
            Write-Host "Installing $($package.Id) (attempt $attempt/$Attempts)..."
            try {
                if ($modern) {
                    Invoke-Checked $AndroidCli @("--sdk=$SdkRoot", 'sdk', 'install', $package.Id)
                } else {
                    Invoke-Checked $SdkManager @("--sdk_root=$SdkRoot", ($package.Id.Replace('/', ';')))
                }
                if (-not (Test-BuildPackage $SdkRoot $package)) { throw 'Installer finished without the required package files.' }
                break
            } catch {
                if ($attempt -eq $Attempts) {
                    throw "Could not install $($package.Id) after $Attempts attempts. Previously installed packages are kept. Rerun setup-build.cmd to retry missing packages. Last error: $($_.Exception.Message)"
                }
                Write-Warning "Package installation interrupted: $($_.Exception.Message). Retrying in $RetryDelaySeconds seconds..."
                if ($RetryDelaySeconds) { Start-Sleep -Seconds $RetryDelaySeconds }
            }
        }
    }
}
