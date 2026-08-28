@echo off
title AI Subscription Allowance Installer
echo.
echo Installing AI Subscription Allowance...
echo.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-Tray-App.ps1"
if errorlevel 1 (
  echo.
  echo Installation did not finish. Please copy this message when asking for help.
) else (
  echo.
  echo Installation complete.
  echo Double-click "AI Allowance Dashboard" on your desktop to open it.
)
echo.
pause
