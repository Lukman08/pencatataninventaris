$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$ServerUrl = "http://192.168.20.29:8765"
$ApiUrl = "$ServerUrl/api/items"
$Hostname = $env:COMPUTERNAME
$CurrentYear = (Get-Date).Year

function Get-OptionalText {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return "-" }
    return $Text.Trim()
}

function ConvertFrom-MonitorEdidBytes {
    param([byte[]]$Edid)
    if ($null -eq $Edid -or $Edid.Length -lt 128) { return $null }
    $c1 = [char]((($Edid[8] -shr 2) -band 0x1F) + 64)
    $c2 = [char](((($Edid[8] -band 0x03) -shl 3) -bor (($Edid[9] -shr 5) -band 0x07)) + 64)
    $c3 = [char](($Edid[9] -band 0x1F) + 64)
    $mfg = if ("$c1$c2$c3" -match '^[A-Z]{3}$') { "$c1$c2$c3" } else { "" }
    $name = ""
    $hMm = 0
    $vMm = 0
    foreach ($offset in @(54, 72, 90, 108)) {
        if ($Edid[$offset] -eq 0 -and $Edid[$offset + 1] -eq 0 -and $Edid[$offset + 2] -eq 0 -and $Edid[$offset + 3] -eq 0xFC) {
            $chars = for ($i = 5; $i -le 17; $i++) {
                $b = $Edid[$offset + $i]
                if ($b -eq 0x0A -or $b -eq 0x00) { break }
                if ($b -ge 32 -and $b -le 126) { [char]$b }
            }
            $name = ($chars -join "").Trim()
        } elseif (($Edid[$offset] -ne 0 -or $Edid[$offset + 1] -ne 0) -and $hMm -eq 0 -and $vMm -eq 0) {
            $h = [int]$Edid[$offset + 12] + (([int]$Edid[$offset + 14] -band 0xF0) -shl 4)
            $v = [int]$Edid[$offset + 13] + (([int]$Edid[$offset + 14] -band 0x0F) -shl 8)
            if ($h -gt 0 -and $v -gt 0 -and $h -lt 3000 -and $v -lt 3000) { $hMm = $h; $vMm = $v }
        }
    }
    $inches = 0
    if ($hMm -gt 0 -and $vMm -gt 0) {
        $inches = [math]::Round(([math]::Sqrt(($hMm * $hMm) + ($vMm * $vMm)) / 25.4), 0)
    } elseif ($Edid[21] -gt 0 -and $Edid[22] -gt 0) {
        $inches = [math]::Round(([math]::Sqrt(([double]$Edid[21] * $Edid[21]) + ([double]$Edid[22] * $Edid[22])) / 2.54), 0)
    }
    [pscustomobject]@{ Manufacturer = $mfg; Name = $name; Inches = $inches }
}

function Format-MonitorLabel {
    param([string]$Manufacturer, [string]$Name, [double]$Inches)
    $mfg = ([string]$Manufacturer).Trim()
    $model = ([string]$Name).Trim()
    $modelName = if ($mfg -and $model) {
        if ($model.StartsWith($mfg, [System.StringComparison]::OrdinalIgnoreCase)) { $model } else { "$mfg $model" }
    } elseif ($model) { $model } else { $mfg }
    $sizeText = if ($Inches -gt 0) { "$([math]::Round($Inches, 0)) inch" } else { "" }
    if ($modelName -and $sizeText) { return "$modelName ($sizeText)" }
    if ($modelName) { return $modelName }
    if ($sizeText) { return "Monitor ($sizeText)" }
    return ""
}

function Get-DetectedPcInformation {
    try {
        $Computer = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        $Processor = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue |
            Select-Object -First 1
        $Memory = Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction SilentlyContinue |
            Measure-Object -Property Capacity -Sum
        $MemoryBytes = [double]$Memory.Sum
        if ($MemoryBytes -le 0) { $MemoryBytes = [double]$Computer.TotalPhysicalMemory }

        $DetectedPcModel = ((@($Computer.Manufacturer, $Computer.Model) |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join " ").Trim()

        $RamText = if ($MemoryBytes -gt 0) {
            "$([math]::Round($MemoryBytes / 1GB, 0)) GB"
        } else {
            ""
        }
        $ProcessorText = if ($Processor -and $Processor.Name) { $Processor.Name.Trim() } else { "" }
        $DiskText = @(
            Get-CimInstance -ClassName Win32_DiskDrive -ErrorAction SilentlyContinue |
                ForEach-Object {
                    if ([double]$_.Size -gt 0) {
                        "$($_.Model.Trim()) ($([math]::Round([double]$_.Size / 1GB, 0)) GB)"
                    }
                }
        ) -join "; "
        $MonitorLabels = New-Object System.Collections.Generic.List[string]
        try {
            $BasicParamsByInstance = @{}
            foreach ($Param in @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams -ErrorAction SilentlyContinue)) {
                if ($Param -and $Param.InstanceName) {
                    $BasicParamsByInstance[$Param.InstanceName] = $Param
                }
            }
            foreach ($Monitor in @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue)) {
                $Manufacturer = (($Monitor.ManufacturerName | Where-Object { $_ -ne 0 }) |
                    ForEach-Object { [char]$_ }) -join ""
                $Name = (($Monitor.UserFriendlyName | Where-Object { $_ -ne 0 }) |
                    ForEach-Object { [char]$_ }) -join ""
                $Inches = 0
                $Param = if ($Monitor.InstanceName) { $BasicParamsByInstance[$Monitor.InstanceName] } else { $null }
                if ($null -ne $Param -and [double]$Param.MaxHorizontalImageSize -gt 0 -and [double]$Param.MaxVerticalImageSize -gt 0) {
                    $Inches = [math]::Sqrt(
                        ([double]$Param.MaxHorizontalImageSize * [double]$Param.MaxHorizontalImageSize) +
                        ([double]$Param.MaxVerticalImageSize * [double]$Param.MaxVerticalImageSize)
                    ) / 2.54
                }
                $Label = Format-MonitorLabel -Manufacturer $Manufacturer -Name $Name -Inches $Inches
                if ($Label) { $MonitorLabels.Add($Label) }
            }
        } catch {}
        if ($MonitorLabels.Count -eq 0) {
            try {
                foreach ($Pnp in @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='Monitor' AND Status='OK'" -ErrorAction SilentlyContinue)) {
                    if (-not $Pnp.PNPDeviceID) { continue }
                    $RegPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($Pnp.PNPDeviceID)\Device Parameters"
                    $EdidProp = Get-ItemProperty -LiteralPath $RegPath -Name "EDID" -ErrorAction SilentlyContinue
                    $Parsed = if ($EdidProp -and $EdidProp.EDID) { ConvertFrom-MonitorEdidBytes -Edid ([byte[]]$EdidProp.EDID) } else { $null }
                    if ($null -ne $Parsed) {
                        $FallbackName = if ($Parsed.Name) { $Parsed.Name } elseif ($Pnp.Name -and $Pnp.Name -notmatch "Generic") { $Pnp.Name } else { "" }
                        $Label = Format-MonitorLabel -Manufacturer $Parsed.Manufacturer -Name $FallbackName -Inches $Parsed.Inches
                        if ($Label) { $MonitorLabels.Add($Label) }
                    } elseif ($Pnp.Name -and $Pnp.Name -notmatch "Generic") {
                        $MonitorLabels.Add($Pnp.Name.Trim())
                    }
                }
            } catch {}
        }
        $DetectedMonitorModel = ($MonitorLabels | Select-Object -Unique) -join "; "
        if ([string]::IsNullOrWhiteSpace($DetectedMonitorModel)) {
            try {
                $DetectedMonitorModel = @(
                    Get-CimInstance -ClassName Win32_DesktopMonitor -ErrorAction SilentlyContinue |
                        Where-Object { -not [string]::IsNullOrWhiteSpace($_.Name) -and $_.Name -notmatch "Generic" } |
                        ForEach-Object { $_.Name.Trim() } |
                        Select-Object -Unique
                ) -join "; "
            } catch {}
        }
        if ($DetectedMonitorModel.Length -gt 120) {
            $DetectedMonitorModel = $DetectedMonitorModel.Substring(0, 120).Trim()
        }

        return [pscustomobject]@{
            Success = $true
            PcName = if ($Computer.Name) { $Computer.Name } else { $env:COMPUTERNAME }
            PcModel = $DetectedPcModel
            PcProcessor = $ProcessorText
            PcRam = $RamText
            PcStorage = $DiskText
            MonitorModel = $DetectedMonitorModel
            ErrorMessage = ""
        }
    } catch {
        return [pscustomobject]@{
            Success = $false
            PcName = $env:COMPUTERNAME
            PcModel = ""
            PcProcessor = ""
            PcRam = ""
            PcStorage = ""
            MonitorModel = ""
            ErrorMessage = $_.Exception.Message
        }
    }
}

