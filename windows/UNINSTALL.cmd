@echo off
title AI Subscription Allowance Uninstaller
echo.
echo Removing AI Subscription Allowance shortcuts...
echo.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Uninstall-Tray-App.ps1"
echo.
pause
