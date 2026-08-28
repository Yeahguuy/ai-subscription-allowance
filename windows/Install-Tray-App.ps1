$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'Launch-AI-Usage-Tray.vbs'
$startup = [Environment]::GetFolderPath('Startup')
$shortcutPath = Join-Path $startup 'AI Subscription Allowance.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = "$env:WINDIR\System32\wscript.exe"
$shortcut.Arguments = "`"$source`""
$shortcut.WorkingDirectory = $PSScriptRoot
$shortcut.Description = 'AI Subscription Allowance tray widget'
$shortcut.Save()

$desktopShortcutPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'AI Allowance Dashboard.lnk'
$dashboardLauncher = Join-Path $PSScriptRoot 'Open-AI-Usage-Dashboard.vbs'
$desktopShortcut = $shell.CreateShortcut($desktopShortcutPath)
$desktopShortcut.TargetPath = "$env:WINDIR\System32\wscript.exe"
$desktopShortcut.Arguments = "`"$dashboardLauncher`""
$desktopShortcut.WorkingDirectory = $PSScriptRoot
$desktopShortcut.Description = 'Open the AI Subscription Allowance dashboard'
$desktopShortcut.Save()

Start-Process -FilePath "$env:WINDIR\System32\wscript.exe" -ArgumentList "`"$source`"" -WindowStyle Hidden
Write-Host "Installed and started. Startup shortcut: $shortcutPath"
Write-Host "Desktop dashboard shortcut: $desktopShortcutPath"
