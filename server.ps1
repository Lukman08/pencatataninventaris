$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$databasePath = Join-Path (Join-Path $root "database") "datainventarisit2026.csv"
$serverIp = ""
$port = 8765
$headers = @(
    "No", "Lokasi Gedung", "Ruangan", "Model PC", "Tahun Inventaris PC",
    "Spesifikasi PC", "Model Monitor", "Tahun Inventaris Monitor",
    "Ada Printer?", "Jumlah Printer",
    "Printer 1 Model", "Printer 1 Tahun Inventaris", "Printer 2 Model", "Printer 2 Tahun Inventaris",
    "Printer 3 Model", "Printer 3 Tahun Inventaris", "Printer 4 Model", "Printer 4 Tahun Inventaris",
    "Printer 5 Model", "Printer 5 Tahun Inventaris", "Ada Scanner?", "Jumlah Scanner",
    "Scanner 1 Model", "Scanner 1 Tahun Inventaris", "Scanner 2 Model", "Scanner 2 Tahun Inventaris",
    "Scanner 3 Model", "Scanner 3 Tahun Inventaris", "Scanner 4 Model", "Scanner 4 Tahun Inventaris",
    "Scanner 5 Model", "Scanner 5 Tahun Inventaris", "Kondisi Perangkat", "Catatan", "ID",
    "Printer 1 Kondisi", "Printer 2 Kondisi", "Printer 3 Kondisi", "Printer 4 Kondisi", "Printer 5 Kondisi",
    "Scanner 1 Kondisi", "Scanner 2 Kondisi", "Scanner 3 Kondisi", "Scanner 4 Kondisi", "Scanner 5 Kondisi"
)

function ConvertTo-OptionalYear {
    param([object]$Value, [string]$Label, [int]$MinimumYear = 1900, [int]$MaximumYear = (Get-Date).Year, [switch]$RejectZero)

    if ([string]::IsNullOrWhiteSpace([string]$Value)) { return 0 }
    $year = 0
    $isInteger = [int]::TryParse([string]$Value, [ref]$year)
    if ($isInteger -and $year -eq 0 -and -not $RejectZero) { return 0 }
    if (-not $isInteger -or $year -lt $MinimumYear -or $year -gt $MaximumYear) {
        if ($MinimumYear -ge 2005) {
            throw "$Label tidak valid. Mohon masukkan tahun yang valid (4 digit angka antara $MinimumYear–$MaximumYear)."
        }
        throw "$Label harus berupa tahun yang valid."
    }
    return $year
}

function Format-OptionalYear {
    param([object]$Value)

    $year = 0
    if ([int]::TryParse([string]$Value, [ref]$year) -and $year -ge 1900) { return [string]$year }
    return ""
}

function Get-CsvFieldValue {
    param([object]$Row, [string]$ColumnName)

    $prop = $Row.PSObject.Properties[$ColumnName]
    if ($null -eq $prop -or $null -eq $prop.Value) { return "" }
    return [string]$prop.Value
}

function Format-CsvField {
    param([string]$Value)

    $text = if ($null -eq $Value) { "" } else { [string]$Value }
    return '"' + $text.Replace('"', '""') + '"'
}

function Resolve-CanonicalBuildingName {
    param([string]$Building, [string]$Room = "")

    $trimmed = ([string]$Building).Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed)) { return "" }
    $upper = $trimmed.ToUpperInvariant()
    switch ($upper) {
        "POLIKLINIK" { return "POLIKLINIK" }
        "RUANG RAWAT INAP" { return "RUANG RAWAT INAP" }
        "RAWAT INAP" { return "RUANG RAWAT INAP" }
        "FARMASI" { return "FARMASI" }
        "UNIT" { return "UNIT" }
        "UNIT LAINYA" {
            if (([string]$Room).Trim().ToUpperInvariant() -in @("SECURITY", "AMBULANS", "MORTUARY")) { return "LAINYA" }
            return "UNIT"
        }
        "UNIT LAINNYA" {
            if (([string]$Room).Trim().ToUpperInvariant() -in @("SECURITY", "AMBULANS", "MORTUARY")) { return "LAINYA" }
            return "UNIT"
        }
        "KASIR" { return "KASIR" }
        "PENDAFTARAN" { return "PENDAFTARAN" }
        "MANAGEMEN" { return "MANAGEMEN" }
        "MANAJEMEN" { return "MANAGEMEN" }
        "MANAGEMENT" { return "MANAGEMEN" }
        "PENUNJANG MEDIK" { return "PENUNJANG MEDIK" }
        "LAINYA" { return "LAINYA" }
        "LAINNYA" { return "LAINYA" }
        default { return $trimmed }
    }
}

