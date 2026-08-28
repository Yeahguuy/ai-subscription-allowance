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
$script:Rows = @{}
$script:LastCountdownMinute = $null
$script:Collapsed = $false

New-Item -ItemType Directory -Force -Path $script:DataDirectory | Out-Null

# Palette
$script:Ink        = [Drawing.Color]::FromArgb(9, 12, 16)
$script:Card       = [Drawing.Color]::FromArgb(17, 22, 29)
$script:CardHi     = [Drawing.Color]::FromArgb(24, 31, 40)
$script:Edge       = [Drawing.Color]::FromArgb(38, 48, 60)
$script:TextHigh   = [Drawing.Color]::FromArgb(232, 238, 243)
$script:TextMid    = [Drawing.Color]::FromArgb(150, 165, 178)
$script:TextLow    = [Drawing.Color]::FromArgb(101, 116, 129)
$script:Good       = [Drawing.Color]::FromArgb(80, 214, 160)
$script:Warn       = [Drawing.Color]::FromArgb(240, 185, 88)
$script:Bad        = [Drawing.Color]::FromArgb(238, 100, 100)
$script:Track      = [Drawing.Color]::FromArgb(32, 40, 50)

function Get-StateColor {
    param([int]$Remaining)
    if ($Remaining -lt 20) { return $script:Bad }
    if ($Remaining -lt 50) { return $script:Warn }
    return $script:Good
}