$PcName = $env:COMPUTERNAME
$PcModel = ""
$PcProcessor = ""
$PcRam = ""
$PcStorage = ""
$MonitorModel = ""

$Form = New-Object System.Windows.Forms.Form
$Form.Text = "Inventaris Aset IT - $Hostname"
$WorkingArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$FormHeight = [math]::Min(920, [math]::Max(640, $WorkingArea.Height - 40))
$Form.Size = New-Object System.Drawing.Size(716, $FormHeight)
$Form.StartPosition = "CenterScreen"
$Form.FormBorderStyle = "FixedDialog"
$Form.MaximizeBox = $false
$Form.AutoScroll = $true
$Form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$Form.BackColor = [System.Drawing.Color]::FromArgb(234, 242, 252)

$FontBold = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
$FontTitle = New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
$FontSection = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)

function Enable-DoubleBuffer {
    param([System.Windows.Forms.Control]$Control)
    try {
        $prop = [System.Windows.Forms.Control].GetProperty(
            "DoubleBuffered",
            [System.Reflection.BindingFlags]::NonPublic -bor [System.Reflection.BindingFlags]::Instance
        )
        if ($null -ne $prop) { $prop.SetValue($Control, $true, $null) }
    } catch {}
}

function New-RoundedPath {
    param([float]$X, [float]$Y, [float]$Width, [float]$Height, [float]$Radius)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = [math]::Max(2, $Radius * 2)
    if ($Width -lt $d) { $d = $Width }
    if ($Height -lt $d) { $d = $Height }
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc($X + $Width - $d, $Y, $d, $d, 270, 90)
    $path.AddArc($X + $Width - $d, $Y + $Height - $d, $d, $d, 0, 90)
    $path.AddArc($X, $Y + $Height - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Set-RoundedRegion {
    param([System.Windows.Forms.Control]$Control, [int]$Radius = 10)
    $path = New-RoundedPath 0 0 $Control.Width $Control.Height $Radius
    $Control.Region = New-Object System.Drawing.Region($path)
    $path.Dispose()
}

function Paint-AmbientGlassBackground {
    param($Graphics, [int]$Width, [int]$Height)
    $Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $rect = New-Object System.Drawing.Rectangle(0, 0, [math]::Max(1, $Width), [math]::Max(1, $Height))
    $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        $rect,
        [System.Drawing.Color]::FromArgb(238, 244, 253),
        [System.Drawing.Color]::FromArgb(245, 239, 233),
        145
    )
    $Graphics.FillRectangle($bgBrush, $rect)
    $bgBrush.Dispose()

    foreach ($orb in @(
        @{ X = -70; Y = -50; W = 380; H = 340; Color = [System.Drawing.Color]::FromArgb(62, 56, 148, 255) },
        @{ X = $Width - 260; Y = 20; W = 340; H = 310; Color = [System.Drawing.Color]::FromArgb(56, 255, 146, 54) },
        @{ X = $Width - 300; Y = $Height - 250; W = 360; H = 320; Color = [System.Drawing.Color]::FromArgb(46, 45, 136, 255) },
        @{ X = 30; Y = $Height - 230; W = 330; H = 290; Color = [System.Drawing.Color]::FromArgb(44, 255, 160, 74) }
    )) {
        $orbPath = New-Object System.Drawing.Drawing2D.GraphicsPath
        $orbPath.AddEllipse($orb.X, $orb.Y, $orb.W, $orb.H)
        $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($orbPath)
        $pgb.CenterColor = $orb.Color
        $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, $orb.Color.R, $orb.Color.G, $orb.Color.B))
        $Graphics.FillEllipse($pgb, $orb.X, $orb.Y, $orb.W, $orb.H)
        $pgb.Dispose()
        $orbPath.Dispose()
    }
}

function Add-GlassCardStyle {
    param(
        [System.Windows.Forms.Panel]$Panel,
        [System.Drawing.Color]$AccentColor,
        [int]$Radius = 15,
        [bool]$ShowLeftAccent = $true
    )
    Enable-DoubleBuffer $Panel
    $Panel.BackColor = [System.Drawing.Color]::Transparent
    $Panel.Tag = @{ Accent = $AccentColor; Radius = $Radius; ShowLeftAccent = $ShowLeftAccent }
    $Panel.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $cfg = $sender.Tag
        $r = [float]$cfg.Radius
        $w = [float]($sender.Width - 2)
        $h = [float]($sender.Height - 2)
        if ($w -le 4 -or $h -le 4) { return }

        $cardPath = New-RoundedPath 0.5 0.5 $w $h $r
        $glassBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
            (New-Object System.Drawing.RectangleF(0, 0, $w, $h)),
            [System.Drawing.Color]::FromArgb(228, 255, 255, 255),
            [System.Drawing.Color]::FromArgb(208, 246, 250, 255),
            140
        )
        $g.FillPath($glassBrush, $cardPath)
        $glassBrush.Dispose()

        if ($cfg.ShowLeftAccent) {
            $state = $g.Save()
            $g.SetClip($cardPath)
            $accentBrush = New-Object System.Drawing.SolidBrush($cfg.Accent)
            $g.FillRectangle($accentBrush, 0, 0, 4, $sender.Height)
            $accentBrush.Dispose()
            $g.Restore($state)
        }

        $borderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(235, 255, 255, 255), 1.5)
        $g.DrawPath($borderPen, $cardPath)
        $borderPen.Dispose()

        $outerPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(145, 186, 206, 232), 1)
        $g.DrawPath($outerPen, $cardPath)
        $outerPen.Dispose()
        $cardPath.Dispose()
    })
}