function Get-DatabaseRecords {
    if (-not (Test-Path -LiteralPath $databasePath -PathType Leaf)) {
        throw "File database CSV tidak ditemukan: $databasePath"
    }

    $firstLine = Get-Content -LiteralPath $databasePath -Encoding UTF8 -TotalCount 1
    if ([string]::IsNullOrWhiteSpace($firstLine)) { return @() }
    $delimiter = if ($firstLine.Contains(";") -and -not $firstLine.Contains(",")) { ";" } else { "," }

    $rows = @(Import-Csv -LiteralPath $databasePath -Encoding UTF8 -Delimiter $delimiter)
    if ($rows.Count -eq 0) { return @() }

    $records = New-Object System.Collections.Generic.List[object]
    $rowNumber = 1
    foreach ($row in $rows) {
        $rawBuilding = (Get-CsvFieldValue -Row $row -ColumnName "Lokasi Gedung").Trim()
        $room = (Get-CsvFieldValue -Row $row -ColumnName "Ruangan").Trim()
        $building = Resolve-CanonicalBuildingName -Building $rawBuilding -Room $room
        if ([string]::IsNullOrWhiteSpace($building) -and [string]::IsNullOrWhiteSpace($room)) { continue }

        $printerCountText = Get-CsvFieldValue -Row $row -ColumnName "Jumlah Printer"
        $printerCount = 0
        if (-not [string]::IsNullOrWhiteSpace($printerCountText) -and
            (-not [int]::TryParse($printerCountText, [ref]$printerCount) -or $printerCount -lt 0 -or $printerCount -gt 5)) {
            throw "Jumlah printer di database CSV harus antara 0 sampai 5."
        }
        $printers = New-Object System.Collections.Generic.List[object]
        for ($printerIndex = 0; $printerIndex -lt $printerCount; $printerIndex++) {
            $slot = $printerIndex + 1
            $printerYear = ConvertTo-OptionalYear -Value (Get-CsvFieldValue -Row $row -ColumnName "Printer $slot Tahun Inventaris") -Label "Tahun inventaris printer $slot"
            $printerCondition = (Get-CsvFieldValue -Row $row -ColumnName "Printer $slot Kondisi").Trim()
            if ([string]::IsNullOrWhiteSpace($printerCondition)) { $printerCondition = "Belum diisi" }
            $printers.Add([pscustomobject]@{
                model = Get-CsvFieldValue -Row $row -ColumnName "Printer $slot Model"
                year = $printerYear
                condition = $printerCondition
            })
        }

        $scannerCountText = Get-CsvFieldValue -Row $row -ColumnName "Jumlah Scanner"
        $scannerCount = 0
        if (-not [string]::IsNullOrWhiteSpace($scannerCountText) -and
            (-not [int]::TryParse($scannerCountText, [ref]$scannerCount) -or $scannerCount -lt 0 -or $scannerCount -gt 5)) {
            throw "Jumlah scanner di database CSV harus antara 0 sampai 5."
        }
        $scanners = New-Object System.Collections.Generic.List[object]
        for ($scannerIndex = 0; $scannerIndex -lt $scannerCount; $scannerIndex++) {
            $slot = $scannerIndex + 1
            $scannerYear = ConvertTo-OptionalYear -Value (Get-CsvFieldValue -Row $row -ColumnName "Scanner $slot Tahun Inventaris") -Label "Tahun inventaris scanner $slot"
            $scannerCondition = (Get-CsvFieldValue -Row $row -ColumnName "Scanner $slot Kondisi").Trim()
            if ([string]::IsNullOrWhiteSpace($scannerCondition)) { $scannerCondition = "Belum diisi" }
            $scanners.Add([pscustomobject]@{
                model = Get-CsvFieldValue -Row $row -ColumnName "Scanner $slot Model"
                year = $scannerYear
                condition = $scannerCondition
            })
        }

        $id = (Get-CsvFieldValue -Row $row -ColumnName "ID").Trim()
        if ([string]::IsNullOrWhiteSpace($id)) { $id = [guid]::NewGuid().ToString() }
        $condition = (Get-CsvFieldValue -Row $row -ColumnName "Kondisi Perangkat").Trim()
        if ([string]::IsNullOrWhiteSpace($condition)) { $condition = "Belum diisi" }

        $records.Add([pscustomobject]@{
            id = $id
            no = $rowNumber
            building = $building
            room = $room
            pcModel = Get-CsvFieldValue -Row $row -ColumnName "Model PC"
            pcYear = ConvertTo-OptionalYear -Value (Get-CsvFieldValue -Row $row -ColumnName "Tahun Inventaris PC") -Label "Tahun inventaris PC"
            pcSpecification = Get-CsvFieldValue -Row $row -ColumnName "Spesifikasi PC"
            monitorModel = Get-CsvFieldValue -Row $row -ColumnName "Model Monitor"
            monitorYear = ConvertTo-OptionalYear -Value (Get-CsvFieldValue -Row $row -ColumnName "Tahun Inventaris Monitor") -Label "Tahun inventaris monitor"
            printers = $printers.ToArray()
            scanners = $scanners.ToArray()
            scannerModel = if ($scanners.Count -gt 0) { $scanners[0].model } else { "" }
            scannerYear = if ($scanners.Count -gt 0) { $scanners[0].year } else { 0 }
            condition = $condition
            notes = Get-CsvFieldValue -Row $row -ColumnName "Catatan"
        })
        $rowNumber++
    }
    return $records.ToArray()
}

function Convert-RecordsToCsvBytes {
    param([object[]]$Records)

    $lines = New-Object System.Collections.Generic.List[string]
    [void]$lines.Add((($headers | ForEach-Object { Format-CsvField $_ }) -join ","))

    $rowNumber = 1
    foreach ($record in @($Records)) {
        $printers = @($record.printers)
        $scanners = @($record.scanners)
        if ($scanners.Count -eq 0 -and -not [string]::IsNullOrWhiteSpace([string]$record.scannerModel)) {
            $scanners = @([pscustomobject]@{ model = $record.scannerModel; year = $record.scannerYear; condition = "Belum diisi" })
        }
        $printerCount = [math]::Min(5, $printers.Count)
        $scannerCount = [math]::Min(5, $scanners.Count)

        $row = New-Object System.Collections.Generic.List[string]
        [void]$row.Add([string]$rowNumber)
        [void]$row.Add([string]$record.building)
        [void]$row.Add([string]$record.room)
        [void]$row.Add([string]$record.pcModel)
        [void]$row.Add((Format-OptionalYear -Value $record.pcYear))
        [void]$row.Add([string]$record.pcSpecification)
        [void]$row.Add([string]$record.monitorModel)
        [void]$row.Add((Format-OptionalYear -Value $record.monitorYear))
        [void]$row.Add($(if ($printerCount -gt 0) { "Ya" } else { "Tidak" }))
        [void]$row.Add([string]$printerCount)
        for ($i = 0; $i -lt 5; $i++) {
            if ($i -lt $printerCount) {
                [void]$row.Add([string]$printers[$i].model)
                [void]$row.Add((Format-OptionalYear -Value $printers[$i].year))
            } else {
                [void]$row.Add("")
                [void]$row.Add("")
            }
        }
        [void]$row.Add($(if ($scannerCount -gt 0) { "Ya" } else { "Tidak" }))
        [void]$row.Add([string]$scannerCount)
        for ($i = 0; $i -lt 5; $i++) {
            if ($i -lt $scannerCount) {
                [void]$row.Add([string]$scanners[$i].model)
                [void]$row.Add((Format-OptionalYear -Value $scanners[$i].year))
            } else {
                [void]$row.Add("")
                [void]$row.Add("")
            }
        }
        [void]$row.Add([string]$record.condition)
        [void]$row.Add([string]$record.notes)
        [void]$row.Add([string]$record.id)
        for ($i = 0; $i -lt 5; $i++) {
            $cond = if ($i -lt $printerCount -and -not [string]::IsNullOrWhiteSpace([string]$printers[$i].condition)) { [string]$printers[$i].condition } else { "Belum diisi" }
            [void]$row.Add($cond)
        }
        for ($i = 0; $i -lt 5; $i++) {
            $cond = if ($i -lt $scannerCount -and -not [string]::IsNullOrWhiteSpace([string]$scanners[$i].condition)) { [string]$scanners[$i].condition } else { "Belum diisi" }
            [void]$row.Add($cond)
        }
        [void]$lines.Add((($row | ForEach-Object { Format-CsvField $_ }) -join ","))
        $rowNumber++
    }

    $csvText = ([string][char]0xFEFF) + ($lines -join "`r`n")
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    return $utf8NoBom.GetBytes($csvText)
}

