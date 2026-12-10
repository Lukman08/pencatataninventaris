$ErrorActionPreference = "Stop"
$port = 8766
$script:specsCache = $null

function Send-Json {
    param([System.Net.Sockets.NetworkStream]$Stream, [int]$StatusCode, [string]$StatusText, $Value)
    $json = ConvertTo-Json -InputObject $Value -Compress -Depth 5
    $body = [System.Text.Encoding]::UTF8.GetBytes($json)
    $head = "HTTP/1.1 $StatusCode $StatusText`r`n" +
        "Content-Type: application/json; charset=utf-8`r`n" +
        "Content-Length: $($body.Length)`r`n" +
        "Cache-Control: no-store`r`n" +
        "Access-Control-Allow-Origin: *`r`n" +
        "Access-Control-Allow-Private-Network: true`r`n" +
        "Connection: close`r`n`r`n"
    $bytes = [System.Text.Encoding]::ASCII.GetBytes($head)
    $Stream.Write($bytes, 0, $bytes.Length)
    $Stream.Write($body, 0, $body.Length)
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
    } elseif ($model) {
        $model
    } else {
        $mfg
    }
    $sizeText = if ($Inches -gt 0) { "$([math]::Round($Inches, 0)) inch" } else { "" }
    if ($modelName -and $sizeText) { return "$modelName ($sizeText)" }
    if ($modelName) { return $modelName }
    if ($sizeText) { return "Monitor ($sizeText)" }
    return ""
}

function Get-DetectedMonitorText {
    $labels = New-Object System.Collections.Generic.List[string]
    try {
        $basicParamsByInstance = @{}
        foreach ($param in @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams -ErrorAction SilentlyContinue)) {
            if ($param -and $param.InstanceName) {
                $basicParamsByInstance[$param.InstanceName] = $param
            }
        }

        foreach ($monitor in @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue)) {
            $manufacturer = (($monitor.ManufacturerName | Where-Object { $_ -ne 0 }) | ForEach-Object { [char]$_ }) -join ""
            $name = (($monitor.UserFriendlyName | Where-Object { $_ -ne 0 }) | ForEach-Object { [char]$_ }) -join ""
            $inches = 0
            $param = if ($monitor.InstanceName) { $basicParamsByInstance[$monitor.InstanceName] } else { $null }
            if ($null -ne $param -and [double]$param.MaxHorizontalImageSize -gt 0 -and [double]$param.MaxVerticalImageSize -gt 0) {
                $inches = [math]::Sqrt(
                    ([double]$param.MaxHorizontalImageSize * [double]$param.MaxHorizontalImageSize) +
                    ([double]$param.MaxVerticalImageSize * [double]$param.MaxVerticalImageSize)
                ) / 2.54
            }
            $label = Format-MonitorLabel -Manufacturer $manufacturer -Name $name -Inches $inches
            if ($label) { $labels.Add($label) }
        }
    } catch {}

    if ($labels.Count -eq 0) {
        try {
            $pnpMonitors = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='Monitor' AND Status='OK'" -ErrorAction SilentlyContinue)
            foreach ($pnp in $pnpMonitors) {
                if (-not $pnp.PNPDeviceID) { continue }
                $regPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($pnp.PNPDeviceID)\Device Parameters"
                $edidProp = Get-ItemProperty -LiteralPath $regPath -Name "EDID" -ErrorAction SilentlyContinue
                $parsed = if ($edidProp -and $edidProp.EDID) { ConvertFrom-MonitorEdidBytes -Edid ([byte[]]$edidProp.EDID) } else { $null }
                if ($null -ne $parsed) {
                    $fallbackName = if ($parsed.Name) { $parsed.Name } elseif ($pnp.Name -and $pnp.Name -notmatch "Generic") { $pnp.Name } else { "" }
                    $label = Format-MonitorLabel -Manufacturer $parsed.Manufacturer -Name $fallbackName -Inches $parsed.Inches
                    if ($label) { $labels.Add($label) }
                } elseif ($pnp.Name -and $pnp.Name -notmatch "Generic") {
                    $labels.Add($pnp.Name.Trim())
                }
            }
        } catch {}
    }

    $detected = ($labels | Select-Object -Unique) -join "; "
    if ([string]::IsNullOrWhiteSpace($detected)) {
        try {
            $desktopMonitors = @(
                Get-CimInstance -ClassName Win32_DesktopMonitor -ErrorAction SilentlyContinue |
                    Where-Object { -not [string]::IsNullOrWhiteSpace($_.Name) -and $_.Name -notmatch "Generic" } |
                    ForEach-Object { $_.Name.Trim() } |
                    Select-Object -Unique
            )
            $detected = $desktopMonitors -join "; "
        } catch {}
    }
    if ($detected.Length -gt 120) {
        $detected = $detected.Substring(0, 120).Trim()
    }
    return $detected
}

