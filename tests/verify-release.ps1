$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { $failures.Add($Message) }
}

$requiredFiles = @(
    'README.md',
    'INSTALL.md',
    'PRIVACY.md',
    'SECURITY.md',
    'LICENSE',
    'extension\manifest.json',
    'extension\service-worker.js',
    'extension\providers.json',
    'extension\popup.html',
    'extension\popup.css',
    'extension\popup.js',
    'windows\INSTALL.cmd',
    'windows\UNINSTALL.cmd',
    'windows\AI-Usage-Tray.ps1',
    'windows\Install-Tray-App.ps1',
    'windows\Uninstall-Tray-App.ps1'
)

foreach ($relativePath in $requiredFiles) {
    Assert-True (Test-Path -LiteralPath (Join-Path $root $relativePath)) "Missing required file: $relativePath"
}

$readmePath = Join-Path $root 'README.md'
if (Test-Path -LiteralPath $readmePath) {
    $readme = Get-Content -Raw -LiteralPath $readmePath
    Assert-True ($readme -match 'Fullsent\.com') 'README must credit Fullsent.com.'
    Assert-True ($readme -match 'Download') 'README must include a clear download instruction.'
    Assert-True ($readme -match 'Chrome') 'README must explain the Chrome requirement.'
}

$manifestPath = Join-Path $root 'extension\manifest.json'
if (Test-Path -LiteralPath $manifestPath) {
    try { $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json } catch { $manifest = $null; $failures.Add('manifest.json is invalid JSON.') }
    if ($null -ne $manifest) {
        $allowedHosts = @(
            'https://chatgpt.com/*',
            'https://claude.ai/*',
            'https://gemini.google.com/*',
            'https://github.com/settings/*',
            'http://127.0.0.1:4011/*'
        )
        foreach ($hostPermission in $manifest.host_permissions) {
            Assert-True ($hostPermission -in $allowedHosts) "Unexpected host permission: $hostPermission"
        }
        Assert-True ($manifest.host_permissions.Count -eq $allowedHosts.Count) 'Manifest must contain only the documented host permissions.'
    }
}

$textExtensions = @('.md', '.json', '.js', '.css', '.html', '.ps1', '.cmd', '.vbs')
$textFiles = Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
    $_.Extension -in $textExtensions -and $_.FullName -notlike "$PSScriptRoot*"
}
$forbiddenPatterns = @(
    'C:\\Users\\',
    'AppData\\Local\\Temp',
    'gdgobhgohpkaoagoolefjcoohfgclalh',
    'gh[pousr]_[A-Za-z0-9]{20,}',
    'sk-[A-Za-z0-9_-]{16,}',
    'AIza[0-9A-Za-z_-]{20,}'
)

foreach ($file in $textFiles) {
    $content = Get-Content -Raw -LiteralPath $file.FullName
    foreach ($pattern in $forbiddenPatterns) {
        Assert-True (-not ($content -match $pattern)) "Forbidden personal or secret pattern found in $($file.FullName): $pattern"
    }
}

$powerShellFiles = Get-ChildItem -LiteralPath (Join-Path $root 'windows') -Filter '*.ps1' -File -ErrorAction SilentlyContinue
foreach ($file in $powerShellFiles) {
    $tokens = $null
    $parseErrors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$parseErrors)
    Assert-True ($parseErrors.Count -eq 0) "PowerShell syntax error in $($file.Name): $($parseErrors -join '; ')"
}

if ($failures.Count -gt 0) {
    Write-Host "Release verification failed with $($failures.Count) problem(s):" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host " - $_" }
    exit 1
}

Write-Host "Release verification passed: $($requiredFiles.Count) required files, safe permissions, clean scripts, and no detected secrets."