function Add-GlassButtonPaint {
    param(
        [System.Windows.Forms.Button]$Button,
        [System.Drawing.Color]$TopColor,
        [System.Drawing.Color]$BottomColor,
        [System.Drawing.Color]$BorderColor,
        [int]$Radius = 10
    )
    Enable-DoubleBuffer $Button
    $Button.FlatStyle = "Flat"
    $Button.FlatAppearance.BorderSize = 0
    $Button.Cursor = [System.Windows.Forms.Cursors]::Hand
    Set-RoundedRegion $Button $Radius
    $Button.Tag = @{ Top = $TopColor; Bottom = $BottomColor; Border = $BorderColor; Radius = $Radius }
    $Button.Add_SizeChanged({
        param($sender, $e)
        Set-RoundedRegion $sender $sender.Tag.Radius
    })
    $Button.Add_Paint({
        param($sender, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $cfg = $sender.Tag
        $w = [float]($sender.Width - 1)
        $h = [float]($sender.Height - 1)
        $path = New-RoundedPath 0.5 0.5 ($w - 1) ($h - 1) ([float]$cfg.Radius)
        $cTop = if ($sender.Enabled) { $cfg.Top } else { [System.Drawing.Color]::FromArgb(190, $cfg.Top) }
        $cBot = if ($sender.Enabled) { $cfg.Bottom } else { [System.Drawing.Color]::FromArgb(190, $cfg.Bottom) }
        $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
            (New-Object System.Drawing.RectangleF(0, 0, $w, $h)), $cTop, $cBot, 90
        )
        $g.FillPath($brush, $path)
        $brush.Dispose()

        $pen = New-Object System.Drawing.Pen($cfg.Border, 1)
        $g.DrawPath($pen, $path)
        $pen.Dispose()
        $path.Dispose()

        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = [System.Drawing.StringAlignment]::Center
        $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
        $textBrush = New-Object System.Drawing.SolidBrush($sender.ForeColor)
        $g.DrawString($sender.Text, $sender.Font, $textBrush, (New-Object System.Drawing.RectangleF(0, 0, $sender.Width, $sender.Height)), $sf)
        $textBrush.Dispose()
        $sf.Dispose()
    })
}

$script:BgBitmap = $null
function Get-AmbientGlassBitmap {
    param([int]$Width, [int]$Height)
    $w = [math]::Max(1, $Width)
    $h = [math]::Max(1, $Height)
    if ($null -ne $script:BgBitmap -and $script:BgBitmap.Width -eq $w -and $script:BgBitmap.Height -eq $h) {
        return $script:BgBitmap
    }
    if ($null -ne $script:BgBitmap) { $script:BgBitmap.Dispose() }
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        Paint-AmbientGlassBackground $g $w $h
    } finally {
        $g.Dispose()
    }
    $script:BgBitmap = $bmp
    return $script:BgBitmap
}

Enable-DoubleBuffer $Form
$Form.Add_Paint({
    param($sender, $e)
    $bmp = Get-AmbientGlassBitmap $sender.ClientSize.Width $sender.ClientSize.Height
    $e.Graphics.DrawImageUnscaled($bmp, 0, 0)
})
$Form.Add_FormClosed({
    if ($null -ne $script:BgBitmap) {
        $script:BgBitmap.Dispose()
        $script:BgBitmap = $null
    }
})

try {
    Add-Type -Namespace Win32 -Name DwmHelper -MemberDefinition @"
[System.Runtime.InteropServices.DllImport("dwmapi.dll")]
public static extern int DwmSetWindowAttribute(System.IntPtr hwnd, int attr, ref int attrValue, int attrSize);
"@ -ErrorAction SilentlyContinue
    $Form.Add_HandleCreated({
        try {
            $cornerPref = 2
            [void][Win32.DwmHelper]::DwmSetWindowAttribute($Form.Handle, 33, [ref]$cornerPref, 4)
            $captionColor = 0x00FCF2EB
            [void][Win32.DwmHelper]::DwmSetWindowAttribute($Form.Handle, 35, [ref]$captionColor, 4)
        } catch {}
    })
} catch {}

$Header = New-Object System.Windows.Forms.Panel
$Header.Location = New-Object System.Drawing.Point(20, 14)
$Header.Size = New-Object System.Drawing.Size(650, 76)
Add-GlassCardStyle $Header ([System.Drawing.Color]::FromArgb(0, 122, 255)) 18 $false
$Header.Add_Paint({
    param($sender, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $dots = @(
        @{ X = 16; Color = [System.Drawing.Color]::FromArgb(255, 95, 87) },
        @{ X = 33; Color = [System.Drawing.Color]::FromArgb(254, 188, 46) },
        @{ X = 50; Color = [System.Drawing.Color]::FromArgb(40, 200, 64) }
    )
    foreach ($dot in $dots) {
        $b = New-Object System.Drawing.SolidBrush($dot.Color)
        $g.FillEllipse($b, $dot.X, 32, 11, 11)
        $b.Dispose()
        $p = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(28, 0, 0, 0), 1)
        $g.DrawEllipse($p, $dot.X, 32, 11, 11)
        $p.Dispose()
    }
    $iconRect = New-RoundedPath 72 17 42 42 12
    $iconBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.RectangleF(72, 17, 42, 42)),
        [System.Drawing.Color]::FromArgb(69, 173, 255),
        [System.Drawing.Color]::FromArgb(0, 81, 200),
        135
    )
    $g.FillPath($iconBrush, $iconRect)
    $iconBrush.Dispose()
    $iconPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(165, 255, 255, 255), 1.2)
    $g.DrawPath($iconPen, $iconRect)
    $iconPen.Dispose()
    $iconRect.Dispose()

    $whiteTile = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(245, 255, 255, 255))
    $orangeTile = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 146, 54))
    for ($row = 0; $row -lt 3; $row++) {
        for ($col = 0; $col -lt 3; $col++) {
            $tx = 82 + ($col * 8)
            $ty = 27 + ($row * 8)
            $tilePath = New-RoundedPath $tx $ty 6 6 1.5
            if ($row -eq 0 -and $col -eq 2) {
                $g.FillPath($orangeTile, $tilePath)
            } else {
                $g.FillPath($whiteTile, $tilePath)
            }
            $tilePath.Dispose()
        }
    }
    $whiteTile.Dispose()
    $orangeTile.Dispose()

    $pillRect = New-RoundedPath 464 21 170 32 16
    $pillBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(225, 236, 245, 255))
    $g.FillPath($pillBrush, $pillRect)
    $pillBrush.Dispose()
    $pillPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(185, 186, 214, 248), 1)
    $g.DrawPath($pillPen, $pillRect)
    $pillPen.Dispose()
    $pillRect.Dispose()
})
$Form.Controls.Add($Header)

$Title = New-Object System.Windows.Forms.Label
$Title.Text = "Inventaris Tim IT"
$Title.Location = New-Object System.Drawing.Point(124, 14)
$Title.Size = New-Object System.Drawing.Size(330, 28)
$Title.BackColor = [System.Drawing.Color]::Transparent
$Title.ForeColor = [System.Drawing.Color]::FromArgb(22, 34, 56)
$Title.Font = $FontTitle
$Header.Controls.Add($Title)

$SubTitle = New-Object System.Windows.Forms.Label
$SubTitle.Text = "PC: $Hostname  •  Pencatatan aset tim IT"
$SubTitle.Location = New-Object System.Drawing.Point(125, 44)
$SubTitle.Size = New-Object System.Drawing.Size(330, 20)
$SubTitle.BackColor = [System.Drawing.Color]::Transparent
$SubTitle.ForeColor = [System.Drawing.Color]::FromArgb(88, 106, 133)
$Header.Controls.Add($SubTitle)

$ServerStatus = New-Object System.Windows.Forms.Label
$ServerStatus.Text = "● Server: belum dicek"
$ServerStatus.Location = New-Object System.Drawing.Point(468, 24)
$ServerStatus.Size = New-Object System.Drawing.Size(162, 26)
$ServerStatus.BackColor = [System.Drawing.Color]::Transparent
$ServerStatus.ForeColor = [System.Drawing.Color]::FromArgb(75, 94, 120)
$ServerStatus.Font = $FontBold
$ServerStatus.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$Header.Controls.Add($ServerStatus)

