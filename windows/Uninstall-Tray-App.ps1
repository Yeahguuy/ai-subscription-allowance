$startup = [Environment]::GetFolderPath('Startup')
$shortcutPath = Join-Path $startup 'AI Subscription Allowance.lnk'
if (Test-Path -LiteralPath $shortcutPath) {
    Remove-Item -LiteralPath $shortcutPath
}
$desktopShortcutPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'AI Allowance Dashboard.lnk'
if (Test-Path -LiteralPath $desktopShortcutPath) {
    Remove-Item -LiteralPath $desktopShortcutPath
}
Write-Host 'Startup and desktop shortcuts removed. Right-click the tray icon and choose Exit to close the current session.'
