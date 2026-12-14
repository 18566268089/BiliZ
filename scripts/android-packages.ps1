function Install-AndroidPackages {
    param([string]$SdkRoot, [string]$AndroidCli, [string]$SdkManager)
    if (Test-Path -LiteralPath $AndroidCli) {
        Write-Host 'Installing Android SDK packages with Android CLI...'
        Invoke-Checked $AndroidCli @("--sdk=$SdkRoot", 'sdk', 'install', 'platform-tools', 'emulator', 'platforms/android-36', 'build-tools/36.0.0', 'system-images/android-35/google_apis/x86_64')
    } else {
        Write-Host 'Review the Android SDK licenses below. Accept them only if you agree.'
        Invoke-Checked $SdkManager @("--sdk_root=$SdkRoot", '--licenses')
        Invoke-Checked $SdkManager @("--sdk_root=$SdkRoot", 'platform-tools', 'emulator', 'platforms;android-36', 'build-tools;36.0.0', 'system-images;android-35;google_apis;x86_64')
    }
    # Compatibility wrappers may return success after individual package errors.
    foreach ($required in @('platform-tools\adb.exe', 'emulator\emulator.exe', 'platforms\android-36\android.jar', 'build-tools\36.0.0\aapt2.exe', 'system-images\android-35\google_apis\x86_64\system.img', 'system-images\android-35\google_apis\x86_64\package.xml')) {
        if (-not (Test-Path -LiteralPath (Join-Path $SdkRoot $required))) {
            throw "Android SDK installation incomplete: $required is missing. AVD creation was skipped. Fix the package download error above and rerun setup-android.cmd."
        }
    }
}