function New-GlassSectionCard {
    param(
        [int]$Number,
        [string]$Title,
        [int]$Y,
        [int]$Height,
        [System.Drawing.Color]$Accent,
        [System.Drawing.Color]$BadgeBg
    )
    $Panel = New-Object System.Windows.Forms.Panel
    $Panel.Location = New-Object System.Drawing.Point(20, $Y)
    $Panel.Size = New-Object System.Drawing.Size(650, $Height)
    Add-GlassCardStyle $Panel $Accent 15 $true
    $Form.Controls.Add($Panel)

    $Badge = New-Object System.Windows.Forms.Label
    $Badge.Text = [string]$Number
    $Badge.Location = New-Object System.Drawing.Point(16, 11)
    $Badge.Size = New-Object System.Drawing.Size(24, 22)
    $Badge.BackColor = $BadgeBg
    $Badge.ForeColor = $Accent
    $Badge.Font = $FontBold
    $Badge.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    Set-RoundedRegion $Badge 7
    $Panel.Controls.Add($Badge)

    $SectionTitle = New-Object System.Windows.Forms.Label
    $SectionTitle.Text = $Title
    $SectionTitle.Location = New-Object System.Drawing.Point(48, 11)
    $SectionTitle.Size = New-Object System.Drawing.Size(340, 22)
    $SectionTitle.BackColor = [System.Drawing.Color]::Transparent
    $SectionTitle.ForeColor = $Accent
    $SectionTitle.Font = $FontSection
    $SectionTitle.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
    $Panel.Controls.Add($SectionTitle)

    return $Panel
}

function Add-Label($Text, $Y, $X = 20, $Width = 500, $Parent = $Form) {
    $Label = New-Object System.Windows.Forms.Label
    $Label.Text = $Text
    $Label.AutoSize = $false
    $Label.Location = New-Object System.Drawing.Point($X, $Y)
    $Label.Size = New-Object System.Drawing.Size($Width, 20)
    $Label.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
    $Label.BackColor = [System.Drawing.Color]::Transparent
    $Label.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
    $Label.Font = $FontBold
    $Parent.Controls.Add($Label)
    return $Label
}

function Add-TextBox($Y, $Text = "", $X = 20, $Width = 500, $Parent = $Form) {
    $Control = New-Object System.Windows.Forms.TextBox
    $Control.Location = New-Object System.Drawing.Point($X, $Y)
    $Control.Size = New-Object System.Drawing.Size($Width, 25)
    $Control.Text = $Text
    $Control.BorderStyle = "FixedSingle"
    $Control.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
    $Control.BackColor = [System.Drawing.Color]::FromArgb(250, 252, 255)
    $Control.ForeColor = [System.Drawing.Color]::FromArgb(23, 35, 58)
    $Parent.Controls.Add($Control)
    return $Control
}

function New-PeripheralSection($Number, $Title, $Accent, $CardColor) {
    $Group = New-GlassSectionCard $Number $Title 0 96 $Accent $CardColor

    $AvailableLabel = New-Object System.Windows.Forms.Label
    $AvailableLabel.Text = "Ada $($Title.ToLowerInvariant())?"
    $AvailableLabel.Location = New-Object System.Drawing.Point(16, 40)
    $AvailableLabel.Size = New-Object System.Drawing.Size(290, 18)
    $AvailableLabel.BackColor = [System.Drawing.Color]::Transparent
    $AvailableLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
    $AvailableLabel.Font = $FontBold
    $Group.Controls.Add($AvailableLabel)

    $Available = New-Object System.Windows.Forms.ComboBox
    $Available.Location = New-Object System.Drawing.Point(16, 60)
    $Available.Size = New-Object System.Drawing.Size(290, 25)
    $Available.DropDownStyle = "DropDownList"
    $Available.FlatStyle = "Flat"
    $Available.BackColor = [System.Drawing.Color]::FromArgb(250, 252, 255)
    $Available.Items.AddRange(@("Tidak", "Ya"))
    $Available.SelectedIndex = 0
    $Group.Controls.Add($Available)

    $CountLabel = New-Object System.Windows.Forms.Label
    $CountLabel.Text = "Jumlah $($Title.ToLowerInvariant())"
    $CountLabel.Location = New-Object System.Drawing.Point(322, 40)
    $CountLabel.Size = New-Object System.Drawing.Size(304, 18)
    $CountLabel.BackColor = [System.Drawing.Color]::Transparent
    $CountLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
    $CountLabel.Font = $FontBold
    $CountLabel.Visible = $false
    $Group.Controls.Add($CountLabel)

    $CountSelect = New-Object System.Windows.Forms.ComboBox
    $CountSelect.Location = New-Object System.Drawing.Point(322, 60)
    $CountSelect.Size = New-Object System.Drawing.Size(304, 25)
    $CountSelect.DropDownStyle = "DropDownList"
    $CountSelect.FlatStyle = "Flat"
    $CountSelect.BackColor = [System.Drawing.Color]::FromArgb(250, 252, 255)
    $CountSelect.Visible = $false
    $CountSelect.Items.AddRange(@(
        "1 $($Title.ToLowerInvariant())", "2 $($Title.ToLowerInvariant())",
        "3 $($Title.ToLowerInvariant())", "4 $($Title.ToLowerInvariant())",
        "5 $($Title.ToLowerInvariant())"
    ))
    $CountSelect.SelectedIndex = 0
    $CountSelect.Enabled = $false
    $Group.Controls.Add($CountSelect)

    $Rows = @()
    $Models = @()
    $Years = @()
    $Conditions = @()
    for ($Index = 0; $Index -lt 5; $Index++) {
        $RowPanel = New-Object System.Windows.Forms.Panel
        $RowPanel.Location = New-Object System.Drawing.Point(16, (98 + ($Index * 92)))
        $RowPanel.Size = New-Object System.Drawing.Size(614, 86)
        $RowPanel.BackColor = [System.Drawing.Color]::FromArgb(244, 248, 254)
        $RowPanel.Visible = $false
        Enable-DoubleBuffer $RowPanel
        $RowPanel.Add_Paint({
            param($sender, $e)
            $g = $e.Graphics
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $p = New-RoundedPath 0.5 0.5 ($sender.Width - 2) ($sender.Height - 2) 10
            $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(215, 227, 243), 1)
            $g.DrawPath($pen, $p)
            $pen.Dispose()
            $p.Dispose()
        })
        $Group.Controls.Add($RowPanel)

        $RowTitle = New-Object System.Windows.Forms.Label
        $RowTitle.Text = "$Title $($Index + 1)"
        $RowTitle.Location = New-Object System.Drawing.Point(12, 6)
        $RowTitle.Size = New-Object System.Drawing.Size(590, 18)
        $RowTitle.BackColor = [System.Drawing.Color]::Transparent
        $RowTitle.ForeColor = $Accent
        $RowTitle.Font = $FontBold
        $RowPanel.Controls.Add($RowTitle)

        $ModelLabel = New-Object System.Windows.Forms.Label
        $ModelLabel.Text = "Model"
        $ModelLabel.Location = New-Object System.Drawing.Point(12, 26)
        $ModelLabel.Size = New-Object System.Drawing.Size(250, 18)
        $ModelLabel.BackColor = [System.Drawing.Color]::Transparent
        $ModelLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
        $RowPanel.Controls.Add($ModelLabel)

        $YearLabel = New-Object System.Windows.Forms.Label
        $YearLabel.Text = "Tahun inventaris"
        $YearLabel.Location = New-Object System.Drawing.Point(272, 26)
        $YearLabel.Size = New-Object System.Drawing.Size(100, 18)
        $YearLabel.BackColor = [System.Drawing.Color]::Transparent
        $YearLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
        $RowPanel.Controls.Add($YearLabel)

        $ConditionLabel = New-Object System.Windows.Forms.Label
        $ConditionLabel.Text = "Kondisi barang"
        $ConditionLabel.Location = New-Object System.Drawing.Point(382, 26)
        $ConditionLabel.Size = New-Object System.Drawing.Size(220, 18)
        $ConditionLabel.BackColor = [System.Drawing.Color]::Transparent
        $ConditionLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
        $RowPanel.Controls.Add($ConditionLabel)

        $Model = New-Object System.Windows.Forms.TextBox
        $Model.Location = New-Object System.Drawing.Point(12, 45)
        $Model.Size = New-Object System.Drawing.Size(250, 24)
        $Model.BorderStyle = "FixedSingle"
        $Model.BackColor = [System.Drawing.Color]::White
        $Model.MaxLength = 120
        $RowPanel.Controls.Add($Model)

        $Year = New-Object System.Windows.Forms.TextBox
        $Year.Location = New-Object System.Drawing.Point(272, 45)
        $Year.Size = New-Object System.Drawing.Size(100, 24)
        $Year.BorderStyle = "FixedSingle"
        $Year.BackColor = [System.Drawing.Color]::White
        $Year.Text = [string]$CurrentYear
        $RowPanel.Controls.Add($Year)

        $Condition = New-Object System.Windows.Forms.ComboBox
        $Condition.Location = New-Object System.Drawing.Point(382, 45)
        $Condition.Size = New-Object System.Drawing.Size(218, 24)
        $Condition.DropDownStyle = "DropDownList"
        $Condition.FlatStyle = "Flat"
        $Condition.BackColor = [System.Drawing.Color]::White
        $Condition.Items.AddRange(@("Pilih kondisi", "Baik", "Perlu Perbaikan", "Rusak"))
        $Condition.SelectedIndex = 0
        $RowPanel.Controls.Add($Condition)

        $Rows += $RowPanel
        $Models += $Model
        $Years += $Year
        $Conditions += $Condition
    }

    return [pscustomobject]@{
        Group = $Group
        Available = $Available
        CountLabel = $CountLabel
        CountSelect = $CountSelect
        Rows = $Rows
        Models = $Models
        Years = $Years
        Conditions = $Conditions
    }
}