function New-TrayIcon {
    param([Nullable[int]]$Remaining, [bool]$Limited)

    $bitmap = [Drawing.Bitmap]::new(32, 32)
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $value = if ($Limited) { '!' } elseif ($null -eq $Remaining) { '?' } else { [Math]::Round($Remaining).ToString() }
        $color = if ($Limited -or ($null -ne $Remaining -and $Remaining -lt 20)) {
            [Drawing.Color]::FromArgb(180, 35, 24)
        } else {
            [Drawing.Color]::FromArgb(41, 92, 73)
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

function Get-ProviderOrder {
    if ($null -eq $script:Usage) { return @() }
    if ($null -ne $script:Usage.order) { return @($script:Usage.order) }
    if ($null -eq $script:Usage.providers) { return @() }
    return @($script:Usage.providers.PSObject.Properties.Name)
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

function Get-MinutesToReset {
    param([string]$ResetText)
    $target = Resolve-ResetTime $ResetText
    if ($null -eq $target) { return $null }
    $remaining = ($target - (Get-Date)).TotalMinutes
    if ($remaining -le 0) { return 0 }
    return [int]$remaining
}

function Format-Countdown {
    param([string]$ResetText)

    $minutes = Get-MinutesToReset $ResetText
    if ($null -eq $minutes) { return $null }
    if ($minutes -le 0) { return 'resetting now' }
    if ($minutes -ge 1440) {
        $days = [Math]::Floor($minutes / 1440)
        $hours = [Math]::Floor(($minutes % 1440) / 60)
        return "resets in ${days}d ${hours}h"
    }
    if ($minutes -ge 60) {
        $hours = [Math]::Floor($minutes / 60)
        return "resets in ${hours}h $($minutes % 60)m"
    }
    return "resets in ${minutes}m"
}

function Format-Duration {
    param([int]$Minutes)
    if ($Minutes -ge 1440) {
        $days = [Math]::Floor($Minutes / 1440)
        return "${days}d"
    }
    if ($Minutes -ge 60) {
        $hours = [Math]::Floor($Minutes / 60)
        return "${hours}h $($Minutes % 60)m"
    }
    return "${Minutes}m"
}

# Clauddy's good idea: knowing you are at 82% with an hour left still leaves you
# doing arithmetic. The extension fits the slope, this decides what to say.
function Format-BurnLine {
    param($Provider)

    if ($null -eq $Provider.burn -or $null -eq $Provider.burn.minutesToFull) { return $null }
    $toFull = [int]$Provider.burn.minutesToFull
    $toReset = Get-MinutesToReset ([string]$Provider.reset)

    if ($null -ne $toReset -and $toReset -le $toFull) {
        return @{ Text = 'resets before you run out'; Color = $script:TextLow }
    }
    return @{ Text = "~$(Format-Duration $toFull) left at this pace"; Color = $script:Bad }
}

function New-ProviderRow {
    param($Parent, [string]$Id, [string]$Label, [int]$Top, [int]$Width)

    $card = [Windows.Forms.Panel]::new()
    $card.Location = [Drawing.Point]::new(0, $Top)
    $card.Size = [Drawing.Size]::new($Width, 62)
    $card.BackColor = $script:Card
    $Parent.Controls.Add($card)

    $name = [Windows.Forms.Label]::new()
    $name.Text = $Label
    $name.Font = [Drawing.Font]::new('Segoe UI Semibold', 9)
    $name.ForeColor = $script:TextHigh
    $name.Location = [Drawing.Point]::new(14, 9)
    $name.Size = [Drawing.Size]::new(170, 18)
    $name.BackColor = $script:Card
    $card.Controls.Add($name)

    $value = [Windows.Forms.Label]::new()
    $value.TextAlign = [Drawing.ContentAlignment]::MiddleRight
    $value.Font = [Drawing.Font]::new('Segoe UI', 15, [Drawing.FontStyle]::Bold)
    $value.ForeColor = $script:Good
    $value.Location = [Drawing.Point]::new($Width - 118, 5)
    $value.Size = [Drawing.Size]::new(104, 26)
    $value.BackColor = $script:Card
    $card.Controls.Add($value)

    $bar = [Windows.Forms.Panel]::new()
    $bar.Location = [Drawing.Point]::new(14, 34)
    $bar.Size = [Drawing.Size]::new($Width - 28, 5)
    $bar.BackColor = $script:Track
    $card.Controls.Add($bar)

    $fill = [Windows.Forms.Panel]::new()
    $fill.Location = [Drawing.Point]::new(0, 0)
    $fill.Size = [Drawing.Size]::new(0, 5)
    $fill.BackColor = $script:Good
    $bar.Controls.Add($fill)

    $meta = [Windows.Forms.Label]::new()
    $meta.Font = [Drawing.Font]::new('Segoe UI', 7.5)
    $meta.ForeColor = $script:TextLow
    $meta.Location = [Drawing.Point]::new(14, 43)
    $meta.Size = [Drawing.Size]::new($Width - 28, 15)
    $meta.BackColor = $script:Card
    $card.Controls.Add($meta)

    $script:Rows[$Id] = @{
        Card = $card; Name = $name; Value = $value; Bar = $bar; Fill = $fill; Meta = $meta
    }
}

function Update-Display {
    $values = @()
    $anyLimited = $false
    $ready = $script:Rows.Count -gt 0

    foreach ($id in Get-ProviderOrder) {
        $provider = Get-ProviderValue $id
        if ($null -eq $provider) { continue }

        if ($provider.ok -and $null -ne $provider.remaining) {
            $remaining = [Math]::Max(0, [Math]::Min(100, [int][Math]::Round([double]$provider.remaining)))
            $values += $remaining
            if (-not $ready -or -not $script:Rows.ContainsKey($id)) { continue }
            $row = $script:Rows[$id]
            $color = Get-StateColor $remaining
            $row.Value.Text = "$remaining%"
            $row.Value.ForeColor = $color
            $row.Fill.BackColor = $color
            $row.Fill.Width = [int](($row.Bar.Width) * $remaining / 100)

            $burn = Format-BurnLine $provider
            if ($null -ne $burn) {
                $row.Meta.Text = $burn.Text
                $row.Meta.ForeColor = $burn.Color
            } else {
                $countdown = Format-Countdown ([string]$provider.reset)
                $row.Meta.Text = if ($countdown) { $countdown } else { 'left this period' }
                $row.Meta.ForeColor = $script:TextLow
            }
        } elseif ($provider.limited) {
            $anyLimited = $true
            if (-not $ready -or -not $script:Rows.ContainsKey($id)) { continue }
            $row = $script:Rows[$id]
            $row.Value.Text = 'maxed'
            $row.Value.ForeColor = $script:Bad
            $row.Fill.BackColor = $script:Bad
            $row.Fill.Width = $row.Bar.Width
            $countdown = Format-Countdown ([string]$provider.reset)
            $row.Meta.Text = if ($countdown) { $countdown } else { 'limit reached, no percentage published' }
            $row.Meta.ForeColor = $script:Bad
        } elseif ($provider.error) {
            if (-not $ready -or -not $script:Rows.ContainsKey($id)) { continue }
            $row = $script:Rows[$id]
            $row.Value.Text = '--'
            $row.Value.ForeColor = $script:TextLow
            $row.Fill.Width = 0
            $row.Meta.Text = [string]$provider.error
            $row.Meta.ForeColor = $script:TextLow
        } else {
            if (-not $ready -or -not $script:Rows.ContainsKey($id)) { continue }
            $row = $script:Rows[$id]
            $row.Value.Text = '--'
            $row.Value.ForeColor = $script:TextLow
            $row.Fill.Width = 0
            $row.Meta.Text = 'waiting for Chrome'
            $row.Meta.ForeColor = $script:TextLow
        }
    }

    $lowest = if ($values.Count) { ($values | Measure-Object -Minimum).Minimum } else { $null }
    $oldIcon = $script:NotifyIcon.Icon
    $script:NotifyIcon.Icon = New-TrayIcon $lowest $anyLimited
    if ($null -ne $oldIcon) { $oldIcon.Dispose() }
    $status = if ($anyLimited) { 'a provider is maxed out' } elseif ($null -eq $lowest) { 'waiting for Chrome' } else { "lowest: $lowest% left" }
    $script:NotifyIcon.Text = "AI Subscription Allowance - $status"

    if ($ready -and $null -ne $script:HeadlineValue) {
        if ($null -eq $lowest) {
            $script:HeadlineValue.Text = '--'
            $script:HeadlineValue.ForeColor = $script:TextLow
            $script:HeadlineCaption.Text = 'waiting for a reading'
        } else {
            $script:HeadlineValue.Text = "$lowest%"
            $script:HeadlineValue.ForeColor = Get-StateColor $lowest
            $script:HeadlineCaption.Text = 'lowest allowance left'
        }
    }
}

function Show-Dashboard {
    if ($null -eq $script:Form -or $script:Form.IsDisposed) {
        $script:Rows = @{}
        $ids = Get-ProviderOrder
        if ($ids.Count -eq 0) { $ids = @('chatgpt', 'claude', 'gemini') }

        $width = 320
        $headerHeight = 44
        $headlineHeight = 66
        $rowHeight = 66
        $height = $headerHeight + $headlineHeight + ($ids.Count * $rowHeight) + 12

        $script:Form = [Windows.Forms.Form]::new()
        $script:Form.Text = 'AI Allowance'
        $script:Form.ClientSize = [Drawing.Size]::new($width, $height)
        $script:Form.StartPosition = [Windows.Forms.FormStartPosition]::Manual
        $screen = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $script:Form.Location = [Drawing.Point]::new($screen.Right - $width - 24, $screen.Bottom - $height - 24)
        $script:Form.FormBorderStyle = [Windows.Forms.FormBorderStyle]::None
        $script:Form.MaximizeBox = $false
        $script:Form.ShowInTaskbar = $false
        $script:Form.TopMost = $true
        $script:Form.BackColor = $script:Ink
        $script:Form.Font = [Drawing.Font]::new('Segoe UI', 9)

        $script:Form.Add_Paint({
            param($sender, $eventArgs)
            $pen = [Drawing.Pen]::new($script:Edge, 1)
            try {
                $eventArgs.Graphics.DrawRectangle($pen, 0, 0, $sender.ClientSize.Width - 1, $sender.ClientSize.Height - 1)
            } finally {
                $pen.Dispose()
            }
        })

        # Header
        $header = [Windows.Forms.Panel]::new()
        $header.Location = [Drawing.Point]::new(1, 1)
        $header.Size = [Drawing.Size]::new($width - 2, $headerHeight)
        $header.BackColor = $script:Ink
        $script:Form.Controls.Add($header)

        $heading = [Windows.Forms.Label]::new()
        $heading.Text = 'AI  //  ALLOWANCE'
        $heading.Font = [Drawing.Font]::new('Segoe UI Semibold', 8.5)
        $heading.ForeColor = $script:TextMid
        $heading.AutoSize = $true
        $heading.Location = [Drawing.Point]::new(15, 15)
        $header.Controls.Add($heading)

        $closeButton = [Windows.Forms.Button]::new()
        $closeButton.Text = 'x'
        $closeButton.Font = [Drawing.Font]::new('Segoe UI', 9)
        $closeButton.ForeColor = $script:TextLow
        $closeButton.BackColor = $script:Ink
        $closeButton.FlatStyle = [Windows.Forms.FlatStyle]::Flat
        $closeButton.FlatAppearance.BorderSize = 0
        $closeButton.Location = [Drawing.Point]::new($width - 34, 10)
        $closeButton.Size = [Drawing.Size]::new(24, 24)
        $closeButton.Cursor = [Windows.Forms.Cursors]::Hand
        $closeButton.TabStop = $false
        $closeButton.Add_MouseEnter({ $this.ForeColor = [Drawing.Color]::White })
        $closeButton.Add_MouseLeave({ $this.ForeColor = $script:TextLow })
        $closeButton.Add_Click({ $script:Form.Hide() })
        $header.Controls.Add($closeButton)

        $refreshButton = [Windows.Forms.Button]::new()
        $refreshButton.Text = 'refresh'
        $refreshButton.Font = [Drawing.Font]::new('Segoe UI', 7.5)
        $refreshButton.ForeColor = $script:TextLow
        $refreshButton.BackColor = $script:Ink
        $refreshButton.FlatStyle = [Windows.Forms.FlatStyle]::Flat
        $refreshButton.FlatAppearance.BorderSize = 0
        $refreshButton.Location = [Drawing.Point]::new($width - 100, 12)
        $refreshButton.Size = [Drawing.Size]::new(60, 20)
        $refreshButton.Cursor = [Windows.Forms.Cursors]::Hand
        $refreshButton.TabStop = $false
        $refreshButton.Add_MouseEnter({ $this.ForeColor = $script:TextHigh })
        $refreshButton.Add_MouseLeave({ $this.ForeColor = $script:TextLow })
        $refreshButton.Add_Click({
            [Windows.Forms.MessageBox]::Show(
                "Click the AI Subscription Allowance button in Chrome and press Refresh. Chrome owns the reading, this window only displays it.",
                'AI Subscription Allowance') | Out-Null
        })
        $header.Controls.Add($refreshButton)

        # Drag by the header
        $script:Dragging = $false
        $script:DragOffset = [Drawing.Point]::Empty
        $startDrag = {
            param($sender, $eventArgs)
            if ($eventArgs.Button -eq [Windows.Forms.MouseButtons]::Left) {
                $script:Dragging = $true
                $cursor = [Windows.Forms.Cursor]::Position
                $script:DragOffset = [Drawing.Point]::new($cursor.X - $script:Form.Left, $cursor.Y - $script:Form.Top)
            }
        }
        $moveDrag = {
            if ($script:Dragging) {
                $cursor = [Windows.Forms.Cursor]::Position
                $script:Form.Location = [Drawing.Point]::new($cursor.X - $script:DragOffset.X, $cursor.Y - $script:DragOffset.Y)
            }
        }
        $endDrag = { $script:Dragging = $false }
        $header.Add_MouseDown($startDrag); $header.Add_MouseMove($moveDrag); $header.Add_MouseUp($endDrag)
        $heading.Add_MouseDown($startDrag); $heading.Add_MouseMove($moveDrag); $heading.Add_MouseUp($endDrag)

        # Headline: the single number that matters
        $headline = [Windows.Forms.Panel]::new()
        $headline.Location = [Drawing.Point]::new(1, $headerHeight)
        $headline.Size = [Drawing.Size]::new($width - 2, $headlineHeight)
        $headline.BackColor = $script:Ink
        $script:Form.Controls.Add($headline)

        $script:HeadlineValue = [Windows.Forms.Label]::new()
        $script:HeadlineValue.Text = '--'
        $script:HeadlineValue.Font = [Drawing.Font]::new('Segoe UI', 30, [Drawing.FontStyle]::Bold)
        $script:HeadlineValue.ForeColor = $script:TextLow
        $script:HeadlineValue.Location = [Drawing.Point]::new(11, -2)
        $script:HeadlineValue.Size = [Drawing.Size]::new(150, 48)
        $script:HeadlineValue.BackColor = $script:Ink
        $headline.Controls.Add($script:HeadlineValue)

        $script:HeadlineCaption = [Windows.Forms.Label]::new()
        $script:HeadlineCaption.Text = 'waiting for a reading'
        $script:HeadlineCaption.Font = [Drawing.Font]::new('Segoe UI', 7.5)
        $script:HeadlineCaption.ForeColor = $script:TextLow
        $script:HeadlineCaption.Location = [Drawing.Point]::new(15, 44)
        $script:HeadlineCaption.Size = [Drawing.Size]::new(220, 15)
        $script:HeadlineCaption.BackColor = $script:Ink
        $headline.Controls.Add($script:HeadlineCaption)

        # Provider rows
        $list = [Windows.Forms.Panel]::new()
        $list.Location = [Drawing.Point]::new(1, $headerHeight + $headlineHeight)
        $list.Size = [Drawing.Size]::new($width - 2, $ids.Count * $rowHeight + 6)
        $list.BackColor = $script:Ink
        $script:Form.Controls.Add($list)

        $top = 0
        foreach ($id in $ids) {
            $provider = Get-ProviderValue $id
            $label = if ($null -ne $provider -and $provider.label) { [string]$provider.label } else { $id }
            New-ProviderRow $list $id $label $top ($width - 2)
            $top += $rowHeight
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

function Reset-Dashboard {
    # The provider list changed, so rebuild the window next time it opens.
    if ($null -ne $script:Form -and -not $script:Form.IsDisposed) {
        $wasVisible = $script:Form.Visible
        $script:Form.Close()
        $script:Form.Dispose()
        $script:Form = $null
        $script:Rows = @{}
        $script:HeadlineValue = $null
        $script:HeadlineCaption = $null
        if ($wasVisible) { Show-Dashboard }
    }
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
$script:NotifyIcon.Icon = New-TrayIcon $null $false
$script:NotifyIcon.Text = 'AI Subscription Allowance - waiting for Chrome'
$script:NotifyIcon.Visible = $true
$script:NotifyIcon.Add_DoubleClick({ Show-Dashboard })

$menu = [Windows.Forms.ContextMenuStrip]::new()
$openItem = $menu.Items.Add('Open allowance dashboard')
$openItem.Add_Click({ Show-Dashboard })
[void]$menu.Items.Add('-')
$script:ProviderMenuAnchor = $menu.Items.Count
foreach ($id in Get-ProviderOrder) {
    $provider = Get-ProviderValue $id
    $label = if ($null -ne $provider -and $provider.label) { [string]$provider.label } else { $id }
    $item = $menu.Items.Add("Open $label usage")
    $item.Tag = $id
    $item.Add_Click({
        $target = $this.Tag
        $urls = @{
            chatgpt = 'https://chatgpt.com/?no_universal_links=1#settings/Usage'
            claude  = 'https://claude.ai/new#settings/usage'
            gemini  = 'https://gemini.google.com/usage'
            copilot = 'https://github.com/settings/copilot/features'
        }
        if ($urls.ContainsKey($target)) { Start-Process $urls[$target] }
    })
}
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
                    $previousIds = (Get-ProviderOrder) -join ','
                    $script:Usage = $candidate
                    [IO.File]::WriteAllText($script:DataPath, ($candidate | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
                    if (((Get-ProviderOrder) -join ',') -ne $previousIds) {
                        Reset-Dashboard
                    }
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