function Write-DatabaseRecords {
    param([object[]]$Records)

    $bytes = Convert-RecordsToCsvBytes -Records $Records
    $databaseFolder = Split-Path -Parent $databasePath
    $temporaryPath = Join-Path $databaseFolder (".inventaris-" + [guid]::NewGuid().ToString("N") + ".tmp")
    $backupPath = $temporaryPath + ".bak"
    try {
        [System.IO.File]::WriteAllBytes($temporaryPath, $bytes)
        if (Test-Path -LiteralPath $databasePath -PathType Leaf) {
            [System.IO.File]::Replace($temporaryPath, $databasePath, $backupPath)
        } else {
            [System.IO.File]::Move($temporaryPath, $databasePath)
        }
    } finally {
        if (Test-Path -LiteralPath $backupPath) { Remove-Item -LiteralPath $backupPath -Force }
        if (Test-Path -LiteralPath $temporaryPath) { Remove-Item -LiteralPath $temporaryPath -Force }
    }
}

function Initialize-InventoryConnection {
    $databaseFolder = Split-Path -Parent $databasePath
    if (-not (Test-Path -LiteralPath $databaseFolder -PathType Container)) {
        [void](New-Item -ItemType Directory -Path $databaseFolder -Force)
    }
    if (-not (Test-Path -LiteralPath $databasePath -PathType Leaf)) {
        Write-DatabaseRecords -Records @()
    } else {
        try {
            $firstLine = Get-Content -LiteralPath $databasePath -Encoding UTF8 -TotalCount 1
            if (-not [string]::IsNullOrWhiteSpace($firstLine)) {
                $delim = if ($firstLine.Contains(";") -and -not $firstLine.Contains(",")) { ";" } else { "," }
                $rawRows = @(Import-Csv -LiteralPath $databasePath -Encoding UTF8 -Delimiter $delim)
                $needsNormalize = $false
                foreach ($r in $rawRows) {
                    $b = (Get-CsvFieldValue -Row $r -ColumnName "Lokasi Gedung").Trim()
                    $rm = (Get-CsvFieldValue -Row $r -ColumnName "Ruangan").Trim()
                    if ($b -and ($b -cne (Resolve-CanonicalBuildingName -Building $b -Room $rm))) {
                        $needsNormalize = $true
                        break
                    }
                }
                if ($needsNormalize) {
                    $normalized = @(Get-DatabaseRecords)
                    Write-DatabaseRecords -Records $normalized
                }
            }
        } catch {
            Write-Verbose "Lewati normalisasi awal CSV: $($_.Exception.Message)"
        }
    }

    $script:serverIp = Get-ServerIPv4Address
}

function Get-ServerIPv4Address {
    $probe = New-Object System.Net.Sockets.UdpClient
    try {
        $probe.Connect([System.Net.IPAddress]::Parse("192.0.2.1"), 9)
        $routeAddress = ([System.Net.IPEndPoint]$probe.Client.LocalEndPoint).Address
        if (-not [System.Net.IPAddress]::IsLoopback($routeAddress) -and
            -not $routeAddress.ToString().StartsWith("169.254.")) {
            return $routeAddress.ToString()
        }
    } catch {
        Write-Verbose "Tidak dapat menentukan IPv4 melalui rute default: $($_.Exception.Message)"
    } finally {
        $probe.Dispose()
    }

    $candidates = foreach ($networkInterface in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($networkInterface.OperationalStatus -ne [System.Net.NetworkInformation.OperationalStatus]::Up -or
            $networkInterface.NetworkInterfaceType -eq [System.Net.NetworkInformation.NetworkInterfaceType]::Loopback) {
            continue
        }

        $properties = $networkInterface.GetIPProperties()
        $hasGateway = @($properties.GatewayAddresses |
            Where-Object { $_.Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork }).Count -gt 0
        foreach ($unicastAddress in $properties.UnicastAddresses) {
            $address = $unicastAddress.Address
            if ($address.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork -or
                [System.Net.IPAddress]::IsLoopback($address) -or $address.ToString().StartsWith("169.254.")) {
                continue
            }
            $typePriority = if ($networkInterface.NetworkInterfaceType -in @(
                [System.Net.NetworkInformation.NetworkInterfaceType]::Ethernet,
                [System.Net.NetworkInformation.NetworkInterfaceType]::Wireless80211
            )) { 0 } else { 1 }
            [pscustomobject]@{
                Address = $address
                HasGateway = $hasGateway
                TypePriority = $typePriority
            }
        }
    }
    $selectedAddress = $candidates |
        Sort-Object @{ Expression = { $_.HasGateway }; Descending = $true },
                    @{ Expression = { $_.TypePriority }; Ascending = $true },
                    @{ Expression = { $_.Address.ToString() }; Ascending = $true } |
        Select-Object -First 1
    if ($null -eq $selectedAddress) {
        throw "Alamat IPv4 server tidak ditemukan. Periksa koneksi jaringan komputer server."
    }
    return $selectedAddress.Address.ToString()
}

function ConvertTo-PeripheralCondition {
    param([object]$Value, [string]$Label)

    $condition = ([string]$Value).Trim()
    if ([string]::IsNullOrWhiteSpace($condition)) { return "Belum diisi" }
    if ($condition -notin @("Baik", "Perlu Perbaikan", "Rusak", "Belum diisi")) {
        throw "$Label tidak valid."
    }
    return $condition
}