$LocationSection = New-GlassSectionCard 1 "Lokasi dan identitas PC" 104 106 ([System.Drawing.Color]::FromArgb(0, 122, 255)) ([System.Drawing.Color]::FromArgb(232, 243, 255))

$BuildingLabel = New-Object System.Windows.Forms.Label
$BuildingLabel.Text = "Lokasi gedung *"
$BuildingLabel.Location = New-Object System.Drawing.Point(16, 40)
$BuildingLabel.Size = New-Object System.Drawing.Size(190, 18)
$BuildingLabel.BackColor = [System.Drawing.Color]::Transparent
$BuildingLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
$BuildingLabel.Font = $FontBold
$LocationSection.Controls.Add($BuildingLabel)

$RoomsByBuilding = [ordered]@{
    "POLIKLINIK" = @(
        "MAWAR", "THT", "GIGI", "OBGYN", "BEDAH", "JANTUNG 2", "BEDAH SARAF", "SARAF",
        "ANAK 1", "JANTUNG 1", "DALAM1", "DALAM2", "GERIATRI", "KULIT", "FISIOTERAPI",
        "ANAK 2", "REHAB MEDIK", "ORTHOPEDI", "MELATI", "DOTS", "THALASEMIA",
        "HEMODIALISA", "TB RO", "IGD"
    )
    "RUANG RAWAT INAP" = @(
        "GINCU 1", "GINCU 2", "GINCU 3", "GINCU 4", "NICU", "MANALAGI 1", "MANALAGI 2",
        "CENGKIR 1", "CENGKIR 2", "CENGKIR 3", "ARUMANIS", "KK1", "KK2", "KK3", "GOLEK"
    )
    "FARMASI" = @(
        "DEPO RANAP", "DEPO RAJAL", "DEPO IGD", "DEPO GUDANG", "DEPO IBS"
    )
    "UNIT" = @(
        "JKN", "PMKP", "PKRS", "KOMPER", "KOMDIK", "IPSRS", "RT", "IT", "GIZI", "LAUNDRY", "PPI"
    )
    "KASIR" = @(
        "KASIR RAJAL", "KASIR RANAP"
    )
    "PENDAFTARAN" = @(
        "PENDAFTARAN RANAP", "PENDAFTARAN IGD", "PENDAFTARAN RAJAL & APM", "MEDREK KANTOR"
    )
    "MANAGEMEN" = @(
        "DIREKTUR", "WADIRUM YAN KEU", "UMPEG & DIKLAT", "PPH", "KEUANGAN",
        "PENUNJANG MEDIK", "PELAYANAN MEDIK", "BIDANG PERAWATAN"
    )
    "PENUNJANG MEDIK" = @(
        "IBS & RR", "LAB CENTRAL", "LAB IGD", "LAB PA", "CSSD", "CATH LAB",
        "RADIOLOGI SENTRAL", "RADIOLOGI IGD"
    )
    "LAINYA" = @(
        "SECURITY", "AMBULANS", "MORTUARY"
    )
}

$InBuilding = New-Object System.Windows.Forms.ComboBox
$InBuilding.Location = New-Object System.Drawing.Point(16, 60)
$InBuilding.Size = New-Object System.Drawing.Size(190, 26)
$InBuilding.DropDownStyle = "DropDownList"
$InBuilding.FlatStyle = "Flat"
$InBuilding.BackColor = [System.Drawing.Color]::FromArgb(250, 252, 255)
$InBuilding.Items.Add("Pilih lokasi gedung") | Out-Null
$InBuilding.Items.AddRange(@($RoomsByBuilding.Keys))
$InBuilding.SelectedIndex = 0
$LocationSection.Controls.Add($InBuilding)

$RoomLabel = New-Object System.Windows.Forms.Label
$RoomLabel.Text = "Nama ruangan *"
$RoomLabel.Location = New-Object System.Drawing.Point(226, 40)
$RoomLabel.Size = New-Object System.Drawing.Size(190, 18)
$RoomLabel.BackColor = [System.Drawing.Color]::Transparent
$RoomLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
$RoomLabel.Font = $FontBold
$LocationSection.Controls.Add($RoomLabel)

$InRoom = New-Object System.Windows.Forms.ComboBox
$InRoom.Location = New-Object System.Drawing.Point(226, 60)
$InRoom.Size = New-Object System.Drawing.Size(190, 26)
$InRoom.DropDownStyle = "DropDownList"
$InRoom.FlatStyle = "Flat"
$InRoom.BackColor = [System.Drawing.Color]::FromArgb(250, 252, 255)
$InRoom.Items.Add("Pilih lokasi gedung dahulu") | Out-Null
$InRoom.SelectedIndex = 0
$InRoom.Enabled = $false
$LocationSection.Controls.Add($InRoom)

$InBuilding.Add_SelectedIndexChanged({
    $InRoom.Items.Clear()
    $SelectedBuilding = [string]$InBuilding.SelectedItem
    if ($InBuilding.SelectedIndex -le 0 -or -not $RoomsByBuilding.Contains($SelectedBuilding)) {
        $InRoom.Items.Add("Pilih lokasi gedung dahulu") | Out-Null
        $InRoom.SelectedIndex = 0
        $InRoom.Enabled = $false
        return
    }
    $InRoom.Items.Add("Pilih ruangan") | Out-Null
    $InRoom.Items.AddRange(@($RoomsByBuilding[$SelectedBuilding]))
    $InRoom.SelectedIndex = 0
    $InRoom.Enabled = $true
})

