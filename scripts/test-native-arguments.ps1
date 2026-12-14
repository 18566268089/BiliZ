$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'env.ps1')
$testRoot = Join-Path $toolsRoot 'argument test'
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
$echoBatch = Join-Path $testRoot 'echo arguments.cmd'
@'
@echo off
echo ARG1=[%~1]
echo ARG2=[%~2]
echo ARG3=[%~3]
echo ARG4=[%~4]
exit /b 0
'@ | Set-Content -LiteralPath $echoBatch -Encoding ASCII
$result = @(Invoke-Checked $echoBatch @('platforms;android-36', 'system-images;android-35;google_apis;x86_64', 'path with spaces', 'build-tools;36.0.0') -CaptureOutput)
$expected = @('ARG1=[platforms;android-36]', 'ARG2=[system-images;android-35;google_apis;x86_64]', 'ARG3=[path with spaces]', 'ARG4=[build-tools;36.0.0]')
if (($result -join "`n") -ne ($expected -join "`n")) { throw "Batch arguments were split or changed: $result" }
Write-Host 'PASS: semicolons, spaces and spaced executable paths survive Windows batch invocation'
$failBatch = Join-Path $testRoot 'fail.cmd'
"@echo off`r`nexit /b 7" | Set-Content -LiteralPath $failBatch -Encoding ASCII
$failedAsExpected = $false
try { Invoke-Checked $failBatch } catch {
    if ($_.Exception.Message -notmatch 'exit 7') { throw }
    $failedAsExpected = $true
}
if (-not $failedAsExpected) { throw 'A failed command was not detected.' }
Write-Host 'PASS: nonzero exit codes stop setup'
$stdinBatch = Join-Path $testRoot 'input.cmd'
"@echo off`r`nset /p REPLY=`r`necho INPUT=[%REPLY%]`r`nexit /b 0" | Set-Content -LiteralPath $stdinBatch -Encoding ASCII
$reply = @(Invoke-Checked $stdinBatch -InputText 'no' -CaptureOutput)
if ('INPUT=[no]' -notin $reply) { throw "AVD prompt input did not survive invocation: $reply" }
Write-Host 'PASS: AVD prompt input is forwarded'