function ConvertTo-InventoryRecord {
    param($Payload)

    if ($null -eq $Payload) { throw "Data inventaris tidak ditemukan." }
    $room = ([string]$Payload.room).Trim()
    $building = Resolve-CanonicalBuildingName -Building ([string]$Payload.building) -Room $room
    $deviceCondition = ([string]$Payload.condition).Trim()
    if ([string]::IsNullOrWhiteSpace($building) -or $building.Length -gt 100) { throw "Lokasi gedung wajib diisi (maksimal 100 karakter)." }
    if ([string]::IsNullOrWhiteSpace($room) -or $room.Length -gt 100) { throw "Ruangan wajib diisi (maksimal 100 karakter)." }
    if ($deviceCondition -notin @("Baik", "Perlu Perbaikan", "Rusak")) { throw "Kondisi perangkat tidak valid." }

    $printers = New-Object System.Collections.Generic.List[object]
    foreach ($printer in @($Payload.printers)) {
        if ($printers.Count -ge 5) { throw "Jumlah printer maksimal 5." }
        $model = ([string]$printer.model).Trim()
        if ($model.Length -gt 120) { throw "Model printer maksimal 120 karakter." }
        $year = ConvertTo-OptionalYear -Value $printer.year -Label ("Tahun inventaris printer " + ($printers.Count + 1)) -MinimumYear 2005 -RejectZero
        $peripheralCondition = ConvertTo-PeripheralCondition -Value $printer.condition -Label ("Kondisi printer " + ($printers.Count + 1))
        $printers.Add([pscustomobject]@{ model = $model; year = $year; condition = $peripheralCondition })
    }

    $scanners = New-Object System.Collections.Generic.List[object]
    if ($Payload.PSObject.Properties["scanners"]) {
        foreach ($scanner in @($Payload.scanners)) {
            if ($null -eq $scanner) { continue }
            if ($scanners.Count -ge 5) { throw "Jumlah scanner maksimal 5." }
            $model = ([string]$scanner.model).Trim()
            if ($model.Length -gt 120) { throw "Model scanner maksimal 120 karakter." }
            $year = ConvertTo-OptionalYear -Value $scanner.year -Label ("Tahun inventaris scanner " + ($scanners.Count + 1)) -MinimumYear 2005 -RejectZero
            $peripheralCondition = ConvertTo-PeripheralCondition -Value $scanner.condition -Label ("Kondisi scanner " + ($scanners.Count + 1))
            $scanners.Add([pscustomobject]@{ model = $model; year = $year; condition = $peripheralCondition })
        }
    } elseif (-not [string]::IsNullOrWhiteSpace([string]$Payload.scannerModel)) {
        $model = ([string]$Payload.scannerModel).Trim()
        if ($model.Length -gt 120) { throw "Model scanner maksimal 120 karakter." }
        $year = ConvertTo-OptionalYear -Value $Payload.scannerYear -Label "Tahun inventaris scanner" -MinimumYear 2005 -RejectZero
        $peripheralCondition = ConvertTo-PeripheralCondition -Value $Payload.scannerCondition -Label "Kondisi scanner"
        $scanners.Add([pscustomobject]@{ model = $model; year = $year; condition = $peripheralCondition })
    }

    $record = [pscustomobject]@{
        id = [string]$Payload.id
        no = 0
        building = $building
        room = $room
        pcModel = ([string]$Payload.pcModel).Trim()
        pcYear = ConvertTo-OptionalYear -Value $Payload.pcYear -Label "Tahun inventaris PC" -MinimumYear 2005 -RejectZero
        pcSpecification = ([string]$Payload.pcSpecification).Trim()
        monitorModel = ([string]$Payload.monitorModel).Trim()
        monitorYear = ConvertTo-OptionalYear -Value $Payload.monitorYear -Label "Tahun inventaris monitor" -MinimumYear 2005 -RejectZero
        printers = $printers.ToArray()
        scanners = $scanners.ToArray()
        scannerModel = if ($scanners.Count -gt 0) { $scanners[0].model } else { "" }
        scannerYear = if ($scanners.Count -gt 0) { $scanners[0].year } else { 0 }
        condition = $deviceCondition
        notes = ([string]$Payload.notes).Trim()
    }
    if ([string]::IsNullOrWhiteSpace($record.id)) { $record.id = [guid]::NewGuid().ToString() }

    foreach ($field in @(
        @{ name = "pcModel"; limit = 120 }, @{ name = "pcSpecification"; limit = 1000 },
        @{ name = "monitorModel"; limit = 120 }, @{ name = "notes"; limit = 500 }
    )) {
        $value = $record.PSObject.Properties[$field.name].Value
        if ($value.Length -gt $field.limit) { throw "$($field.name) melebihi batas $($field.limit) karakter." }
    }
    return $record
}

$script:indexCache = $null
$script:itemsCache = $null
$script:specsCache = $null
$script:remoteSpecsCache = @{}
$script:pushedClientSpecs = @{}

function Get-InventoryExportCsvBytes {
    $records = @(Get-DatabaseRecords)
    return ,(Convert-RecordsToCsvBytes -Records $records)
}

function Test-TcpPortOpen {
    param([string]$HostName, [int]$Port, [int]$TimeoutMs = 350)
    $tcp = $null
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $async = $tcp.BeginConnect($HostName, $Port, $null, $null)
        if (-not $async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) { return $false }
        $tcp.EndConnect($async)
        return $true
    } catch {
        return $false
    } finally {
        if ($null -ne $tcp) { $tcp.Close() }
    }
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