$PcNameLabel = New-Object System.Windows.Forms.Label
$PcNameLabel.Text = "Nama PC"
$PcNameLabel.Location = New-Object System.Drawing.Point(436, 40)
$PcNameLabel.Size = New-Object System.Drawing.Size(190, 18)
$PcNameLabel.BackColor = [System.Drawing.Color]::Transparent
$PcNameLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
$PcNameLabel.Font = $FontBold
$LocationSection.Controls.Add($PcNameLabel)

$InPcName = New-Object System.Windows.Forms.TextBox
$InPcName.Location = New-Object System.Drawing.Point(436, 60)
$InPcName.Size = New-Object System.Drawing.Size(190, 26)
$InPcName.MaxLength = 100
$InPcName.Text = $PcName
$InPcName.BorderStyle = "FixedSingle"
$InPcName.BackColor = [System.Drawing.Color]::FromArgb(250, 252, 255)
$InPcName.ForeColor = [System.Drawing.Color]::FromArgb(23, 35, 58)
$InPcName.Font = New-Object System.Drawing.Font("Segoe UI", 9.5)
$LocationSection.Controls.Add($InPcName)

$PcSection = New-GlassSectionCard 2 "Spesifikasi PC" 222 276 ([System.Drawing.Color]::FromArgb(224, 107, 18)) ([System.Drawing.Color]::FromArgb(255, 242, 228))

Add-Label "Merk/model PC" 40 16 290 $PcSection | Out-Null
$InPcModel = Add-TextBox 60 $PcModel 16 290 $PcSection
$InPcModel.MaxLength = 120

Add-Label "Tahun inventaris" 40 322 304 $PcSection | Out-Null
$InPcYear = Add-TextBox 60 ([string]$CurrentYear) 322 304 $PcSection

Add-Label "Processor" 98 16 290 $PcSection | Out-Null
$InPcProcessor = Add-TextBox 118 $PcProcessor 16 290 $PcSection
$InPcProcessor.MaxLength = 150

Add-Label "RAM" 98 322 304 $PcSection | Out-Null
$InPcRam = Add-TextBox 118 $PcRam 322 304 $PcSection
$InPcRam.MaxLength = 40

Add-Label "Hardisk/SSD (Storage)" 156 16 610 $PcSection | Out-Null
$InPcStorage = Add-TextBox 176 $PcStorage 16 610 $PcSection
$InPcStorage.MaxLength = 150

$PcDetectionButton = New-Object System.Windows.Forms.Button
$PcDetectionButton.Text = "Deteksi PC & Monitor"
$PcDetectionButton.Location = New-Object System.Drawing.Point(322, 228)
$PcDetectionButton.Size = New-Object System.Drawing.Size(172, 32)
$PcDetectionButton.ForeColor = [System.Drawing.Color]::FromArgb(24, 74, 140)
$PcDetectionButton.Font = $FontBold
Add-GlassButtonPaint $PcDetectionButton ([System.Drawing.Color]::FromArgb(255, 255, 255)) ([System.Drawing.Color]::FromArgb(236, 244, 255)) ([System.Drawing.Color]::FromArgb(182, 206, 234)) 10
$PcSection.Controls.Add($PcDetectionButton)

$PcDetectionStatus = New-Object System.Windows.Forms.Label
$PcDetectionStatus.Text = "Mendeteksi PC..."
$PcDetectionStatus.Location = New-Object System.Drawing.Point(502, 232)
$PcDetectionStatus.Size = New-Object System.Drawing.Size(128, 24)
$PcDetectionStatus.BackColor = [System.Drawing.Color]::Transparent
$PcDetectionStatus.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
$PcDetectionStatus.ForeColor = [System.Drawing.Color]::FromArgb(80, 90, 105)
$PcSection.Controls.Add($PcDetectionStatus)

$ConditionLabel = New-Object System.Windows.Forms.Label
$ConditionLabel.Text = "Kondisi PC *"
$ConditionLabel.Location = New-Object System.Drawing.Point(16, 210)
$ConditionLabel.Size = New-Object System.Drawing.Size(290, 18)
$ConditionLabel.BackColor = [System.Drawing.Color]::Transparent
$ConditionLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 58, 82)
$ConditionLabel.Font = $FontBold
$PcSection.Controls.Add($ConditionLabel)
$InCondition = New-Object System.Windows.Forms.ComboBox
$InCondition.Location = New-Object System.Drawing.Point(16, 230)
$InCondition.Size = New-Object System.Drawing.Size(290, 26)
$InCondition.DropDownStyle = "DropDownList"
$InCondition.FlatStyle = "Flat"
$InCondition.BackColor = [System.Drawing.Color]::FromArgb(250, 252, 255)
$InCondition.Items.AddRange(@("Baik", "Perlu Perbaikan", "Rusak"))
$InCondition.SelectedIndex = 0
$PcSection.Controls.Add($InCondition)

$MonitorSection = New-GlassSectionCard 3 "Monitor" 510 100 ([System.Drawing.Color]::FromArgb(0, 122, 255)) ([System.Drawing.Color]::FromArgb(234, 243, 255))

Add-Label "Model monitor" 40 16 290 $MonitorSection | Out-Null
$InMonitorModel = Add-TextBox 60 $MonitorModel 16 290 $MonitorSection

Add-Label "Tahun inventaris" 40 322 304 $MonitorSection | Out-Null
$InMonitorYear = Add-TextBox 60 ([string]$CurrentYear) 322 304 $MonitorSection

$PrinterSection = New-PeripheralSection 4 "Printer" ([System.Drawing.Color]::FromArgb(224, 107, 18)) ([System.Drawing.Color]::FromArgb(255, 242, 228))
$ScannerSection = New-PeripheralSection 5 "Scanner" ([System.Drawing.Color]::FromArgb(0, 122, 255)) ([System.Drawing.Color]::FromArgb(234, 243, 255))

$NotesSection = New-GlassSectionCard 6 "Catatan" 0 112 ([System.Drawing.Color]::FromArgb(224, 107, 18)) ([System.Drawing.Color]::FromArgb(255, 242, 228))
$InNotes = Add-TextBox 42 "" 16 614 $NotesSection
$InNotes.Multiline = $true
$InNotes.Height = 54

$CheckServerButton = New-Object System.Windows.Forms.Button
$CheckServerButton.Text = "Cek Server"
$CheckServerButton.Location = New-Object System.Drawing.Point(20, 0)
$CheckServerButton.Size = New-Object System.Drawing.Size(146, 42)
$CheckServerButton.ForeColor = [System.Drawing.Color]::White
$CheckServerButton.Font = $FontBold
Add-GlassButtonPaint $CheckServerButton ([System.Drawing.Color]::FromArgb(255, 150, 58)) ([System.Drawing.Color]::FromArgb(224, 107, 18)) ([System.Drawing.Color]::FromArgb(204, 94, 12)) 11
$Form.Controls.Add($CheckServerButton)

$SaveButton = New-Object System.Windows.Forms.Button
$SaveButton.Text = "SIMPAN KE EXCEL SERVER"
$SaveButton.Location = New-Object System.Drawing.Point(178, 0)
$SaveButton.Size = New-Object System.Drawing.Size(492, 42)
$SaveButton.Font = $FontBold
$SaveButton.ForeColor = [System.Drawing.Color]::White
Add-GlassButtonPaint $SaveButton ([System.Drawing.Color]::FromArgb(45, 149, 255)) ([System.Drawing.Color]::FromArgb(0, 107, 230)) ([System.Drawing.Color]::FromArgb(0, 92, 206)) 11
$Form.Controls.Add($SaveButton)

