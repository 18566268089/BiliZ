@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\build-apk.ps1" -Release %*
if errorlevel 1 exit /b %errorlevel%