function Get-HardwareSpecsValue {
    param(
        $CimSession = $null,
        [string]$RemoteComputerName = ""
    )

    $cimParams = @{}
    if ($null -ne $CimSession) { $cimParams["CimSession"] = $CimSession }

    $computer = Get-CimInstance -ClassName Win32_ComputerSystem @cimParams -ErrorAction Stop
    $memory = Get-CimInstance -ClassName Win32_PhysicalMemory @cimParams -ErrorAction SilentlyContinue | Measure-Object -Property Capacity -Sum
    $memoryBytes = [double]$memory.Sum
    if ($memoryBytes -le 0) { $memoryBytes = [double]$computer.TotalPhysicalMemory }
    $ram = if ($memoryBytes -gt 0) { "{0:N0} GB" -f [math]::Round($memoryBytes / 1GB) } else { "" }
    $model = (@([string]$computer.Manufacturer, [string]$computer.Model) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join " "
    $processor = @(
        Get-CimInstance -ClassName Win32_Processor @cimParams -ErrorAction SilentlyContinue |
            ForEach-Object { $_.Name.Trim() } |
            Select-Object -Unique
    ) -join "; "
    $disk = @(
        Get-CimInstance -ClassName Win32_DiskDrive @cimParams -ErrorAction SilentlyContinue |
            ForEach-Object {
                if ([double]$_.Size -gt 0) {
                    "$($_.Model.Trim()) ($("{0:N0} GB" -f [math]::Round([double]$_.Size / 1GB)))"
                }
            }
    ) -join "; "

    $monitorLabelList = New-Object System.Collections.Generic.List[string]
    try {
        $basicParamsByInstance = @{}
        foreach ($param in @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams @cimParams -ErrorAction SilentlyContinue)) {
            if ($param -and $param.InstanceName) { $basicParamsByInstance[$param.InstanceName] = $param }
        }
        foreach ($monitor in @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID @cimParams -ErrorAction SilentlyContinue)) {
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
            if ($label) { $monitorLabelList.Add($label) }
        }
    } catch {}

    if ($monitorLabelList.Count -eq 0) {
        try {
            $hklmRemote = if (-not [string]::IsNullOrWhiteSpace($RemoteComputerName)) {
                [Microsoft.Win32.RegistryKey]::OpenRemoteBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $RemoteComputerName)
            } else { $null }
            try {
                foreach ($pnp in @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='Monitor' AND Status='OK'" @cimParams -ErrorAction SilentlyContinue)) {
                    if (-not $pnp.PNPDeviceID) { continue }
                    $edidBytes = $null
                    if ($null -ne $hklmRemote) {
                        $subKey = $hklmRemote.OpenSubKey("SYSTEM\CurrentControlSet\Enum\$($pnp.PNPDeviceID)\Device Parameters")
                        if ($null -ne $subKey) {
                            try { $edidBytes = $subKey.GetValue("EDID") } finally { $subKey.Dispose() }
                        }
                    } else {
                        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($pnp.PNPDeviceID)\Device Parameters"
                        $edidProp = Get-ItemProperty -LiteralPath $regPath -Name "EDID" -ErrorAction SilentlyContinue
                        if ($edidProp -and $edidProp.EDID) { $edidBytes = [byte[]]$edidProp.EDID }
                    }
                    $parsed = if ($edidBytes) { ConvertFrom-MonitorEdidBytes -Edid ([byte[]]$edidBytes) } else { $null }
                    if ($null -ne $parsed) {
                        $fallbackName = if ($parsed.Name) { $parsed.Name } elseif ($pnp.Name -and $pnp.Name -notmatch "Generic") { $pnp.Name } else { "" }
                        $label = Format-MonitorLabel -Manufacturer $parsed.Manufacturer -Name $fallbackName -Inches $parsed.Inches
                        if ($label) { $monitorLabelList.Add($label) }
                    } elseif ($pnp.Name -and $pnp.Name -notmatch "Generic") {
                        $monitorLabelList.Add($pnp.Name.Trim())
                    }
                }
            } finally {
                if ($null -ne $hklmRemote) { $hklmRemote.Dispose() }
            }
        } catch {}
    }

    $monitorModel = ($monitorLabelList | Select-Object -Unique) -join "; "
    if ([string]::IsNullOrWhiteSpace($monitorModel)) {
        try {
            $monitorModel = @(
                Get-CimInstance -ClassName Win32_DesktopMonitor @cimParams -ErrorAction SilentlyContinue |
                    Where-Object { -not [string]::IsNullOrWhiteSpace($_.Name) -and $_.Name -notmatch "Generic" } |
                    ForEach-Object { $_.Name.Trim() } |
                    Select-Object -Unique
            ) -join "; "
        } catch {}
    }
    if ($monitorModel.Length -gt 120) {
        $monitorModel = $monitorModel.Substring(0, 120).Trim()
    }
    return @{
        machineName = $computer.Name
        model = $model.Trim()
        ram = $ram
        hardDisk = $disk
        processor = $processor
        monitorModel = $monitorModel
    }
}

function Get-ClientScanScriptText {
    param([string]$ServerBaseUrl)
    $fnEdid = ${function:ConvertFrom-MonitorEdidBytes}.ToString()
    $fnLabel = ${function:Format-MonitorLabel}.ToString()
    $fnSpecs = ${function:Get-HardwareSpecsValue}.ToString()
    return @"
`$ErrorActionPreference = 'Stop'
function ConvertFrom-MonitorEdidBytes {
$fnEdid
}
function Format-MonitorLabel {
$fnLabel
}
function Get-HardwareSpecsValue {
$fnSpecs
}
`$specs = Get-HardwareSpecsValue
`$json = ConvertTo-Json -InputObject `$specs -Compress -Depth 4
`$bytes = [System.Text.Encoding]::UTF8.GetBytes(`$json)
`$null = Invoke-RestMethod -Uri '$ServerBaseUrl/api/client-specs' -Method Post -ContentType 'application/json; charset=utf-8' -Body `$bytes -TimeoutSec 5
Write-Host 'Spesifikasi PC berhasil dikirim ke server inventaris.'
"@
}

function Get-RemoteClientHardwareSpecs {
    param([string]$ClientIp)

    $nowTicks = [DateTime]::UtcNow.Ticks
    if ($script:pushedClientSpecs.ContainsKey($ClientIp)) {
        $pushed = $script:pushedClientSpecs[$ClientIp]
        if (($nowTicks - $pushed.Ticks) -lt ([TimeSpan]::FromMinutes(15).Ticks)) {
            return $pushed.Value
        }
    }
    if ($script:remoteSpecsCache.ContainsKey($ClientIp)) {
        $cached = $script:remoteSpecsCache[$ClientIp]
        if (($nowTicks - $cached.Ticks) -lt ([TimeSpan]::FromSeconds(60).Ticks)) {
            return $cached.Value
        }
    }

    $protocols = New-Object System.Collections.Generic.List[string]
    if (Test-TcpPortOpen -HostName $ClientIp -Port 5985 -TimeoutMs 350) { [void]$protocols.Add("Wsman") }
    if (Test-TcpPortOpen -HostName $ClientIp -Port 135 -TimeoutMs 350) { [void]$protocols.Add("Dcom") }

    $specsValue = $null
    foreach ($proto in $protocols) {
        $session = $null
        try {
            $opt = New-CimSessionOption -Protocol $proto
            $session = New-CimSession -ComputerName $ClientIp -OperationTimeoutSec 2 -SkipTestConnection -SessionOption $opt -ErrorAction Stop
            $specsValue = Get-HardwareSpecsValue -CimSession $session -RemoteComputerName $ClientIp
            if ($null -ne $specsValue -and -not [string]::IsNullOrWhiteSpace($specsValue.machineName)) { break }
        } catch {
            $specsValue = $null
        } finally {
            if ($null -ne $session) { Remove-CimSession -CimSession $session -ErrorAction SilentlyContinue }
        }
    }

    $script:remoteSpecsCache[$ClientIp] = [pscustomobject]@{ Ticks = $nowTicks; Value = $specsValue }
    return $specsValue
}