try {
    Get-CimInstance -ClassName Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object {
            $_.ProcessId -ne $PID -and (
                $_.CommandLine -like "*\deteksi-pc.ps1*" -or
                $_.CommandLine -like "*/api/client-detector*"
            )
        } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
} catch {}

$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $port)
$listener.Start()

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        $client.NoDelay = $true
        $stream = $null
        try {
            $stream = $client.GetStream()
            $buffer = New-Object byte[] 16384
            $read = $stream.Read($buffer, 0, $buffer.Length)
            if ($read -le 0) { continue }

            $request = [System.Text.Encoding]::ASCII.GetString($buffer, 0, $read)
            $parts = (($request -split "`r?`n")[0]).Split(" ")
            $method = if ($parts.Count -gt 0) { $parts[0].ToUpperInvariant() } else { "" }
            $path = if ($parts.Count -gt 1) { $parts[1] } else { "" }

            if ($method -eq "OPTIONS") {
                Send-Json -Stream $stream -StatusCode 204 -StatusText "No Content" -Value @{}
            } elseif ($method -eq "GET" -and $path -eq "/api/specs") {
                $nowTicks = [DateTime]::UtcNow.Ticks
                if ($null -ne $script:specsCache -and ($nowTicks - $script:specsCache.Ticks) -lt ([TimeSpan]::FromSeconds(60).Ticks)) {
                    Send-Json -Stream $stream -StatusCode 200 -StatusText "OK" -Value $script:specsCache.Value
                    continue
                }
                $computer = Get-CimInstance -ClassName Win32_ComputerSystem
                $memory = Get-CimInstance -ClassName Win32_PhysicalMemory | Measure-Object -Property Capacity -Sum
                $memoryBytes = [double]$memory.Sum
                if ($memoryBytes -le 0) { $memoryBytes = [double]$computer.TotalPhysicalMemory }
                $ram = if ($memoryBytes -gt 0) { "{0:N0} GB" -f [math]::Round($memoryBytes / 1GB) } else { "" }
                $model = (@([string]$computer.Manufacturer, [string]$computer.Model) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join " "
                $processor = @(
                    Get-CimInstance -ClassName Win32_Processor |
                        ForEach-Object { $_.Name.Trim() } |
                        Select-Object -Unique
                ) -join "; "
                $disk = @(
                    Get-CimInstance -ClassName Win32_DiskDrive |
                        ForEach-Object {
                            if ([double]$_.Size -gt 0) {
                                "$($_.Model.Trim()) ($("{0:N0} GB" -f [math]::Round([double]$_.Size / 1GB)))"
                            }
                        }
                ) -join "; "
                $monitorModel = Get-DetectedMonitorText
                $specsValue = @{
                    machineName = $computer.Name
                    model = $model.Trim()
                    ram = $ram
                    hardDisk = $disk
                    processor = $processor
                    monitorModel = $monitorModel
                }
                $script:specsCache = [pscustomobject]@{ Ticks = $nowTicks; Value = $specsValue }
                Send-Json -Stream $stream -StatusCode 200 -StatusText "OK" -Value $specsValue
            } else {
                Send-Json -Stream $stream -StatusCode 404 -StatusText "Not Found" -Value @{ error = "Endpoint tidak ditemukan." }
            }
        } finally {
            if ($null -ne $stream) { $stream.Dispose() }
            $client.Close()
        }
    }
} finally {
    $listener.Stop()
}
