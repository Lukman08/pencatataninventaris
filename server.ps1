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

function Get-FirstCsvFieldValue {
    param([object]$Row, [string[]]$ColumnNames)

    foreach ($name in $ColumnNames) {
        $val = Get-CsvFieldValue -Row $Row -ColumnName $name
        if (-not [string]::IsNullOrWhiteSpace($val)) { return $val }
    }
    return ""
}

function Normalize-CompareText {
    param([string]$Text)

    if ([string]::IsNullOrWhiteSpace($Text)) { return "" }
    return ([regex]::Replace($Text.Trim(), "[\r\n;,\s]+", " ")).Trim().ToUpperInvariant()
}

function Get-ExtractedPcName {
    param([string]$Specification)

    if ([string]::IsNullOrWhiteSpace($Specification)) { return "" }
    $m = [regex]::Match($Specification, "(?im)(?:^|[\r\n;])\s*(?:Nama PC|PC Name|Nama Komputer)\s*:\s*([^\r\n;]+)")
    if ($m.Success) { return (Normalize-CompareText -Text $m.Groups[1].Value) }
    return ""
}

function Get-RecordDeviceKey {
    param($Record)

    $pcName = Get-ExtractedPcName -Specification ([string]$Record.pcSpecification)
    if ([string]::IsNullOrWhiteSpace($pcName)) { return "" }
    $b = Normalize-CompareText -Text ([string]$Record.building)
    $r = Normalize-CompareText -Text ([string]$Record.room)
    return "$b|$r|$pcName"
}

function Get-RecordContentKey {
    param($Record)

    $prnText = (@($Record.printers) | ForEach-Object {
        "$(Normalize-CompareText ([string]$_.model))~$($_.year)~$(Normalize-CompareText ([string]$_.condition))"
    }) -join "^"
    $scnText = (@($Record.scanners) | ForEach-Object {
        "$(Normalize-CompareText ([string]$_.model))~$($_.year)~$(Normalize-CompareText ([string]$_.condition))"
    }) -join "^"
    return @(
        (Normalize-CompareText ([string]$Record.building)),
        (Normalize-CompareText ([string]$Record.room)),
        (Normalize-CompareText ([string]$Record.pcModel)),
        [string]([int]$Record.pcYear),
        (Normalize-CompareText ([string]$Record.pcSpecification)),
        (Normalize-CompareText ([string]$Record.monitorModel)),
        [string]([int]$Record.monitorYear),
        $prnText,
        $scnText,
        (Normalize-CompareText ([string]$Record.condition)),
        (Normalize-CompareText ([string]$Record.notes))
    ) -join "|"
}