function Compress-GzipBytes {
    param([byte[]]$Data)

    if ($null -eq $Data -or $Data.Length -eq 0) { return [byte[]]@() }
    $memory = New-Object System.IO.MemoryStream
    try {
        $gzip = New-Object System.IO.Compression.GzipStream($memory, [System.IO.Compression.CompressionLevel]::Optimal, $true)
        try {
            $gzip.Write($Data, 0, $Data.Length)
        } finally {
            $gzip.Dispose()
        }
        return $memory.ToArray()
    } finally {
        $memory.Dispose()
    }
}

function Test-AcceptsGzip {
    param($Request)
    if ($null -eq $Request -or $null -eq $Request.Headers) { return $false }
    $accept = [string]$Request.Headers["accept-encoding"]
    return $accept -match '\bgzip\b'
}

function Test-IfNoneMatch {
    param($Request, [string]$ETag)
    if ([string]::IsNullOrWhiteSpace($ETag) -or $null -eq $Request -or $null -eq $Request.Headers) { return $false }
    $headerValue = [string]$Request.Headers["if-none-match"]
    if ([string]::IsNullOrWhiteSpace($headerValue)) { return $false }
    foreach ($candidate in ($headerValue -split ",")) {
        if ($candidate.Trim() -eq $ETag -or $candidate.Trim() -eq "*") { return $true }
    }
    return $false
}

function Send-NotModifiedResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        [string]$ETag
    )
    $header = "HTTP/1.1 304 Not Modified`r`n" +
        "ETag: $ETag`r`n" +
        "Cache-Control: no-cache`r`n" +
        "Vary: Accept-Encoding`r`n" +
        "Connection: close`r`n`r`n"
    $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
    $Stream.Write($headerBytes, 0, $headerBytes.Length)
}

function Send-HttpResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        [string]$ContentType,
        [byte[]]$Body,
        [string]$ContentDisposition = "",
        [string]$ContentEncoding = "",
        [string]$ETag = "",
        [string]$CacheControl = "no-store",
        [switch]$VaryAcceptEncoding
    )

    $extraHeaders = ""
    if (-not [string]::IsNullOrWhiteSpace($ContentDisposition)) {
        $extraHeaders += "Content-Disposition: $ContentDisposition`r`n"
    }
    if (-not [string]::IsNullOrWhiteSpace($ContentEncoding)) {
        $extraHeaders += "Content-Encoding: $ContentEncoding`r`n"
    }
    if (-not [string]::IsNullOrWhiteSpace($ETag)) {
        $extraHeaders += "ETag: $ETag`r`n"
    }
    if ($VaryAcceptEncoding) {
        $extraHeaders += "Vary: Accept-Encoding`r`n"
    }
    $header = "HTTP/1.1 $StatusCode $StatusText`r`n" +
        "Content-Type: $ContentType`r`n" +
        "Content-Length: $($Body.Length)`r`n" +
        $extraHeaders +
        "Cache-Control: $CacheControl`r`n" +
        "X-Content-Type-Options: nosniff`r`n" +
        "Connection: close`r`n`r`n"
    $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
    $Stream.Write($headerBytes, 0, $headerBytes.Length)
    if ($Body.Length -gt 0) { $Stream.Write($Body, 0, $Body.Length) }
}

function Send-CachedPayloadResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        $Request,
        [string]$ContentType,
        $CacheEntry
    )
    if (Test-IfNoneMatch -Request $Request -ETag $CacheEntry.ETag) {
        Send-NotModifiedResponse -Stream $Stream -ETag $CacheEntry.ETag
        return
    }
    $useGzip = (Test-AcceptsGzip -Request $Request) -and $null -ne $CacheEntry.GzipBytes -and ($CacheEntry.GzipBytes.Length -lt $CacheEntry.RawBytes.Length)
    if ($useGzip) {
        Send-HttpResponse -Stream $Stream -StatusCode 200 -StatusText "OK" -ContentType $ContentType `
            -Body $CacheEntry.GzipBytes -ContentEncoding "gzip" -ETag $CacheEntry.ETag -CacheControl "no-cache" -VaryAcceptEncoding
    } else {
        Send-HttpResponse -Stream $Stream -StatusCode 200 -StatusText "OK" -ContentType $ContentType `
            -Body $CacheEntry.RawBytes -ETag $CacheEntry.ETag -CacheControl "no-cache" -VaryAcceptEncoding
    }
}

function Get-IndexCacheEntry {
    $filePath = Join-Path $root "index.html"
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($filePath).Ticks
    if ($null -ne $script:indexCache -and $script:indexCache.Stamp -eq $stamp) {
        return $script:indexCache
    }
    $raw = [System.IO.File]::ReadAllBytes($filePath)
    $gzip = Compress-GzipBytes -Data $raw
    $etag = '"' + "idx-$stamp-$($raw.Length)" + '"'
    $script:indexCache = [pscustomobject]@{
        Stamp = $stamp
        RawBytes = $raw
        GzipBytes = $gzip
        ETag = $etag
    }
    return $script:indexCache
}

function Get-ItemsCacheEntry {
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($databasePath).Ticks
    if ($null -ne $script:itemsCache -and $script:itemsCache.Stamp -eq $stamp) {
        return $script:itemsCache
    }
    $items = @(Get-DatabaseRecords)
    $json = ConvertTo-Json -InputObject @{ items = $items } -Depth 7 -Compress
    $raw = [System.Text.Encoding]::UTF8.GetBytes($json)
    $gzip = Compress-GzipBytes -Data $raw
    $etag = '"' + "items-$stamp-$($raw.Length)" + '"'
    $script:itemsCache = [pscustomobject]@{
        Stamp = $stamp
        RawBytes = $raw
        GzipBytes = $gzip
        ETag = $etag
    }
    return $script:itemsCache
}

function Send-JsonResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        $Value
    )
    $json = ConvertTo-Json -InputObject $Value -Depth 7 -Compress
    $body = [System.Text.Encoding]::UTF8.GetBytes($json)
    Send-HttpResponse -Stream $Stream -StatusCode $StatusCode -StatusText $StatusText -ContentType "application/json; charset=utf-8" -Body $body
}