$CreditPanel = New-Object System.Windows.Forms.Panel
$CreditPanel.Location = New-Object System.Drawing.Point(20, 0)
$CreditPanel.Size = New-Object System.Drawing.Size(650, 38)
Add-GlassCardStyle $CreditPanel ([System.Drawing.Color]::FromArgb(0, 122, 255)) 19 $false
$Form.Controls.Add($CreditPanel)

$CreditLabel = New-Object System.Windows.Forms.Label
$CreditLabel.Text = "From wild ideas to working solutions $([char]0x2014) crafted with $([char]0x2665) by IT TEAM $([char]0x00B7) 2026"
$CreditLabel.Dock = "Fill"
$CreditLabel.BackColor = [System.Drawing.Color]::Transparent
$CreditLabel.ForeColor = [System.Drawing.Color]::FromArgb(52, 74, 108)
$CreditLabel.Font = $FontBold
$CreditLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$CreditPanel.Controls.Add($CreditLabel)

function Update-FormLayout {
    foreach ($Section in @($PrinterSection, $ScannerSection)) {
        $IsAvailable = ([string]$Section.Available.SelectedItem -eq "Ya")
        $Section.CountSelect.Enabled = $IsAvailable
        $Section.CountLabel.Visible = $IsAvailable
        $Section.CountSelect.Visible = $IsAvailable
        $VisibleRows = if ($IsAvailable) { $Section.CountSelect.SelectedIndex + 1 } else { 0 }

        for ($Row = 0; $Row -lt $Section.Rows.Count; $Row++) {
            $Section.Rows[$Row].Visible = ($Row -lt $VisibleRows)
            if (-not $IsAvailable) {
                $Section.Models[$Row].Text = ""
                $Section.Years[$Row].Text = [string]$CurrentYear
                $Section.Conditions[$Row].SelectedIndex = 0
            }
        }

        $Section.Group.Height = if ($VisibleRows -gt 0) { 102 + ($VisibleRows * 92) } else { 96 }
    }

    $PrinterSection.Group.Top = $MonitorSection.Bottom + 14
    $ScannerSection.Group.Top = $PrinterSection.Group.Top + $PrinterSection.Group.Height + 14
    $NotesSection.Top = $ScannerSection.Group.Top + $ScannerSection.Group.Height + 14
    $CheckServerButton.Top = $NotesSection.Bottom + 16
    $SaveButton.Top = $CheckServerButton.Top
    $CreditPanel.Top = $SaveButton.Bottom + 14
    $Form.AutoScrollMinSize = New-Object System.Drawing.Size(0, ($CreditPanel.Bottom + 24))
}

$PrinterSection.Available.Add_SelectedIndexChanged({ Update-FormLayout })
$PrinterSection.CountSelect.Add_SelectedIndexChanged({ Update-FormLayout })
$ScannerSection.Available.Add_SelectedIndexChanged({ Update-FormLayout })
$ScannerSection.CountSelect.Add_SelectedIndexChanged({ Update-FormLayout })
Update-FormLayout

$CheckServerButton.Add_Click({
    $CheckServerButton.Enabled = $false
    $ServerStatus.Text = "● Server: memeriksa..."
    $ServerStatus.ForeColor = [System.Drawing.Color]::FromArgb(0, 102, 220)
    try {
        $null = Invoke-RestMethod -Uri $ApiUrl -Method Get -TimeoutSec 3
        $ServerStatus.Text = "● Server: terhubung"
        $ServerStatus.ForeColor = [System.Drawing.Color]::FromArgb(22, 131, 93)
    } catch {
        $ServerStatus.Text = "● Server: tidak terjangkau"
        $ServerStatus.ForeColor = [System.Drawing.Color]::FromArgb(195, 55, 65)
    } finally {
        $CheckServerButton.Enabled = $true
    }
})

$PcDetectionButton.Add_Click({
    $PcDetectionButton.Enabled = $false
    $PcDetectionStatus.Text = "Mendeteksi identitas dan spesifikasi PC..."
    $PcDetectionStatus.ForeColor = [System.Drawing.Color]::FromArgb(80, 90, 105)
    try {
        $HardwareInfo = Get-DetectedPcInformation
        if ($HardwareInfo.Success) {
            $InPcName.Text = $HardwareInfo.PcName
            $InPcModel.Text = $HardwareInfo.PcModel
            $InPcProcessor.Text = $HardwareInfo.PcProcessor
            $InPcRam.Text = $HardwareInfo.PcRam
            $InPcStorage.Text = $HardwareInfo.PcStorage
            $InMonitorModel.Text = $HardwareInfo.MonitorModel
            $PcDetectionStatus.Text = "PC terdeteksi"
            $PcDetectionStatus.ForeColor = [System.Drawing.Color]::FromArgb(34, 125, 74)
        } else {
            $PcDetectionStatus.Text = "Gagal membaca data PC."
            $PcDetectionStatus.ForeColor = [System.Drawing.Color]::FromArgb(180, 55, 55)
            [System.Windows.Forms.MessageBox]::Show(
                "Data PC tidak dapat dibaca.`n$($HardwareInfo.ErrorMessage)",
                "Deteksi PC gagal",
                "OK",
                "Warning"
            )
        }
    } finally {
        $PcDetectionButton.Enabled = $true
    }
})

