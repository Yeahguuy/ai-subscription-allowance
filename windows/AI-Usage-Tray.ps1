param(
    [int]$Port = 4011
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:DataPath = Join-Path $env:LOCALAPPDATA 'AI-Subscription-Allowance\usage.json'
$script:DataDirectory = Split-Path -Parent $script:DataPath
$script:Usage = $null
$script:Form = $null
$script:Labels = @{}
$script:Progress = @{}
$script:LastCountdownMinute = $null

New-Item -ItemType Directory -Force -Path $script:DataDirectory | Out-Null

function New-TrayIcon {
    param([Nullable[int]]$Remaining)

    $bitmap = [Drawing.Bitmap]::new(32, 32)
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $value = if ($null -eq $Remaining) { '?' } else { [Math]::Round($Remaining).ToString() }
        $color = if ($null -ne $Remaining -and $Remaining -lt 20) {
            [Drawing.Color]::FromArgb(180, 35, 24)
        } else {
            [Drawing.Color]::FromArgb(49, 92, 73)
        }
        $graphics.Clear([Drawing.Color]::Transparent)
        $graphics.FillEllipse([Drawing.SolidBrush]::new($color), 1, 1, 30, 30)
        $fontSize = if ($value.Length -gt 2) { 9 } elseif ($value.Length -gt 1) { 11 } else { 14 }
        $font = [Drawing.Font]::new('Segoe UI', $fontSize, [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
        $format = [Drawing.StringFormat]::new()
        $format.Alignment = [Drawing.StringAlignment]::Center
        $format.LineAlignment = [Drawing.StringAlignment]::Center
        $graphics.DrawString($value, $font, [Drawing.Brushes]::White, [Drawing.RectangleF]::new(0, 0, 32, 31), $format)
        $font.Dispose()
        $format.Dispose()
        return [Drawing.Icon]::FromHandle($bitmap.GetHicon())
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

function Get-ProviderValue {
    param([string]$Name)
    if ($null -eq $script:Usage -or $null -eq $script:Usage.providers) { return $null }
    return $script:Usage.providers.$Name
}

function Resolve-ResetTime {
    param([string]$ResetText)

    if ([string]::IsNullOrWhiteSpace($ResetText)) { return $null }
    $text = ($ResetText -replace '^resets?\s+', '' -replace '\s+at\s+', ' ').Trim()
    if ($text -match '^(Sun|Mon|Tue|Wed|Thu|Fri|Sat)(?:day)?\s+(\d{1,2}:\d{2}\s*[AP]M)$') {
        $dayNames = @('Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat')
        $targetDay = $dayNames.IndexOf($Matches[1])
        $time = [DateTime]::Parse($Matches[2]).TimeOfDay
        $now = Get-Date
        $daysAhead = ($targetDay - [int]$now.DayOfWeek + 7) % 7
        $target = $now.Date.AddDays($daysAhead).Add($time)
        if ($target -le $now) { $target = $target.AddDays(7) }
        return $target
    }

    if ($text -match '^([A-Za-z]{3,9})\s+(\d{1,2})\s+(\d{1,2}:\d{2}\s*[AP]M)$') {
        $text = "$($Matches[1]) $($Matches[2]), $((Get-Date).Year) $($Matches[3])"
    }

    $parsed = [DateTime]::MinValue
    if ([DateTime]::TryParse($text, [Globalization.CultureInfo]::CurrentCulture, [Globalization.DateTimeStyles]::AllowWhiteSpaces, [ref]$parsed)) {
        if ($parsed.Year -eq 1) { $parsed = $parsed.AddYears((Get-Date).Year - 1) }
        return $parsed
    }

    return $null
}

function Format-Countdown {
    param([string]$ResetText)

    $target = Resolve-ResetTime $ResetText
    if ($null -eq $target) { return 'reset time unavailable' }
    $remaining = $target - (Get-Date)
    if ($remaining.TotalSeconds -le 0) { return 'reset due' }
    if ($remaining.TotalDays -ge 1) {
        return "$([Math]::Floor($remaining.TotalDays))d $($remaining.Hours)h left"
    }
    if ($remaining.TotalHours -ge 1) {
        return "$([Math]::Floor($remaining.TotalHours))h $($remaining.Minutes)m left"
    }
    return "$([Math]::Max(1, $remaining.Minutes))m left"
}

function Update-Display {
    $values = @()
    $dashboardReady = $script:Labels.ContainsKey('chatgpt')
    foreach ($id in @('chatgpt', 'claude', 'gemini')) {
        $provider = Get-ProviderValue $id
        if ($null -ne $provider -and $provider.ok -and $null -ne $provider.remaining) {
            $remaining = [Math]::Max(0, [Math]::Min(100, [int][Math]::Round([double]$provider.remaining)))
            $values += $remaining
            if ($dashboardReady) {
                $script:Labels[$id].Text = "$remaining% left"
                $script:Labels[$id].ForeColor = if ($remaining -lt 20) {
                    [Drawing.Color]::FromArgb(255, 107, 107)
                } elseif ($remaining -lt 50) {
                    [Drawing.Color]::FromArgb(255, 193, 92)
                } else {
                    [Drawing.Color]::FromArgb(77, 226, 176)
                }
                $countdownText = Format-Countdown ([string]$provider.reset)
                $script:Labels["${id}Countdown"].Text = if ($countdownText -match '^(.*?)\s+left$') {
                    "RESET IN $($Matches[1].ToUpperInvariant())"
                } else {
                    $countdownText.ToUpperInvariant()
                }
            }
        } elseif ($null -ne $provider -and $provider.error) {
            if ($dashboardReady) {
                $script:Labels[$id].Text = 'Unavailable'
                $script:Labels["${id}Countdown"].Text = 'reset unavailable'
            }
        } else {
            if ($dashboardReady) {
                $script:Labels[$id].Text = 'Waiting'
                $script:Labels["${id}Countdown"].Text = ''
            }
        }
    }

    $lowest = if ($values.Count) { ($values | Measure-Object -Minimum).Minimum } else { $null }
    $oldIcon = $script:NotifyIcon.Icon
    $script:NotifyIcon.Icon = New-TrayIcon $lowest
    if ($null -ne $oldIcon) { $oldIcon.Dispose() }
    $status = if ($null -eq $lowest) { 'waiting for Chrome' } else { "lowest allowance: $lowest% left" }
    $script:NotifyIcon.Text = "AI Subscription Allowance - $status"

    if (-not $dashboardReady) {
        return
    }

}

function Show-Dashboard {
    if ($null -eq $script:Form -or $script:Form.IsDisposed) {
        $script:Form = [Windows.Forms.Form]::new()
        $script:Form.Text = 'AI Allowance'
        $script:Form.Size = [Drawing.Size]::new(300, 225)
        $script:Form.StartPosition = [Windows.Forms.FormStartPosition]::CenterScreen
        $script:Form.FormBorderStyle = [Windows.Forms.FormBorderStyle]::None
        $script:Form.MaximizeBox = $false
        $script:Form.BackColor = [Drawing.Color]::FromArgb(8, 13, 19)
        $script:Form.Font = [Drawing.Font]::new('Segoe UI', 10)
        $script:Form.Opacity = 0.98

        $script:Form.Add_Paint({
            param($sender, $eventArgs)
            $border = [Drawing.Pen]::new([Drawing.Color]::FromArgb(39, 78, 92), 1)
            try {
                $eventArgs.Graphics.DrawRectangle($border, 0, 0, $sender.ClientSize.Width - 1, $sender.ClientSize.Height - 1)
            } finally {
                $border.Dispose()
            }
        })

        $header = [Windows.Forms.Panel]::new()
        $header.Location = [Drawing.Point]::new(1, 1)
        $header.Size = [Drawing.Size]::new(298, 40)
        $header.BackColor = [Drawing.Color]::FromArgb(12, 23, 32)
        $script:Form.Controls.Add($header)

        $heading = [Windows.Forms.Label]::new()
        $heading.Text = 'AI // ALLOWANCE'
        $heading.Font = [Drawing.Font]::new('Segoe UI Semibold', 10)
        $heading.ForeColor = [Drawing.Color]::FromArgb(221, 236, 242)
        $heading.AutoSize = $true
        $heading.Location = [Drawing.Point]::new(12, 11)
        $header.Controls.Add($heading)

        $live = [Windows.Forms.Label]::new()
        $live.Text = '●  LIVE'
        $live.Font = [Drawing.Font]::new('Segoe UI Semibold', 7)
        $live.ForeColor = [Drawing.Color]::FromArgb(77, 226, 176)
        $live.Location = [Drawing.Point]::new(205, 13)
        $live.Size = [Drawing.Size]::new(58, 18)
        $header.Controls.Add($live)

        $closeButton = [Windows.Forms.Button]::new()
        $closeButton.Text = '×'
        $closeButton.Font = [Drawing.Font]::new('Segoe UI', 12)
        $closeButton.ForeColor = [Drawing.Color]::FromArgb(146, 166, 176)
        $closeButton.BackColor = $header.BackColor
        $closeButton.FlatStyle = [Windows.Forms.FlatStyle]::Flat
        $closeButton.FlatAppearance.BorderSize = 0
        $closeButton.Location = [Drawing.Point]::new(268, 6)
        $closeButton.Size = [Drawing.Size]::new(24, 26)
        $closeButton.Cursor = [Windows.Forms.Cursors]::Hand
        $closeButton.Add_MouseEnter({ $this.ForeColor = [Drawing.Color]::White; $this.BackColor = [Drawing.Color]::FromArgb(180, 55, 65) })
        $closeButton.Add_MouseLeave({ $this.ForeColor = [Drawing.Color]::FromArgb(146, 166, 176); $this.BackColor = [Drawing.Color]::FromArgb(12, 23, 32) })
        $closeButton.Add_Click({ $script:Form.Hide() })
        $header.Controls.Add($closeButton)

        $script:Dragging = $false
        $script:DragOffset = [Drawing.Point]::Empty
        $header.Add_MouseDown({
            param($sender, $eventArgs)
            if ($eventArgs.Button -eq [Windows.Forms.MouseButtons]::Left) {
                $script:Dragging = $true
                $script:DragOffset = $eventArgs.Location
            }
        })
        $header.Add_MouseMove({
            param($sender, $eventArgs)
            if ($script:Dragging) {
                $cursor = [Windows.Forms.Cursor]::Position
                $script:Form.Location = [Drawing.Point]::new($cursor.X - $script:DragOffset.X, $cursor.Y - $script:DragOffset.Y)
            }
        })
        $header.Add_MouseUp({ $script:Dragging = $false })
        $heading.Add_MouseDown({
            param($sender, $eventArgs)
            if ($eventArgs.Button -eq [Windows.Forms.MouseButtons]::Left) {
                $script:Dragging = $true
                $script:DragOffset = [Drawing.Point]::new($eventArgs.X + $sender.Left, $eventArgs.Y + $sender.Top)
            }
        })
        $heading.Add_MouseMove({
            if ($script:Dragging) {
                $cursor = [Windows.Forms.Cursor]::Position
                $script:Form.Location = [Drawing.Point]::new($cursor.X - $script:DragOffset.X, $cursor.Y - $script:DragOffset.Y)
            }
        })
        $heading.Add_MouseUp({ $script:Dragging = $false })

        $names = @{ chatgpt = 'ChatGPT / Codex'; claude = 'Claude'; gemini = 'Gemini Pro' }
        $y = 47
        foreach ($id in @('chatgpt', 'claude', 'gemini')) {
            $card = [Windows.Forms.Panel]::new()
            $card.Location = [Drawing.Point]::new(11, $y)
            $card.Size = [Drawing.Size]::new(278, 49)
            $card.BackColor = [Drawing.Color]::FromArgb(15, 24, 32)
            $script:Form.Controls.Add($card)

            $accent = [Windows.Forms.Panel]::new()
            $accent.Location = [Drawing.Point]::new(0, 8)
            $accent.Size = [Drawing.Size]::new(3, 33)
            $accent.BackColor = [Drawing.Color]::FromArgb(49, 187, 210)
            $card.Controls.Add($accent)

            $name = [Windows.Forms.Label]::new()
            $name.Text = $names[$id]
            $name.Font = [Drawing.Font]::new('Segoe UI Semibold', 9)
            $name.ForeColor = [Drawing.Color]::FromArgb(208, 221, 227)
            $name.Location = [Drawing.Point]::new(13, 6)
            $name.Size = [Drawing.Size]::new(150, 19)
            $card.Controls.Add($name)

            $value = [Windows.Forms.Label]::new()
            $value.TextAlign = [Drawing.ContentAlignment]::MiddleRight
            $value.Font = [Drawing.Font]::new('Segoe UI Semibold', 12)
            $value.ForeColor = [Drawing.Color]::FromArgb(77, 226, 176)
            $value.Location = [Drawing.Point]::new(166, 6)
            $value.Size = [Drawing.Size]::new(99, 28)
            $script:Labels[$id] = $value
            $card.Controls.Add($value)

            $countdown = [Windows.Forms.Label]::new()
            $countdown.TextAlign = [Drawing.ContentAlignment]::MiddleLeft
            $countdown.Font = [Drawing.Font]::new('Segoe UI Semibold', 7)
            $countdown.ForeColor = [Drawing.Color]::FromArgb(100, 137, 151)
            $countdown.Location = [Drawing.Point]::new(13, 26)
            $countdown.Size = [Drawing.Size]::new(150, 16)
            $script:Labels["${id}Countdown"] = $countdown
            $card.Controls.Add($countdown)

            $y += 56
        }

        $script:Form.Add_FormClosing({
            param($sender, $eventArgs)
            if ($eventArgs.CloseReason -eq [Windows.Forms.CloseReason]::UserClosing) {
                $eventArgs.Cancel = $true
                $sender.Hide()
            }
        })
    }
    Update-Display
    $script:Form.Show()
    $script:Form.Activate()
}

function Read-RequestBody {
    param([Net.Sockets.TcpClient]$Client)
    $stream = $Client.GetStream()
    $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8, $false, 4096, $true)
    $requestLine = $reader.ReadLine()
    if (-not $requestLine) { return $null }
    $contentLength = 0
    while ($true) {
        $line = $reader.ReadLine()
        if ([string]::IsNullOrEmpty($line)) { break }
        if ($line -match '^Content-Length:\s*(\d+)$') { $contentLength = [int]$Matches[1] }
    }
    $buffer = [char[]]::new($contentLength)
    $read = 0
    while ($read -lt $contentLength) {
        $count = $reader.Read($buffer, $read, $contentLength - $read)
        if ($count -le 0) { break }
        $read += $count
    }
    $body = [string]::new($buffer, 0, $read)
    $responseBody = '{"ok":true}'
    $response = "HTTP/1.1 200 OK`r`nContent-Type: application/json`r`nAccess-Control-Allow-Origin: *`r`nContent-Length: $([Text.Encoding]::UTF8.GetByteCount($responseBody))`r`nConnection: close`r`n`r`n$responseBody"
    $bytes = [Text.Encoding]::UTF8.GetBytes($response)
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()
    $reader.Dispose()
    return [pscustomobject]@{
        RequestLine = $requestLine
        Body = $body
    }
}

if (Test-Path -LiteralPath $script:DataPath) {
    try { $script:Usage = Get-Content -Raw -LiteralPath $script:DataPath | ConvertFrom-Json } catch { $script:Usage = $null }
}

$script:NotifyIcon = [Windows.Forms.NotifyIcon]::new()
$script:NotifyIcon.Icon = New-TrayIcon $null
$script:NotifyIcon.Text = 'AI Subscription Allowance - waiting for Chrome'
$script:NotifyIcon.Visible = $true
$script:NotifyIcon.Add_DoubleClick({ Show-Dashboard })

$menu = [Windows.Forms.ContextMenuStrip]::new()
$openItem = $menu.Items.Add('Open allowance dashboard')
$openItem.Add_Click({ Show-Dashboard })
$openChatGpt = $menu.Items.Add('Open ChatGPT usage')
$openChatGpt.Add_Click({ Start-Process 'https://chatgpt.com/?no_universal_links=1#settings/Usage' })
$openClaude = $menu.Items.Add('Open Claude usage')
$openClaude.Add_Click({ Start-Process 'https://claude.ai/new#settings/usage' })
$openGemini = $menu.Items.Add('Open Gemini usage')
$openGemini.Add_Click({ Start-Process 'https://gemini.google.com/usage' })
[void]$menu.Items.Add('-')
$exitItem = $menu.Items.Add('Exit')
$exitItem.Add_Click({
    $script:NotifyIcon.Visible = $false
    $script:Listener.Stop()
    [Windows.Forms.Application]::Exit()
})
$script:NotifyIcon.ContextMenuStrip = $menu

$script:Listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $Port)
try {
    $script:Listener.Start()
} catch {
    [Windows.Forms.MessageBox]::Show("The allowance tray app is already running or port $Port is unavailable.", 'AI Subscription Allowance') | Out-Null
    $script:NotifyIcon.Visible = $false
    exit 1
}

$timer = [Windows.Forms.Timer]::new()
$timer.Interval = 250
$timer.Add_Tick({
    while ($script:Listener.Pending()) {
        $client = $script:Listener.AcceptTcpClient()
        try {
            $request = Read-RequestBody $client
            if ($request.RequestLine -match '^GET\s+/show(?:\s|\?)') {
                Show-Dashboard
            } elseif ($request.Body) {
                $candidate = $request.Body | ConvertFrom-Json
                if ($null -ne $candidate.providers) {
                    $script:Usage = $candidate
                    [IO.File]::WriteAllText($script:DataPath, ($candidate | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
                    Update-Display
                }
            }
        } catch {
            # Ignore malformed local requests and keep the tray process alive.
        } finally {
            $client.Dispose()
        }
    }
    $minute = (Get-Date).ToString('yyyyMMddHHmm')
    if ($minute -ne $script:LastCountdownMinute) {
        $script:LastCountdownMinute = $minute
        Update-Display
    }
})
$timer.Start()

Update-Display
[Windows.Forms.Application]::Run()

$timer.Dispose()
$script:Listener.Stop()
$script:NotifyIcon.Visible = $false
$script:NotifyIcon.Dispose()