function Read-CsvRecordsFromPath {
    param(
        [string]$FilePath,
        [switch]$IncludeImportMeta
    )

    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        throw "File CSV tidak ditemukan: $FilePath"
    }

    $firstLine = ""
    foreach ($line in (Get-Content -LiteralPath $FilePath -Encoding UTF8 -TotalCount 10)) {
        if (-not [string]::IsNullOrWhiteSpace($line)) {
            $firstLine = $line.TrimStart([char]0xFEFF).Trim()
            break
        }
    }
    if ([string]::IsNullOrWhiteSpace($firstLine)) { return @() }
    $delimiter = if ($firstLine.Contains(";") -and -not $firstLine.Contains(",")) { ";" } else { "," }

    if ($IncludeImportMeta) {
        $headerLower = $firstLine.ToLowerInvariant()
        if (-not $headerLower.Contains("lokasi gedung") -or -not $headerLower.Contains("ruangan")) {
            throw "Format CSV tidak sesuai. Pastikan file CSV memiliki kolom 'Lokasi Gedung' dan 'Ruangan'."
        }
    }

    $rows = @(Import-Csv -LiteralPath $FilePath -Encoding UTF8 -Delimiter $delimiter)
    if ($rows.Count -eq 0) { return @() }

    $results = New-Object System.Collections.Generic.List[object]
    $rowNumber = 1
    foreach ($row in $rows) {
        $rawBuilding = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Lokasi Gedung")).Trim()
        $room = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Ruangan")).Trim()
        $building = Resolve-CanonicalBuildingName -Building $rawBuilding -Room $room
        if ([string]::IsNullOrWhiteSpace($building) -and [string]::IsNullOrWhiteSpace($room)) { continue }

        $printerCountText = Get-FirstCsvFieldValue -Row $row -ColumnNames @("Jumlah Printer")
        $printerCount = 0
        if (-not [string]::IsNullOrWhiteSpace($printerCountText) -and
            (-not [int]::TryParse($printerCountText, [ref]$printerCount) -or $printerCount -lt 0 -or $printerCount -gt 5)) {
            throw "Jumlah printer di CSV harus antara 0 sampai 5."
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

        $scannerCountText = Get-FirstCsvFieldValue -Row $row -ColumnNames @("Jumlah Scanner")
        $scannerCount = 0
        if (-not [string]::IsNullOrWhiteSpace($scannerCountText) -and
            (-not [int]::TryParse($scannerCountText, [ref]$scannerCount) -or $scannerCount -lt 0 -or $scannerCount -gt 5)) {
            throw "Jumlah scanner di CSV harus antara 0 sampai 5."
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

        $rawId = (Get-CsvFieldValue -Row $row -ColumnName "ID").Trim()
        $hasExplicitId = -not [string]::IsNullOrWhiteSpace($rawId)
        $id = if ($hasExplicitId) { $rawId } else { [guid]::NewGuid().ToString() }

        $rawCondition = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Kondisi Perangkat", "Kondisi PC", "Kondisi")).Trim()
        $condition = switch ($rawCondition.ToLowerInvariant()) {
            "baik" { "Baik" }
            "perlu perbaikan" { "Perlu Perbaikan" }
            "rusak" { "Rusak" }
            default { if ([string]::IsNullOrWhiteSpace($rawCondition)) { "Belum diisi" } else { $rawCondition } }
        }

        $pcSpecification = Get-CsvFieldValue -Row $row -ColumnName "Spesifikasi PC"
        if ([string]::IsNullOrWhiteSpace($pcSpecification)) {
            $specParts = New-Object System.Collections.Generic.List[string]
            $colPcName = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Nama PC")).Trim()
            $colCpu = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Processor", "Prosesor")).Trim()
            $colRam = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("RAM")).Trim()
            $colStorage = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Hardisk/SSD", "Hardisk / SSD", "Storage")).Trim()
            if ($colPcName) { $specParts.Add("Nama PC: $colPcName") }
            if ($colCpu) { $specParts.Add("Processor: $colCpu") }
            if ($colRam) { $specParts.Add("RAM: $colRam") }
            if ($colStorage) { $specParts.Add("Storage: $colStorage") }
            $pcSpecification = $specParts -join "`n"
        }

        $record = [pscustomobject]@{
            id = $id
            no = $rowNumber
            building = $building
            room = $room
            pcModel = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Model PC", "Merk/Model PC", "Merk / Model PC")).Trim()
            pcYear = ConvertTo-OptionalYear -Value (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Tahun Inventaris PC", "Tahun PC")) -Label "Tahun inventaris PC"
            pcSpecification = $pcSpecification
            monitorModel = (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Model Monitor", "Monitor")).Trim()
            monitorYear = ConvertTo-OptionalYear -Value (Get-FirstCsvFieldValue -Row $row -ColumnNames @("Tahun Inventaris Monitor", "Tahun Monitor")) -Label "Tahun inventaris monitor"
            printers = $printers.ToArray()
            scanners = $scanners.ToArray()
            scannerModel = if ($scanners.Count -gt 0) { $scanners[0].model } else { "" }
            scannerYear = if ($scanners.Count -gt 0) { $scanners[0].year } else { 0 }
            condition = $condition
            notes = Get-CsvFieldValue -Row $row -ColumnName "Catatan"
        }

        if ($IncludeImportMeta) {
            $results.Add([pscustomobject]@{ Record = $record; HasExplicitId = $hasExplicitId })
        } else {
            $results.Add($record)
        }
        $rowNumber++
    }
    return $results.ToArray()
}

function Get-DatabaseRecords {
    if (-not (Test-Path -LiteralPath $databasePath -PathType Leaf)) {
        throw "File database CSV tidak ditemukan: $databasePath"
    }
    return @(Read-CsvRecordsFromPath -FilePath $databasePath)
}

function Import-DatabaseCsvBytes {
    param([byte[]]$CsvBytes)

    if ($null -eq $CsvBytes -or $CsvBytes.Length -eq 0) {
        throw "File CSV kosong atau tidak berisi data."
    }
    $text = [System.Text.Encoding]::UTF8.GetString($CsvBytes).TrimStart([char]0xFEFF)
    if ([string]::IsNullOrWhiteSpace($text)) {
        throw "File CSV kosong atau tidak berisi data."
    }

    $tempCsv = Join-Path $env:TEMP (".inventaris-import-" + [guid]::NewGuid().ToString("N") + ".csv")
    try {
        $utf8Bom = New-Object System.Text.UTF8Encoding($true)
        [System.IO.File]::WriteAllText($tempCsv, $text, $utf8Bom)
        $importedEntries = @(Read-CsvRecordsFromPath -FilePath $tempCsv -IncludeImportMeta)
    } finally {
        if (Test-Path -LiteralPath $tempCsv) { Remove-Item -LiteralPath $tempCsv -Force }
    }

    $existing = @(Get-CachedDatabaseRecords)
    $existingIds = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)
    $existingDeviceKeys = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)
    $existingContentKeys = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)

    $combined = New-Object System.Collections.Generic.List[object]
    foreach ($rec in $existing) {
        [void]$combined.Add($rec)
        if (-not [string]::IsNullOrWhiteSpace([string]$rec.id)) { [void]$existingIds.Add([string]$rec.id) }
        $devKey = Get-RecordDeviceKey -Record $rec
        if ($devKey) { [void]$existingDeviceKeys.Add($devKey) }
        [void]$existingContentKeys.Add((Get-RecordContentKey -Record $rec))
    }

    $addedCount = 0
    $skippedCount = 0
    foreach ($entry in $importedEntries) {
        $candidate = $entry.Record
        $devKey = Get-RecordDeviceKey -Record $candidate
        $contentKey = Get-RecordContentKey -Record $candidate
        $isDuplicate = ($entry.HasExplicitId -and $existingIds.Contains([string]$candidate.id)) -or
            ($devKey -and $existingDeviceKeys.Contains($devKey)) -or
            $existingContentKeys.Contains($contentKey)

        if ($isDuplicate) {
            $skippedCount++
            continue
        }

        if ($existingIds.Contains([string]$candidate.id)) {
            $candidate.id = [guid]::NewGuid().ToString()
        }
        [void]$existingIds.Add([string]$candidate.id)
        if ($devKey) { [void]$existingDeviceKeys.Add($devKey) }
        [void]$existingContentKeys.Add($contentKey)
        [void]$combined.Add($candidate)
        $addedCount++
    }

    if ($addedCount -gt 0) {
        $finalItems = @(Save-DatabaseRecordsAndRefreshCache -Records $combined.ToArray())
    } else {
        $finalItems = $existing
    }

    return @{
        items = $finalItems
        added = $addedCount
        skipped = $skippedCount
        total = $finalItems.Count
    }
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
    Initialize-LocalIpSet
}