$SaveButton.Add_Click({
    if ([string]$InBuilding.SelectedItem -eq "Pilih lokasi gedung" -or
        [string]::IsNullOrWhiteSpace([string]$InBuilding.SelectedItem) -or
        -not $InRoom.Enabled -or
        [string]$InRoom.SelectedItem -in @("", "Pilih ruangan", "Pilih lokasi gedung dahulu") -or
        [string]::IsNullOrWhiteSpace([string]$InRoom.SelectedItem)) {
        [System.Windows.Forms.MessageBox]::Show(
            "Pilih lokasi gedung dan ruangan.",
            "Peringatan",
            "OK",
            "Warning"
        )
        return
    }

    $PcYear = 0
    $MonitorYear = 0
    if (-not [int]::TryParse($InPcYear.Text.Trim(), [ref]$PcYear) -or $PcYear -lt 2005 -or $PcYear -gt 9999) {
        [System.Windows.Forms.MessageBox]::Show("Tahun inventaris PC tidak valid.", "Peringatan", "OK", "Warning")
        return
    }
    if (-not [int]::TryParse($InMonitorYear.Text.Trim(), [ref]$MonitorYear) -or $MonitorYear -lt 2005 -or $MonitorYear -gt 9999) {
        [System.Windows.Forms.MessageBox]::Show("Tahun inventaris monitor tidak valid.", "Peringatan", "OK", "Warning")
        return
    }

    $Printers = @()
    if ([string]$PrinterSection.Available.SelectedItem -eq "Ya") {
        $PrinterCount = $PrinterSection.CountSelect.SelectedIndex + 1
        for ($Row = 0; $Row -lt $PrinterCount; $Row++) {
            if ([string]::IsNullOrWhiteSpace($PrinterSection.Models[$Row].Text)) {
                [System.Windows.Forms.MessageBox]::Show("Model printer $($Row + 1) wajib diisi.", "Peringatan", "OK", "Warning")
                return
            }
            $Year = 0
            if (-not [int]::TryParse($PrinterSection.Years[$Row].Text.Trim(), [ref]$Year) -or $Year -lt 2005 -or $Year -gt 9999) {
                [System.Windows.Forms.MessageBox]::Show("Tahun inventaris printer $($Row + 1) tidak valid.", "Peringatan", "OK", "Warning")
                return
            }
            $Condition = [string]$PrinterSection.Conditions[$Row].SelectedItem
            if ($Condition -notin @("Baik", "Perlu Perbaikan", "Rusak")) {
                [System.Windows.Forms.MessageBox]::Show("Pilih kondisi printer $($Row + 1).", "Peringatan", "OK", "Warning")
                return
            }
            $Printers += [pscustomobject]@{
                model = $PrinterSection.Models[$Row].Text.Trim()
                year = $Year
                condition = $Condition
            }
        }
    }

    $Scanners = @()
    if ([string]$ScannerSection.Available.SelectedItem -eq "Ya") {
        $ScannerCount = $ScannerSection.CountSelect.SelectedIndex + 1
        for ($Row = 0; $Row -lt $ScannerCount; $Row++) {
            if ([string]::IsNullOrWhiteSpace($ScannerSection.Models[$Row].Text)) {
                [System.Windows.Forms.MessageBox]::Show("Model scanner $($Row + 1) wajib diisi.", "Peringatan", "OK", "Warning")
                return
            }
            $Year = 0
            if (-not [int]::TryParse($ScannerSection.Years[$Row].Text.Trim(), [ref]$Year) -or $Year -lt 2005 -or $Year -gt 9999) {
                [System.Windows.Forms.MessageBox]::Show("Tahun inventaris scanner $($Row + 1) tidak valid.", "Peringatan", "OK", "Warning")
                return
            }
            $Condition = [string]$ScannerSection.Conditions[$Row].SelectedItem
            if ($Condition -notin @("Baik", "Perlu Perbaikan", "Rusak")) {
                [System.Windows.Forms.MessageBox]::Show("Pilih kondisi scanner $($Row + 1).", "Peringatan", "OK", "Warning")
                return
            }
            $Scanners += [pscustomobject]@{
                model = $ScannerSection.Models[$Row].Text.Trim()
                year = $Year
                condition = $Condition
            }
        }
    }

    $PcSpecificationParts = @(
        if (-not [string]::IsNullOrWhiteSpace($InPcName.Text)) { "Nama PC: $($InPcName.Text.Trim())" }
        if (-not [string]::IsNullOrWhiteSpace($InPcProcessor.Text)) { "Processor: $($InPcProcessor.Text.Trim())" }
        if (-not [string]::IsNullOrWhiteSpace($InPcRam.Text)) { "RAM: $($InPcRam.Text.Trim())" }
        if (-not [string]::IsNullOrWhiteSpace($InPcStorage.Text)) { "Storage: $($InPcStorage.Text.Trim())" }
    )
    $Payload = [pscustomobject]@{
        building = [string]$InBuilding.SelectedItem
        room = ([string]$InRoom.SelectedItem).Trim()
        pcName = $InPcName.Text.Trim()
        pcModel = $InPcModel.Text.Trim()
        pcYear = $PcYear
        pcProcessor = $InPcProcessor.Text.Trim()
        pcRam = $InPcRam.Text.Trim()
        pcStorage = $InPcStorage.Text.Trim()
        pcSpecification = $PcSpecificationParts -join "`n"
        monitorModel = Get-OptionalText $InMonitorModel.Text
        monitorYear = $MonitorYear
        printers = $Printers
        scanners = $Scanners
        condition = [string]$InCondition.SelectedItem
        notes = Get-OptionalText $InNotes.Text
    }

    try {
        $SaveButton.Enabled = $false
        $SaveButton.Text = "MENGIRIM DATA..."
        $Json = $Payload | ConvertTo-Json -Depth 7 -Compress
        $Response = Invoke-RestMethod -Uri $ApiUrl -Method Post -ContentType "application/json; charset=utf-8" -Body ([System.Text.Encoding]::UTF8.GetBytes($Json)) -TimeoutSec 30
        $ServerStatus.Text = "● Server: tersimpan"
        $ServerStatus.ForeColor = [System.Drawing.Color]::FromArgb(22, 131, 93)
        [System.Windows.Forms.MessageBox]::Show(
            "Data berhasil dikirim ke server dan disimpan ke Excel.",
            "Sukses",
            "OK",
            "Information"
        )
        $Form.Close()
    } catch {
        [System.Windows.Forms.MessageBox]::Show(
            "Gagal menyimpan data ke server.`n$($_.Exception.Message)",
            "Error",
            "OK",
            "Error"
        )
    } finally {
        $SaveButton.Enabled = $true
        $SaveButton.Text = "SIMPAN KE EXCEL SERVER"
    }
})

$script:StartupDetectPs = $null
$script:StartupDetectAsync = $null
$script:StartupDetectTimer = $null
$Form.Add_Shown({
    $PcDetectionButton.Enabled = $false
    $detectBootstrap = @"
function Get-OptionalText { ${function:Get-OptionalText} }
function ConvertFrom-MonitorEdidBytes { ${function:ConvertFrom-MonitorEdidBytes} }
function Format-MonitorLabel { ${function:Format-MonitorLabel} }
function Get-DetectedPcInformation { ${function:Get-DetectedPcInformation} }
Get-DetectedPcInformation
"@
    $script:StartupDetectPs = [powershell]::Create()
    [void]$script:StartupDetectPs.AddScript($detectBootstrap)
    $script:StartupDetectAsync = $script:StartupDetectPs.BeginInvoke()

    $script:StartupDetectTimer = New-Object System.Windows.Forms.Timer
    $script:StartupDetectTimer.Interval = 120
    $script:StartupDetectTimer.Add_Tick({
        if ($null -eq $script:StartupDetectAsync -or -not $script:StartupDetectAsync.IsCompleted) { return }
        $script:StartupDetectTimer.Stop()
        try {
            $result = $script:StartupDetectPs.EndInvoke($script:StartupDetectAsync)
            $info = if ($result -and $result.Count -gt 0) { $result[0] } else { $null }
            if ($null -ne $info -and $info.Success) {
                if ([string]::IsNullOrWhiteSpace($InPcName.Text) -or $InPcName.Text -eq $env:COMPUTERNAME) { $InPcName.Text = $info.PcName }
                if ([string]::IsNullOrWhiteSpace($InPcModel.Text)) { $InPcModel.Text = $info.PcModel }
                if ([string]::IsNullOrWhiteSpace($InPcProcessor.Text)) { $InPcProcessor.Text = $info.PcProcessor }
                if ([string]::IsNullOrWhiteSpace($InPcRam.Text)) { $InPcRam.Text = $info.PcRam }
                if ([string]::IsNullOrWhiteSpace($InPcStorage.Text)) { $InPcStorage.Text = $info.PcStorage }
                if ([string]::IsNullOrWhiteSpace($InMonitorModel.Text)) { $InMonitorModel.Text = $info.MonitorModel }
                $PcDetectionStatus.Text = "PC terdeteksi"
                $PcDetectionStatus.ForeColor = [System.Drawing.Color]::FromArgb(22, 131, 93)
            } else {
                $PcDetectionStatus.Text = "Belum terdeteksi"
                $PcDetectionStatus.ForeColor = [System.Drawing.Color]::FromArgb(185, 55, 65)
            }
        } catch {
            $PcDetectionStatus.Text = "Belum terdeteksi"
            $PcDetectionStatus.ForeColor = [System.Drawing.Color]::FromArgb(185, 55, 65)
        } finally {
            $PcDetectionButton.Enabled = $true
            if ($null -ne $script:StartupDetectPs) { $script:StartupDetectPs.Dispose(); $script:StartupDetectPs = $null }
            if ($null -ne $script:StartupDetectTimer) { $script:StartupDetectTimer.Dispose(); $script:StartupDetectTimer = $null }
            $script:StartupDetectAsync = $null
        }
    })
    $script:StartupDetectTimer.Start()
})

[void]$Form.ShowDialog()
