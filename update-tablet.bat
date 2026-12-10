@echo off
title Flutter Build & Update via ADB

adb install -r build\app\outputs\flutter-apk\app-release.apk
if %errorlevel% neq 0 (
    echo [ERROR] Installation failed! Check if USB debugging is on or if signature conflicts.
    pause
    exit /b %errorlevel%
)

echo [SUCCESS] App updated successfully!
pause