function Initialize-LocalIpSet {
    $set = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)
    [void]$set.Add("127.0.0.1")
    [void]$set.Add("::1")
    if (-not [string]::IsNullOrWhiteSpace($script:serverIp)) { [void]$set.Add($script:serverIp) }
    try {
        foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            foreach ($uni in $nic.GetIPProperties().UnicastAddresses) {
                if ($null -ne $uni.Address) { [void]$set.Add($uni.Address.ToString()) }
            }
        }
    } catch {}
    $script:localIpSet = $set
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
$script:localIpSet = $null
$script:scanScriptCache = @{}
$script:remoteSpecsCache = @{}
$script:pushedClientSpecs = @{}

function Get-InventoryExportCsvBytes {
    $records = @(Get-CachedDatabaseRecords)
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

function Get-WmiOrCimInstances {
    param(
        [string]$ClassName,
        [string]$Namespace = "root\cimv2",
        [string]$Filter = "",
        $CimSession = $null
    )

    if ($null -ne $CimSession -or (Get-Command Get-CimInstance -ErrorAction SilentlyContinue)) {
        try {
            $params = @{ ClassName = $ClassName; Namespace = $Namespace; ErrorAction = "Stop" }
            if ($null -ne $CimSession) { $params["CimSession"] = $CimSession }
            if ($Filter) { $params["Filter"] = $Filter }
            return @(Get-CimInstance @params)
        } catch {
            if ($null -ne $CimSession) { return @() }
        }
    }
    if (Get-Command Get-WmiObject -ErrorAction SilentlyContinue) {
        try {
            $wmiParams = @{ Class = $ClassName; Namespace = $Namespace; ErrorAction = "Stop" }
            if ($Filter) { $wmiParams["Filter"] = $Filter }
            return @(Get-WmiObject @wmiParams)
        } catch {}
    }
    return @()
}

function Get-MemoryDdrLabel {
    param([object[]]$Modules)

    $typeMap = @{
        20 = "DDR"
        21 = "DDR2"
        22 = "DDR2"
        24 = "DDR3"
        26 = "DDR4"
        27 = "LPDDR"
        28 = "LPDDR2"
        29 = "LPDDR3"
        30 = "LPDDR4"
        34 = "DDR5"
        35 = "LPDDR5"
    }
    $ddr = ""
    foreach ($mod in @($Modules)) {
        $smbiosProp = $mod.PSObject.Properties["SMBIOSMemoryType"]
        $memTypeProp = $mod.PSObject.Properties["MemoryType"]
        $smbiosVal = if ($null -ne $smbiosProp -and $null -ne $smbiosProp.Value) { [int]$smbiosProp.Value } else { 0 }
        $memTypeVal = if ($null -ne $memTypeProp -and $null -ne $memTypeProp.Value) { [int]$memTypeProp.Value } else { 0 }
        if ($smbiosVal -gt 0 -and $typeMap.ContainsKey($smbiosVal)) { $ddr = $typeMap[$smbiosVal]; break }
        if ($memTypeVal -ge 20 -and $typeMap.ContainsKey($memTypeVal)) { $ddr = $typeMap[$memTypeVal]; break }
    }
    if (-not $ddr) {
        foreach ($mod in @($Modules)) {
            $clkProp = $mod.PSObject.Properties["ConfiguredClockSpeed"]
            $spdProp = $mod.PSObject.Properties["Speed"]
            $spd = if ($null -ne $clkProp -and [int]$clkProp.Value -gt 0) { [int]$clkProp.Value } elseif ($null -ne $spdProp -and [int]$spdProp.Value -gt 0) { [int]$spdProp.Value } else { 0 }
            if ($spd -ge 200 -and $spd -le 400) { $ddr = "DDR"; break }
            if ($spd -ge 533 -and $spd -le 800) { $ddr = "DDR2"; break }
            if ($spd -ge 1066 -and $spd -le 1866) { $ddr = "DDR3"; break }
            if ($spd -ge 2400 -and $spd -le 3600) { $ddr = "DDR4"; break }
            if ($spd -ge 4800) { $ddr = "DDR5"; break }
        }
    }
    return $ddr
}

function Get-StorageBrandName {
    param([string]$Model, [string]$Manufacturer = "")

    $raw = ([string]$Model).Trim()
    if (-not $raw -and $Manufacturer -and $Manufacturer -notmatch "Standard") { $raw = $Manufacturer.Trim() }
    $known = @(
        @{ Pattern = "\bSAMSUNG\b"; Label = "Samsung" },
        @{ Pattern = "\bKINGSTON\b"; Label = "Kingston" },
        @{ Pattern = "\b(WDC|WD|WESTERN DIGITAL)\b"; Label = "WD" },
        @{ Pattern = "\bSEAGATE\b|\bST\d{3,}"; Label = "Seagate" },
        @{ Pattern = "V-?GEN"; Label = "V-GEN" },
        @{ Pattern = "\bSANDISK\b"; Label = "SanDisk" },
        @{ Pattern = "\bCRUCIAL\b"; Label = "Crucial" },
        @{ Pattern = "\bADATA\b"; Label = "ADATA" },
        @{ Pattern = "\bTRANSCEND\b"; Label = "Transcend" },
        @{ Pattern = "\bTOSHIBA\b"; Label = "Toshiba" },
        @{ Pattern = "\bHITACHI\b|\bHGST\b"; Label = "HGST" },
        @{ Pattern = "\bINTEL\b"; Label = "Intel" },
        @{ Pattern = "\bMICRON\b"; Label = "Micron" },
        @{ Pattern = "\bSK\s*HYNIX\b|\bHYNIX\b"; Label = "SK Hynix" },
        @{ Pattern = "\bKIOXIA\b"; Label = "Kioxia" },
        @{ Pattern = "\bLEXAR\b"; Label = "Lexar" },
        @{ Pattern = "\bTEAM\b|\bTEAMGROUP\b"; Label = "TeamGroup" },
        @{ Pattern = "\bPNY\b"; Label = "PNY" },
        @{ Pattern = "\bPATRIOT\b"; Label = "Patriot" },
        @{ Pattern = "\bAPACER\b"; Label = "Apacer" },
        @{ Pattern = "\bGIGABYTE\b"; Label = "Gigabyte" },
        @{ Pattern = "\bCORSAIR\b"; Label = "Corsair" },
        @{ Pattern = "\bMSI\b"; Label = "MSI" },
        @{ Pattern = "\bSABRENT\b"; Label = "Sabrent" }
    )
    foreach ($entry in $known) {
        if ($raw -match $entry.Pattern) { return $entry.Label }
    }
    if ($raw -match "^([A-Za-z][A-Za-z0-9-]{1,15})") {
        $tok = $Matches[1]
        if ($tok -match "^[A-Z]+$") { return $tok.Substring(0,1) + $tok.Substring(1).ToLowerInvariant() }
        return $tok
    }
    return "Storage"
}

function Format-StorageDriveSpec {
    param([string]$Model, [string]$Manufacturer, [double]$SizeBytes)

    if ($SizeBytes -le 0) { return "" }
    $decimalGb = $SizeBytes / 1000000000.0
    if ($decimalGb -le 0) { return "" }

    $sizeText = ""
    if ($decimalGb -ge 980.0) {
        $tbExact = $decimalGb / 1000.0
        if ([math]::Abs($tbExact - 1.5) -le 0.08) {
            $sizeText = "1.5 TB"
        } else {
            $tbBy1000 = [math]::Round($decimalGb / 1000.0)
            $tbBy1024 = [math]::Round($decimalGb / 1024.0)
            $err1000 = if ($tbBy1000 -ge 1) { [math]::Abs($decimalGb - ($tbBy1000 * 1000.0)) / ($tbBy1000 * 1000.0) } else { 1.0 }
            $err1024 = if ($tbBy1024 -ge 1) { [math]::Abs($decimalGb - ($tbBy1024 * 1024.0)) / ($tbBy1024 * 1024.0) } else { 1.0 }
            $tbVal = if ($err1024 -lt $err1000) { [int64]$tbBy1024 } else { [int64]$tbBy1000 }
            if ($tbVal -lt 1) { $tbVal = 1 }
            $sizeText = "$tbVal TB"
        }
    } else {
        $tiers = @(32, 40, 60, 64, 80, 100, 120, 128, 160, 180, 240, 250, 256, 320, 400, 480, 500, 512, 640, 750, 800, 960)
        $bestTier = 0
        $bestRelDiff = 1.0
        foreach ($tier in $tiers) {
            $relDiff = [math]::Abs($decimalGb - [double]$tier) / [double]$tier
            if ($relDiff -lt $bestRelDiff) {
                $bestRelDiff = $relDiff
                $bestTier = $tier
            }
        }
        if ($bestTier -gt 0 -and $bestRelDiff -le 0.035) {
            $sizeText = "$bestTier GB"
        } else {
            $binaryGib = $SizeBytes / 1073741824.0
            $bestBinTier = 0
            $bestBinDiff = 1.0
            foreach ($tier in $tiers) {
                $relDiff = [math]::Abs($binaryGib - [double]$tier) / [double]$tier
                if ($relDiff -lt $bestBinDiff) {
                    $bestBinDiff = $relDiff
                    $bestBinTier = $tier
                }
            }
            if ($bestBinTier -gt 0 -and $bestBinDiff -le 0.03) {
                $sizeText = "$bestBinTier GB"
            } else {
                $roundedGb = [int64][math]::Max(1, [math]::Round($decimalGb, 0))
                $sizeText = "$roundedGb GB"
            }
        }
    }

    $brand = Get-StorageBrandName -Model $Model -Manufacturer $Manufacturer
    return "$brand ($sizeText)"
}

function Get-HardwareSpecsValue {
    param(
        $CimSession = $null,
        [string]$RemoteComputerName = ""
    )

    $computer = Get-WmiOrCimInstances -ClassName "Win32_ComputerSystem" -CimSession $CimSession | Select-Object -First 1
    if ($null -eq $computer) { throw "Informasi sistem komputer tidak terbaca." }
    $memModules = @(Get-WmiOrCimInstances -ClassName "Win32_PhysicalMemory" -CimSession $CimSession)
    $memoryBytes = 0.0
    foreach ($mod in $memModules) {
        if ($mod.Capacity) { $memoryBytes += [double]$mod.Capacity }
    }
    if ($memoryBytes -le 0) { $memoryBytes = [double]$computer.TotalPhysicalMemory }
    $ramGbText = if ($memoryBytes -gt 0) { "{0:N0} GB" -f [math]::Round($memoryBytes / 1GB) } else { "" }
    $ramDdr = if ($ramGbText) { Get-MemoryDdrLabel -Modules $memModules } else { "" }
    $ram = if ($ramGbText -and $ramDdr) { "$ramGbText $ramDdr" } else { $ramGbText }

    $model = (@([string]$computer.Manufacturer, [string]$computer.Model) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join " "
    $processor = @(
        Get-WmiOrCimInstances -ClassName "Win32_Processor" -CimSession $CimSession |
            ForEach-Object { ([string]$_.Name).Trim() } |
            Where-Object { $_ } |
            Select-Object -Unique
    ) -join "; "
    $disk = @(
        Get-WmiOrCimInstances -ClassName "Win32_DiskDrive" -CimSession $CimSession |
            ForEach-Object {
                if ([double]$_.Size -gt 0) {
                    Format-StorageDriveSpec -Model ([string]$_.Model) -Manufacturer ([string]$_.Manufacturer) -SizeBytes ([double]$_.Size)
                }
            } |
            Where-Object { $_ }
    ) -join "; "

    $monitorLabelList = New-Object System.Collections.Generic.List[string]
    try {
        $basicParamsByInstance = @{}
        foreach ($param in @(Get-WmiOrCimInstances -Namespace "root\wmi" -ClassName "WmiMonitorBasicDisplayParams" -CimSession $CimSession)) {
            if ($param -and $param.InstanceName) { $basicParamsByInstance[$param.InstanceName] = $param }
        }
        foreach ($monitor in @(Get-WmiOrCimInstances -Namespace "root\wmi" -ClassName "WmiMonitorID" -CimSession $CimSession)) {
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
                foreach ($pnp in @(Get-WmiOrCimInstances -ClassName "Win32_PnPEntity" -Filter "PNPClass='Monitor' AND Status='OK'" -CimSession $CimSession)) {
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
                Get-WmiOrCimInstances -ClassName "Win32_DesktopMonitor" -CimSession $CimSession |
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
    $fnWmi = ${function:Get-WmiOrCimInstances}.ToString()
    $fnDdr = ${function:Get-MemoryDdrLabel}.ToString()
    $fnBrand = ${function:Get-StorageBrandName}.ToString()
    $fnStorage = ${function:Format-StorageDriveSpec}.ToString()
    $fnSpecs = ${function:Get-HardwareSpecsValue}.ToString()
    return @"
`$ErrorActionPreference = 'Stop'
function ConvertFrom-MonitorEdidBytes {
$fnEdid
}
function Format-MonitorLabel {
$fnLabel
}
function Get-WmiOrCimInstances {
$fnWmi
}
function Get-MemoryDdrLabel {
$fnDdr
}
function Get-StorageBrandName {
$fnBrand
}
function Format-StorageDriveSpec {
$fnStorage
}
function Get-HardwareSpecsValue {
$fnSpecs
}
function Format-JsonString([string]`$Val) {
    if (`$null -eq `$Val) { return '""' }
    `$s = `$Val.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
    return '"' + `$s + '"'
}
`$specs = Get-HardwareSpecsValue
`$pairs = @()
foreach (`$k in @('machineName','model','ram','hardDisk','processor','monitorModel')) {
    `$pairs += (Format-JsonString `$k) + ':' + (Format-JsonString ([string]`$specs[`$k]))
}
`$json = '{' + (`$pairs -join ',') + '}'
`$wc = New-Object System.Net.WebClient
`$wc.Encoding = [System.Text.Encoding]::UTF8
`$wc.Headers.Add('Content-Type', 'application/json; charset=utf-8')
`$null = `$wc.UploadString('$ServerBaseUrl/api/client-specs', 'POST', `$json)
Write-Host 'Spesifikasi PC berhasil dikirim ke server inventaris.'
"@
}