function Get-AssetContentType {
    param([string]$FilePath)

    $extension = [System.IO.Path]::GetExtension($FilePath).ToLowerInvariant()
    switch ($extension) {
        ".css" { return "text/css; charset=utf-8" }
        ".js" { return "application/javascript; charset=utf-8" }
        ".json" { return "application/json; charset=utf-8" }
        ".svg" { return "image/svg+xml" }
        ".png" { return "image/png" }
        ".jpg" { return "image/jpeg" }
        ".jpeg" { return "image/jpeg" }
        ".ico" { return "image/x-icon" }
        ".woff2" { return "font/woff2" }
        ".woff" { return "font/woff" }
        default { return "application/octet-stream" }
    }
}

function Resolve-AssetFilePath {
    param([string]$RequestPath)

    if (-not $RequestPath.StartsWith("/assets/", [System.StringComparison]::Ordinal)) { return $null }
    $rawRelative = [uri]::UnescapeDataString($RequestPath.Substring("/assets/".Length))
    if ([string]::IsNullOrWhiteSpace($rawRelative)) { return $null }
    $relative = $rawRelative.Replace("/", [System.IO.Path]::DirectorySeparatorChar)
    if ($relative.StartsWith([System.IO.Path]::DirectorySeparatorChar) -or [System.IO.Path]::IsPathRooted($relative)) { return $null }

    $assetsRoot = [System.IO.Path]::GetFullPath((Join-Path $root "assets")).TrimEnd([System.IO.Path]::DirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
    $candidate = [System.IO.Path]::GetFullPath((Join-Path $assetsRoot $relative))
    if (-not $candidate.StartsWith($assetsRoot, [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) { return $null }
    return $candidate
}

function Test-IsLocalServerAddress {
    param([System.Net.IPAddress]$Address)
    if ($null -eq $Address) { return $false }
    if ([System.Net.IPAddress]::IsLoopback($Address)) { return $true }
    $target = $Address.ToString()
    if ($target -eq $serverIp) { return $true }
    try {
        foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            foreach ($uni in $nic.GetIPProperties().UnicastAddresses) {
                if ($uni.Address.ToString() -eq $target) { return $true }
            }
        }
    } catch {}
    return $false
}

function Read-HttpRequest {
    param([System.Net.Sockets.NetworkStream]$Stream)

    $headerBuffer = New-Object System.IO.MemoryStream
    $oneByte = New-Object byte[] 1
    $b0 = 0; $b1 = 0; $b2 = 0; $b3 = 0
    try {
        while ($headerBuffer.Length -lt 16384) {
            if ($Stream.Read($oneByte, 0, 1) -eq 0) { break }
            $b = [int]$oneByte[0]
            $headerBuffer.WriteByte($oneByte[0])
            $b0 = $b1; $b1 = $b2; $b2 = $b3; $b3 = $b
            if ($b0 -eq 13 -and $b1 -eq 10 -and $b2 -eq 13 -and $b3 -eq 10) { break }
        }
        if ($headerBuffer.Length -ge 16384) { throw "Header permintaan terlalu besar." }
        $headerText = [System.Text.Encoding]::ASCII.GetString($headerBuffer.GetBuffer(), 0, [int]$headerBuffer.Length)
    } finally {
        $headerBuffer.Dispose()
    }

    $lines = $headerText -split "`r`n"
    if ($lines.Count -lt 2 -or [string]::IsNullOrWhiteSpace($lines[0])) { throw "Format permintaan tidak valid." }
    $requestParts = $lines[0].Split(" ")
    if ($requestParts.Count -lt 2) { throw "Baris permintaan tidak valid." }
    $requestHeaders = @{}
    for ($index = 1; $index -lt $lines.Count; $index++) {
        $separator = $lines[$index].IndexOf(":")
        if ($separator -gt 0) {
            $requestHeaders[$lines[$index].Substring(0, $separator).Trim().ToLowerInvariant()] = $lines[$index].Substring($separator + 1).Trim()
        }
    }

    $contentLength = 0
    if ($requestHeaders.ContainsKey("content-length") -and -not [int]::TryParse($requestHeaders["content-length"], [ref]$contentLength)) {
        throw "Panjang isi permintaan tidak valid."
    }
    if ($contentLength -gt 1048576) { throw "Isi permintaan terlalu besar." }
    $body = New-Object byte[] $contentLength
    $offset = 0
    while ($offset -lt $contentLength) {
        $read = $Stream.Read($body, $offset, $contentLength - $offset)
        if ($read -eq 0) { throw "Isi permintaan tidak lengkap." }
        $offset += $read
    }

    return [pscustomobject]@{
        Method = $requestParts[0].ToUpperInvariant()
        Uri = [uri]("http://$serverIp" + $requestParts[1])
        Headers = $requestHeaders
        Body = $body
    }
}

Initialize-InventoryConnection
try {
    $null = Get-IndexCacheEntry
    $null = Get-ItemsCacheEntry
} catch {}

try {
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Any, $port)
    $listener.Start()
} catch {
    Write-Error "Tidak dapat menjalankan server pada port $port. Pastikan port tidak digunakan, lalu jalankan ulang start-inventaris.bat."
    exit 1
}

$url = "http://${serverIp}:$port/"
Write-Host "Aplikasi inventaris berjalan di $url"
Write-Host "Database CSV: $databasePath"
Write-Host "Server siap menerima koneksi dari jaringan. Jika klien lain tidak dapat terhubung, izinkan TCP $port pada Windows Firewall."
Write-Host "Tekan Ctrl+C untuk berhenti."
Start-Process -FilePath $url

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        $client.NoDelay = $true
        $client.ReceiveTimeout = 3000
        $client.SendTimeout = 5000
        $stream = $null
        try {
            $stream = $client.GetStream()
            $request = Read-HttpRequest -Stream $stream
            $method = $request.Method
            $path = $request.Uri.AbsolutePath
            $remoteAddress = $client.Client.RemoteEndPoint.Address
            if ($remoteAddress.IsIPv4MappedToIPv6) { $remoteAddress = $remoteAddress.MapToIPv4() }

            if ($method -eq "GET" -and ($path -eq "/" -or $path -eq "/index.html")) {
                $cacheEntry = Get-IndexCacheEntry
                Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "text/html; charset=utf-8" -CacheEntry $cacheEntry
            } elseif ($method -eq "GET" -and $path.StartsWith("/assets/", [System.StringComparison]::Ordinal)) {
                $assetPath = Resolve-AssetFilePath -RequestPath $path
                if ($null -eq $assetPath) {
                    $body = [System.Text.Encoding]::UTF8.GetBytes("Not found.")
                    Send-HttpResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -ContentType "text/plain; charset=utf-8" -Body $body
                } else {
                    $body = [System.IO.File]::ReadAllBytes($assetPath)
                    $contentType = Get-AssetContentType -FilePath $assetPath
                    Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" -ContentType $contentType -Body $body
                }
            } elseif ($path -eq "/api/scan" -and $method -eq "GET") {
                $hostHeader = if ($request.Headers -and $request.Headers.ContainsKey("host") -and -not [string]::IsNullOrWhiteSpace($request.Headers["host"])) {
                    $request.Headers["host"].Trim()
                } else {
                    "${serverIp}:$port"
                }
                $scanScript = Get-ClientScanScriptText -ServerBaseUrl ("http://" + $hostHeader)
                $body = [System.Text.Encoding]::UTF8.GetBytes($scanScript)
                Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" -ContentType "text/plain; charset=utf-8" -Body $body
            } elseif ($path -eq "/api/client-specs" -and $method -eq "POST") {
                try {
                    $payloadText = [System.Text.Encoding]::UTF8.GetString($request.Body)
                    $payload = ConvertFrom-Json -InputObject $payloadText -ErrorAction Stop
                    $pushedValue = @{
                        machineName = ([string]$payload.machineName).Trim()
                        model = ([string]$payload.model).Trim()
                        ram = ([string]$payload.ram).Trim()
                        hardDisk = ([string]$payload.hardDisk).Trim()
                        processor = ([string]$payload.processor).Trim()
                        monitorModel = ([string]$payload.monitorModel).Trim()
                    }
                    $remoteIpText = $remoteAddress.ToString()
                    $script:pushedClientSpecs[$remoteIpText] = [pscustomobject]@{ Ticks = [DateTime]::UtcNow.Ticks; Value = $pushedValue }
                    Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{ ok = $true }
                } catch {
                    Send-JsonResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Value @{ error = $_.Exception.Message }
                }
            } elseif ($path -eq "/api/specs" -and $method -eq "GET") {
                if (Test-IsLocalServerAddress -Address $remoteAddress) {
                    $nowTicks = [DateTime]::UtcNow.Ticks
                    if ($null -ne $script:specsCache -and ($nowTicks - $script:specsCache.Ticks) -lt ([TimeSpan]::FromSeconds(60).Ticks)) {
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $script:specsCache.Value
                    } else {
                        $specsValue = Get-HardwareSpecsValue
                        $script:specsCache = [pscustomobject]@{ Ticks = [DateTime]::UtcNow.Ticks; Value = $specsValue }
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $specsValue
                    }
                } else {
                    $remoteIpText = $remoteAddress.ToString()
                    $remoteSpecs = Get-RemoteClientHardwareSpecs -ClientIp $remoteIpText
                    if ($null -ne $remoteSpecs) {
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $remoteSpecs
                    } else {
                        Send-JsonResponse -Stream $stream -StatusCode 403 -StatusText "Forbidden" -Value @{ error = "PC klien tidak mengizinkan deteksi jarak jauh (WinRM/WMI). Gunakan deteksi browser atau isi manual." }
                    }
                }
            } elseif ($path -eq "/api/export" -and $method -eq "GET") {
                $body = Get-InventoryExportCsvBytes
                $fileName = "inventaris-" + (Get-Date -Format "yyyy-MM-dd") + ".csv"
                Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" `
                    -ContentType "text/csv; charset=utf-8" `
                    -Body $body -ContentDisposition "attachment; filename=`"$fileName`""
            } elseif ($path -eq "/api/items" -and $method -eq "GET") {
                $itemsCacheEntry = Get-ItemsCacheEntry
                Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "application/json; charset=utf-8" -CacheEntry $itemsCacheEntry
            } elseif ($path -eq "/api/items" -and $method -eq "POST") {
                try {
                    $payloadText = [System.Text.Encoding]::UTF8.GetString($request.Body)
                    $payload = ConvertFrom-Json -InputObject $payloadText -ErrorAction Stop
                    $record = ConvertTo-InventoryRecord -Payload $payload
                } catch {
                    Send-JsonResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Value @{ error = $_.Exception.Message }
                    continue
                }

                $items = @(Get-DatabaseRecords)
                $found = $false
                for ($index = 0; $index -lt $items.Count; $index++) {
                    if ($items[$index].id -eq $record.id) {
                        $items[$index] = $record
                        $found = $true
                        break
                    }
                }
                if (-not $found) { $items = @($items) + @($record) }
                Write-DatabaseRecords -Records $items
                $script:itemsCache = $null
                $items = @(Get-DatabaseRecords)
                Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{ items = $items }
            } elseif ($path.StartsWith("/api/items/") -and $method -eq "DELETE") {
                $id = [uri]::UnescapeDataString($path.Substring("/api/items/".Length))
                $items = @(Get-DatabaseRecords)
                $remaining = @($items | Where-Object { $_.id -ne $id })
                if ($remaining.Count -eq $items.Count) {
                    Send-JsonResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Value @{ error = "Data tidak ditemukan di database CSV." }
                    continue
                }
                Write-DatabaseRecords -Records $remaining
                $script:itemsCache = $null
                $remaining = @(Get-DatabaseRecords)
                Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{ items = $remaining }
            } elseif ($method -ne "GET" -and $method -ne "POST" -and $method -ne "DELETE") {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Method not allowed.")
                Send-HttpResponse -Stream $stream -StatusCode 405 -StatusText "Method Not Allowed" -ContentType "text/plain; charset=utf-8" -Body $body
            } else {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Not found.")
                Send-HttpResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -ContentType "text/plain; charset=utf-8" -Body $body
            }
        } catch {
            Write-Warning "Permintaan gagal: $($_.Exception.Message)"
            if ($null -ne $stream) {
                $message = "Gagal memproses data inventaris. Periksa file database CSV, lalu tutup jika sedang dikunci aplikasi lain."
                try {
                    Send-JsonResponse -Stream $stream -StatusCode 500 -StatusText "Internal Server Error" -Value @{ error = $message }
                } catch {
                    Write-Warning "Gagal mengirim respons kesalahan: $($_.Exception.Message)"
                }
            }
        } finally {
            $client.Close()
            $stream = $null
        }
    }
} finally {
    $listener.Stop()
}
