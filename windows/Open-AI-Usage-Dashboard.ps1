$ErrorActionPreference = 'SilentlyContinue'
$uri = 'http://127.0.0.1:4011/show'

try {
    Invoke-WebRequest -UseBasicParsing -Uri $uri -TimeoutSec 2 | Out-Null
    exit 0
} catch {
    $launcher = Join-Path $PSScriptRoot 'Launch-AI-Usage-Tray.vbs'
    Start-Process -FilePath "$env:WINDIR\System32\wscript.exe" -ArgumentList "`"$launcher`"" -WindowStyle Hidden
    Start-Sleep -Seconds 1
    Invoke-WebRequest -UseBasicParsing -Uri $uri -TimeoutSec 2 | Out-Null
}