function Get-RemoteClientHardwareSpecs {
    param(
        [string]$ClientIp,
        [switch]$FastOnly
    )

    $nowTicks = [DateTime]::UtcNow.Ticks
    if ($script:pushedClientSpecs.ContainsKey($ClientIp)) {
        $pushed = $script:pushedClientSpecs[$ClientIp]
        if (($nowTicks - $pushed.Ticks) -lt ([TimeSpan]::FromMinutes(15).Ticks)) {
            return $pushed.Value
        }
    }
    if ($script:remoteSpecsCache.ContainsKey($ClientIp)) {
        $cached = $script:remoteSpecsCache[$ClientIp]
        if (($nowTicks - $cached.Ticks) -lt ([TimeSpan]::FromMinutes(5).Ticks)) {
            return $cached.Value
        }
    }
    if ($FastOnly) { return $null }

    $protocols = New-Object System.Collections.Generic.List[string]
    if (Test-TcpPortOpen -HostName $ClientIp -Port 5985 -TimeoutMs 180) { [void]$protocols.Add("Wsman") }
    if (Test-TcpPortOpen -HostName $ClientIp -Port 135 -TimeoutMs 180) { [void]$protocols.Add("Dcom") }

    $specsValue = $null
    foreach ($proto in $protocols) {
        $session = $null
        try {
            $opt = New-CimSessionOption -Protocol $proto
            $session = New-CimSession -ComputerName $ClientIp -OperationTimeoutSec 1 -SkipTestConnection -SessionOption $opt -ErrorAction Stop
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
        $gzip = New-Object System.IO.Compression.GzipStream($memory, [System.IO.Compression.CompressionLevel]::Fastest, $true)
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

function New-ItemsCacheEntry {
    param(
        [object[]]$Items,
        [int64]$Stamp
    )
    $normalized = @($Items)
    for ($idx = 0; $idx -lt $normalized.Count; $idx++) {
        $normalized[$idx].no = $idx + 1
    }
    $json = ConvertTo-Json -InputObject @{ items = $normalized } -Depth 7 -Compress
    $raw = [System.Text.Encoding]::UTF8.GetBytes($json)
    $gzip = Compress-GzipBytes -Data $raw
    $etag = '"' + "items-$Stamp-$($raw.Length)" + '"'
    return [pscustomobject]@{
        Stamp = $Stamp
        Items = $normalized
        RawBytes = $raw
        GzipBytes = $gzip
        ETag = $etag
    }
}

function Get-ItemsCacheEntry {
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($databasePath).Ticks
    if ($null -ne $script:itemsCache -and $script:itemsCache.Stamp -eq $stamp) {
        return $script:itemsCache
    }
    $items = @(Get-DatabaseRecords)
    $script:itemsCache = New-ItemsCacheEntry -Items $items -Stamp $stamp
    return $script:itemsCache
}

function Get-CachedDatabaseRecords {
    $entry = Get-ItemsCacheEntry
    return @($entry.Items)
}

function Save-DatabaseRecordsAndRefreshCache {
    param([object[]]$Records)

    $list = @($Records)
    for ($idx = 0; $idx -lt $list.Count; $idx++) {
        $list[$idx].no = $idx + 1
    }
    Write-DatabaseRecords -Records $list
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($databasePath).Ticks
    $script:itemsCache = New-ItemsCacheEntry -Items $list -Stamp $stamp
    return $script:itemsCache.Items
}

function Send-JsonResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        $Value,
        $Request = $null
    )
    $json = ConvertTo-Json -InputObject $Value -Depth 7 -Compress
    $body = [System.Text.Encoding]::UTF8.GetBytes($json)
    if ($null -ne $Request -and $body.Length -ge 512 -and (Test-AcceptsGzip -Request $Request)) {
        $gz = Compress-GzipBytes -Data $body
        if ($gz.Length -lt $body.Length) {
            Send-HttpResponse -Stream $Stream -StatusCode $StatusCode -StatusText $StatusText `
                -ContentType "application/json; charset=utf-8" -Body $gz -ContentEncoding "gzip" -VaryAcceptEncoding
            return
        }
    }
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
    if ($null -ne $script:localIpSet) { return $script:localIpSet.Contains($target) }
    return $false
}

function Read-HttpRequest {
    param([System.Net.Sockets.NetworkStream]$Stream)

    $rawBuffer = New-Object System.IO.MemoryStream
    $chunk = New-Object byte[] 8192
    $headerEndIndex = -1
    $alreadyReadBodyCount = 0
    $bodyStartOffset = 0
    try {
        while ($headerEndIndex -lt 0) {
            $bytesRead = $Stream.Read($chunk, 0, $chunk.Length)
            if ($bytesRead -le 0) { break }
            $prevLen = [int]$rawBuffer.Length
            $rawBuffer.Write($chunk, 0, $bytesRead)
            $buf = $rawBuffer.GetBuffer()
            $totalLen = [int]$rawBuffer.Length
            $scanStart = [math]::Max(0, $prevLen - 3)
            for ($i = $scanStart; $i -le ($totalLen - 4); $i++) {
                if ($buf[$i] -eq 13 -and $buf[$i + 1] -eq 10 -and $buf[$i + 2] -eq 13 -and $buf[$i + 3] -eq 10) {
                    $headerEndIndex = $i
                    break
                }
            }
            if ($headerEndIndex -lt 0 -and $totalLen -ge 16384) {
                throw "Header permintaan terlalu besar."
            }
        }
        if ($headerEndIndex -lt 0) {
            if ($rawBuffer.Length -eq 0) { throw "Koneksi ditutup sebelum permintaan dikirim." }
            $headerText = [System.Text.Encoding]::ASCII.GetString($rawBuffer.GetBuffer(), 0, [int]$rawBuffer.Length)
            $bodyStartOffset = [int]$rawBuffer.Length
        } else {
            if ($headerEndIndex -gt 16384) { throw "Header permintaan terlalu besar." }
            $headerText = [System.Text.Encoding]::ASCII.GetString($rawBuffer.GetBuffer(), 0, $headerEndIndex)
            $bodyStartOffset = $headerEndIndex + 4
            $alreadyReadBodyCount = [int]$rawBuffer.Length - $bodyStartOffset
        }

        $lines = $headerText -split "`r`n"
        if ($lines.Count -lt 1 -or [string]::IsNullOrWhiteSpace($lines[0])) { throw "Format permintaan tidak valid." }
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
        if ($contentLength -lt 0 -or $contentLength -gt 5242880) { throw "Isi permintaan terlalu besar (maksimal 5 MB)." }
        $body = New-Object byte[] $contentLength
        $offset = 0
        if ($contentLength -gt 0 -and $alreadyReadBodyCount -gt 0) {
            $toCopy = [math]::Min($contentLength, $alreadyReadBodyCount)
            [System.Array]::Copy($rawBuffer.GetBuffer(), $bodyStartOffset, $body, 0, $toCopy)
            $offset = $toCopy
        }
    } finally {
        $rawBuffer.Dispose()
    }

    while ($offset -lt $contentLength) {
        $read = $Stream.Read($body, $offset, $contentLength - $offset)
        if ($read -le 0) { throw "Isi permintaan tidak lengkap." }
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
                if (-not $script:scanScriptCache.ContainsKey($hostHeader)) {
                    $scanScript = Get-ClientScanScriptText -ServerBaseUrl ("http://" + $hostHeader)
                    $script:scanScriptCache[$hostHeader] = [System.Text.Encoding]::UTF8.GetBytes($scanScript)
                }
                Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" -ContentType "text/plain; charset=utf-8" -Body $script:scanScriptCache[$hostHeader]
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
                    if ($null -ne $script:specsCache -and ($nowTicks - $script:specsCache.Ticks) -lt ([TimeSpan]::FromMinutes(10).Ticks)) {
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $script:specsCache.Value -Request $request
                    } else {
                        $specsValue = Get-HardwareSpecsValue
                        $script:specsCache = [pscustomobject]@{ Ticks = [DateTime]::UtcNow.Ticks; Value = $specsValue }
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $specsValue -Request $request
                    }
                } else {
                    $remoteIpText = $remoteAddress.ToString()
                    $fastMode = $request.Uri.Query -match '(?:^|[?&])mode=fast(?:&|$)'
                    $remoteSpecs = Get-RemoteClientHardwareSpecs -ClientIp $remoteIpText -FastOnly:$fastMode
                    if ($null -ne $remoteSpecs) {
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $remoteSpecs -Request $request
                    } else {
                        Send-JsonResponse -Stream $stream -StatusCode 403 -StatusText "Forbidden" -Value @{ error = "PC klien tidak mengizinkan deteksi jarak jauh (WinRM/WMI). Gunakan deteksi browser atau isi manual." }
                    }
                }
            } elseif ($path -eq "/api/import" -and $method -eq "POST") {
                try {
                    $importResult = Import-DatabaseCsvBytes -CsvBytes $request.Body
                    Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $importResult -Request $request
                } catch {
                    Send-JsonResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Value @{ error = $_.Exception.Message }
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

                $items = @(Get-CachedDatabaseRecords)
                $found = $false
                for ($index = 0; $index -lt $items.Count; $index++) {
                    if ($items[$index].id -eq $record.id) {
                        $items[$index] = $record
                        $found = $true
                        break
                    }
                }
                if (-not $found) { $items = @($items) + @($record) }
                $null = Save-DatabaseRecordsAndRefreshCache -Records $items
                Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "application/json; charset=utf-8" -CacheEntry $script:itemsCache
            } elseif ($path.StartsWith("/api/items/") -and $method -eq "DELETE") {
                $id = [uri]::UnescapeDataString($path.Substring("/api/items/".Length))
                $items = @(Get-CachedDatabaseRecords)
                $remaining = @($items | Where-Object { $_.id -ne $id })
                if ($remaining.Count -eq $items.Count) {
                    Send-JsonResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Value @{ error = "Data tidak ditemukan di database CSV." }
                    continue
                }
                $null = Save-DatabaseRecordsAndRefreshCache -Records $remaining
                Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "application/json; charset=utf-8" -CacheEntry $script:itemsCache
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
