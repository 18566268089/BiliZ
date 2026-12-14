@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\setup-android.ps1" %*
if errorlevel 1 (pause & exit /b 1)
