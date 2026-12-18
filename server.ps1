param(
    [switch]$NoBrowser,
    [int]$Port = 8765
)

$ErrorActionPreference = "Stop"

$startupErrorLog = Join-Path $env:TEMP "inventaris-server-error.log"
$activeServerFile = Join-Path $env:TEMP "inventaris-server-active.txt"
try {
    if (Test-Path -LiteralPath $startupErrorLog -PathType Leaf) {
        Remove-Item -LiteralPath $startupErrorLog -Force -ErrorAction SilentlyContinue
    }
} catch {}

function Write-StartupErrorLog {
    param([string]$Message)
    try {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($startupErrorLog, $Message, $utf8NoBom)
    } catch {}
}

try {
    Add-Type -AssemblyName System.Web.Extensions
    Add-Type -AssemblyName Microsoft.VisualBasic
} catch {
    $msg = "Waduh, komponen .NET Framework yang dibutuhin gagal dimuat nih: $($_.Exception.Message)"
    Write-StartupErrorLog -Message $msg
    Write-Error $msg
    exit 1
}

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$databasePath = Join-Path (Join-Path $root "database") "datainventarisit2026.csv"
$port = $Port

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

function New-JsonSerializer {
    $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $ser.MaxJsonLength = [int]::MaxValue
    return $ser
}

function ConvertTo-FastJson {
    param([object]$Value)
    $ser = New-JsonSerializer
    return $ser.Serialize($Value)
}

function ConvertFrom-FastJson {
    param([string]$JsonText)
    if ([string]::IsNullOrWhiteSpace($JsonText)) {
        throw "Payload JSON kosong."
    }
    $ser = New-JsonSerializer
    return $ser.DeserializeObject($JsonText)
}

function Get-ObjProp {
    param([object]$Obj, [string]$Name)
    if ($null -eq $Obj) { return $null }
    if ($Obj -is [System.Collections.IDictionary]) {
        foreach ($k in $Obj.Keys) {
            if ([string]::Equals([string]$k, $Name, [System.StringComparison]::OrdinalIgnoreCase)) {
                return $Obj[$k]
            }
        }
        return $null
    }
    $prop = $Obj.PSObject.Properties[$Name]
    if ($null -ne $prop) { return $prop.Value }
    return $null
}

function Test-ObjHasProp {
    param([object]$Obj, [string]$Name)
    if ($null -eq $Obj) { return $false }
    if ($Obj -is [System.Collections.IDictionary]) {
        foreach ($k in $Obj.Keys) {
            if ([string]::Equals([string]$k, $Name, [System.StringComparison]::OrdinalIgnoreCase)) {
                return $true
            }
        }
        return $false
    }
    return ($null -ne $Obj.PSObject.Properties[$Name])
}

function ConvertTo-OptionalYear {
    param([object]$Value, [string]$Label, [switch]$RejectZero)

    $raw = ([string]$Value).Trim()
    if ([string]::IsNullOrWhiteSpace($raw)) { return 0 }
    if ($raw -eq "0" -and -not $RejectZero) { return 0 }
    $year = 0
    if ($raw -notmatch '^[1-9]\d{3}$' -or -not [int]::TryParse($raw, [ref]$year)) {
        throw "$Label tidak valid. Mohon masukkan format tahun 4 digit angka (contoh: 2026)."
    }
    return $year
}

function Format-OptionalYear {
    param([object]$Value)

    $year = 0
    if ([int]::TryParse([string]$Value, [ref]$year) -and $year -ge 1000 -and $year -le 9999) { return [string]$year }
    return ""
}

function Resolve-CanonicalBuildingName {
    param([string]$Building, [string]$Room = "")

    $trimmed = ([string]$Building).Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed)) { return "" }
    $upper = $trimmed.ToUpperInvariant()
    switch ($upper) {
        "POLIKLINIK" { return "POLIKLINIK" }
        "RAWAT JALAN" { return "POLIKLINIK" }
        "RUANG RAWAT JALAN" { return "POLIKLINIK" }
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

function Get-RowFieldByName {
    param(
        [string[]]$Fields,
        $HeaderMap,
        [string]$ColumnName
    )
    $idx = 0
    if ($null -ne $HeaderMap -and $HeaderMap.TryGetValue($ColumnName, [ref]$idx)) {
        if ($idx -ge 0 -and $idx -lt $Fields.Length -and $null -ne $Fields[$idx]) {
            return [string]$Fields[$idx]
        }
    }
    return ""
}

function Get-FirstRowFieldByNames {
    param(
        [string[]]$Fields,
        $HeaderMap,
        [string[]]$ColumnNames
    )
    foreach ($name in $ColumnNames) {
        $val = Get-RowFieldByName -Fields $Fields -HeaderMap $HeaderMap -ColumnName $name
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

    $pcName = Get-ExtractedPcName -Specification ([string]$Record["pcSpecification"])
    if ([string]::IsNullOrWhiteSpace($pcName)) { return "" }
    $b = Normalize-CompareText -Text ([string]$Record["building"])
    $r = Normalize-CompareText -Text ([string]$Record["room"])
    return "$b|$r|$pcName"
}

function Get-RecordContentKey {
    param($Record)

    $prnList = New-Object System.Collections.Generic.List[string]
    foreach ($p in @($Record["printers"])) {
        if ($null -eq $p) { continue }
        [void]$prnList.Add("$(Normalize-CompareText ([string]$p['model']))~$($p['year'])~$(Normalize-CompareText ([string]$p['condition']))")
    }
    $scnList = New-Object System.Collections.Generic.List[string]
    foreach ($s in @($Record["scanners"])) {
        if ($null -eq $s) { continue }
        [void]$scnList.Add("$(Normalize-CompareText ([string]$s['model']))~$($s['year'])~$(Normalize-CompareText ([string]$s['condition']))")
    }
    return @(
        (Normalize-CompareText ([string]$Record["building"])),
        (Normalize-CompareText ([string]$Record["room"])),
        (Normalize-CompareText ([string]$Record["pcModel"])),
        [string]([int]$Record["pcYear"]),
        (Normalize-CompareText ([string]$Record["pcSpecification"])),
        (Normalize-CompareText ([string]$Record["monitorModel"])),
        [string]([int]$Record["monitorYear"]),
        ($prnList -join "^"),
        ($scnList -join "^"),
        (Normalize-CompareText ([string]$Record["condition"])),
        (Normalize-CompareText ([string]$Record["notes"]))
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
    $fsProbe = $null
    $srProbe = $null
    try {
        $fsProbe = New-Object System.IO.FileStream($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $srProbe = New-Object System.IO.StreamReader($fsProbe, [System.Text.Encoding]::UTF8, $true)
        while (-not $srProbe.EndOfStream) {
            $line = $srProbe.ReadLine()
            if (-not [string]::IsNullOrWhiteSpace($line)) {
                $firstLine = $line.TrimStart([char]0xFEFF).Trim()
                break
            }
        }
    } finally {
        if ($null -ne $srProbe) { $srProbe.Dispose() }
        elseif ($null -ne $fsProbe) { $fsProbe.Dispose() }
    }

    if ([string]::IsNullOrWhiteSpace($firstLine)) { return @() }
    $delimiter = if ($firstLine.Contains(";") -and -not $firstLine.Contains(",")) { ";" } else { "," }

    if ($IncludeImportMeta) {
        $headerLower = $firstLine.ToLowerInvariant()
        if (-not $headerLower.Contains("lokasi gedung") -or -not $headerLower.Contains("ruangan")) {
            throw "Format CSV tidak sesuai. Pastikan file CSV memiliki kolom 'Lokasi Gedung' dan 'Ruangan'."
        }
    }

    $results = New-Object System.Collections.Generic.List[object]
    $fs = $null
    $sr = $null
    $parser = $null
    try {
        $fs = New-Object System.IO.FileStream($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8, $true)
        $parser = New-Object Microsoft.VisualBasic.FileIO.TextFieldParser($sr)
        $parser.TextFieldType = [Microsoft.VisualBasic.FileIO.FieldType]::Delimited
        $parser.SetDelimiters($delimiter)
        $parser.HasFieldsEnclosedInQuotes = $true
        $parser.TrimWhiteSpace = $false

        $headerMap = $null
        while (-not $parser.EndOfData) {
            $fields = $parser.ReadFields()
            if ($null -eq $fields -or $fields.Length -eq 0) { continue }
            $hasAnyText = $false
            foreach ($f in $fields) {
                if (-not [string]::IsNullOrWhiteSpace($f)) { $hasAnyText = $true; break }
            }
            if (-not $hasAnyText) { continue }

            $headerMap = New-Object "System.Collections.Generic.Dictionary[string,int]" ([System.StringComparer]::OrdinalIgnoreCase)
            for ($col = 0; $col -lt $fields.Length; $col++) {
                $colName = ([string]$fields[$col]).TrimStart([char]0xFEFF).Trim()
                if ($colName -and -not $headerMap.ContainsKey($colName)) {
                    $headerMap[$colName] = $col
                }
            }
            break
        }

        if ($null -eq $headerMap -or $headerMap.Count -eq 0) { return @() }

        $rowNumber = 1
        while (-not $parser.EndOfData) {
            $fields = $parser.ReadFields()
            if ($null -eq $fields -or $fields.Length -eq 0) { continue }

            $rawBuilding = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Lokasi Gedung")).Trim()
            $room = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Ruangan")).Trim()
            $building = Resolve-CanonicalBuildingName -Building $rawBuilding -Room $room
            if ([string]::IsNullOrWhiteSpace($building) -and [string]::IsNullOrWhiteSpace($room)) { continue }

            $printerCountText = Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Jumlah Printer")
            $printerCount = 0
            if (-not [string]::IsNullOrWhiteSpace($printerCountText) -and
                (-not [int]::TryParse($printerCountText, [ref]$printerCount) -or $printerCount -lt 0 -or $printerCount -gt 5)) {
                throw "Jumlah printer di CSV harus antara 0 sampai 5."
            }
            $printers = New-Object System.Collections.Generic.List[object]
            for ($printerIndex = 0; $printerIndex -lt $printerCount; $printerIndex++) {
                $slot = $printerIndex + 1
                $printerYear = ConvertTo-OptionalYear -Value (Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Printer $slot Tahun Inventaris") -Label "Tahun inventaris printer $slot"
                $printerCondition = (Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Printer $slot Kondisi").Trim()
                if ([string]::IsNullOrWhiteSpace($printerCondition)) { $printerCondition = "Belum diisi" }
                [void]$printers.Add(@{
                    model = Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Printer $slot Model"
                    year = $printerYear
                    condition = $printerCondition
                })
            }

            $scannerCountText = Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Jumlah Scanner")
            $scannerCount = 0
            if (-not [string]::IsNullOrWhiteSpace($scannerCountText) -and
                (-not [int]::TryParse($scannerCountText, [ref]$scannerCount) -or $scannerCount -lt 0 -or $scannerCount -gt 5)) {
                throw "Jumlah scanner di CSV harus antara 0 sampai 5."
            }
            $scanners = New-Object System.Collections.Generic.List[object]
            for ($scannerIndex = 0; $scannerIndex -lt $scannerCount; $scannerIndex++) {
                $slot = $scannerIndex + 1
                $scannerYear = ConvertTo-OptionalYear -Value (Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Scanner $slot Tahun Inventaris") -Label "Tahun inventaris scanner $slot"
                $scannerCondition = (Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Scanner $slot Kondisi").Trim()
                if ([string]::IsNullOrWhiteSpace($scannerCondition)) { $scannerCondition = "Belum diisi" }
                [void]$scanners.Add(@{
                    model = Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Scanner $slot Model"
                    year = $scannerYear
                    condition = $scannerCondition
                })
            }

            $rawId = (Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "ID").Trim()
            $hasExplicitId = -not [string]::IsNullOrWhiteSpace($rawId)
            $id = if ($hasExplicitId) { $rawId } else { [guid]::NewGuid().ToString() }

            $rawCondition = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Kondisi Perangkat", "Kondisi PC", "Kondisi")).Trim()
            $condition = switch ($rawCondition.ToLowerInvariant()) {
                "baik" { "Baik" }
                "perlu perbaikan" { "Perlu Perbaikan" }
                "rusak" { "Rusak" }
                default { if ([string]::IsNullOrWhiteSpace($rawCondition)) { "Belum diisi" } else { $rawCondition } }
            }

            $pcSpecification = Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Spesifikasi PC"
            if ([string]::IsNullOrWhiteSpace($pcSpecification)) {
                $specParts = New-Object System.Collections.Generic.List[string]
                $colPcName = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Nama PC")).Trim()
                $colCpu = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Processor", "Prosesor")).Trim()
                $colRam = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("RAM")).Trim()
                $colStorage = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Hardisk/SSD", "Hardisk / SSD", "Storage")).Trim()
                if ($colPcName) { [void]$specParts.Add("Nama PC: $colPcName") }
                if ($colCpu) { [void]$specParts.Add("Processor: $colCpu") }
                if ($colRam) { [void]$specParts.Add("RAM: $colRam") }
                if ($colStorage) { [void]$specParts.Add("Storage: $colStorage") }
                $pcSpecification = $specParts -join "`n"
            }

            # Format ringkas hasil ekspor: kolom "Printer" / "Scanner" berisi teks multi-baris.
            if ($printers.Count -eq 0) {
                $parsedPrinters = ConvertFrom-PeripheralCsvText -Text (Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Printer") -Label "Printer"
                foreach ($entry in $parsedPrinters) { [void]$printers.Add($entry) }
            }
            if ($scanners.Count -eq 0) {
                $parsedScanners = ConvertFrom-PeripheralCsvText -Text (Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Scanner") -Label "Scanner"
                foreach ($entry in $parsedScanners) { [void]$scanners.Add($entry) }
            }

            $scannersArr = $scanners.ToArray()
            $record = @{
                id = $id
                no = $rowNumber
                building = $building
                room = $room
                pcModel = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Model PC", "Merk/Model PC", "Merk / Model PC")).Trim()
                pcYear = ConvertTo-OptionalYear -Value (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Tahun Inventaris PC", "Tahun PC")) -Label "Tahun inventaris PC"
                pcSpecification = $pcSpecification
                monitorModel = (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Model Monitor", "Monitor")).Trim()
                monitorYear = ConvertTo-OptionalYear -Value (Get-FirstRowFieldByNames -Fields $fields -HeaderMap $headerMap -ColumnNames @("Tahun Inventaris Monitor", "Tahun Monitor")) -Label "Tahun inventaris monitor"
                printers = $printers.ToArray()
                scanners = $scannersArr
                scannerModel = if ($scannersArr.Length -gt 0) { $scannersArr[0]["model"] } else { "" }
                scannerYear = if ($scannersArr.Length -gt 0) { $scannersArr[0]["year"] } else { 0 }
                condition = $condition
                notes = Get-RowFieldByName -Fields $fields -HeaderMap $headerMap -ColumnName "Catatan"
            }

            if ($IncludeImportMeta) {
                [void]$results.Add(@{ Record = $record; HasExplicitId = $hasExplicitId })
            } else {
                [void]$results.Add($record)
            }
            $rowNumber++
        }
    } finally {
        if ($null -ne $parser) { $parser.Dispose() }
        elseif ($null -ne $sr) { $sr.Dispose() }
        elseif ($null -ne $fs) { $fs.Dispose() }
    }

    return $results.ToArray()
}

function Get-DatabaseRecords {
    $dbPath = $SyncState.DatabasePath
    if (-not (Test-Path -LiteralPath $dbPath -PathType Leaf)) {
        throw "File database CSV tidak ditemukan: $dbPath"
    }
    return @(Read-CsvRecordsFromPath -FilePath $dbPath)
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
        if (Test-Path -LiteralPath $tempCsv) { Remove-Item -LiteralPath $tempCsv -Force -ErrorAction SilentlyContinue }
    }

    [System.Threading.Monitor]::Enter($SyncState.DbLock)
    try {
        $existing = @(Get-CachedDatabaseRecordsUnlocked)
        $existingIds = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)
        $existingDeviceKeys = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)
        $existingContentKeys = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)

        $combined = New-Object System.Collections.Generic.List[object]
        foreach ($rec in $existing) {
            [void]$combined.Add($rec)
            $recId = [string]$rec["id"]
            if (-not [string]::IsNullOrWhiteSpace($recId)) { [void]$existingIds.Add($recId) }
            $devKey = Get-RecordDeviceKey -Record $rec
            if ($devKey) { [void]$existingDeviceKeys.Add($devKey) }
            [void]$existingContentKeys.Add((Get-RecordContentKey -Record $rec))
        }

        $addedCount = 0
        $skippedCount = 0
        foreach ($entry in $importedEntries) {
            $candidate = $entry["Record"]
            $devKey = Get-RecordDeviceKey -Record $candidate
            $contentKey = Get-RecordContentKey -Record $candidate
            $candId = [string]$candidate["id"]
            $isDuplicate = ($entry["HasExplicitId"] -and $existingIds.Contains($candId)) -or
                ($devKey -and $existingDeviceKeys.Contains($devKey)) -or
                $existingContentKeys.Contains($contentKey)

            if ($isDuplicate) {
                $skippedCount++
                continue
            }

            if ($existingIds.Contains($candId)) {
                $candId = [guid]::NewGuid().ToString()
                $candidate["id"] = $candId
            }
            [void]$existingIds.Add($candId)
            if ($devKey) { [void]$existingDeviceKeys.Add($devKey) }
            [void]$existingContentKeys.Add($contentKey)
            [void]$combined.Add($candidate)
            $addedCount++
        }

        if ($addedCount -gt 0) {
            $entryOut = Save-DatabaseRecordsAndRefreshCacheUnlocked -Records $combined.ToArray()
            $finalItems = $entryOut.Items
            $etag = $entryOut.ETag
        } else {
            $entryOut = Get-ItemsCacheEntryUnlocked
            $finalItems = $entryOut.Items
            $etag = $entryOut.ETag
        }

        return @{
            Result = @{
                items = $finalItems
                added = $addedCount
                skipped = $skippedCount
                total = $finalItems.Length
            }
            ETag = $etag
        }
    } finally {
        [System.Threading.Monitor]::Exit($SyncState.DbLock)
    }
}

function Append-CsvCell {
    param([System.Text.StringBuilder]$Sb, [string]$Value, [bool]$TrailingComma = $true)
    $text = if ($null -eq $Value) { "" } else { [string]$Value }
    [void]$Sb.Append('"')
    if ($text.IndexOf('"') -ge 0) {
        [void]$Sb.Append($text.Replace('"', '""'))
    } else {
        [void]$Sb.Append($text)
    }
    [void]$Sb.Append('"')
    if ($TrailingComma) { [void]$Sb.Append(',') }
}

function Convert-RecordsToCsvBytes {
    param([object[]]$Records)

    $sb = New-Object System.Text.StringBuilder(4096)
    [void]$sb.Append([char]0xFEFF)
    for ($hIdx = 0; $hIdx -lt $SyncState.Headers.Length; $hIdx++) {
        Append-CsvCell -Sb $sb -Value $SyncState.Headers[$hIdx] -TrailingComma ($hIdx -lt ($SyncState.Headers.Length - 1))
    }
    [void]$sb.Append("`r`n")

    $rowNumber = 1
    foreach ($record in @($Records)) {
        if ($null -eq $record) { continue }
        $printers = @($record["printers"])
        $scanners = @($record["scanners"])
        if ($scanners.Count -eq 0 -and -not [string]::IsNullOrWhiteSpace([string]$record["scannerModel"])) {
            $scanners = @(@{ model = $record["scannerModel"]; year = $record["scannerYear"]; condition = "Belum diisi" })
        }
        $printerCount = [math]::Min(5, $printers.Count)
        $scannerCount = [math]::Min(5, $scanners.Count)

        Append-CsvCell -Sb $sb -Value ([string]$rowNumber)
        Append-CsvCell -Sb $sb -Value ([string]$record["building"])
        Append-CsvCell -Sb $sb -Value ([string]$record["room"])
        Append-CsvCell -Sb $sb -Value ([string]$record["pcModel"])
        Append-CsvCell -Sb $sb -Value (Format-OptionalYear -Value $record["pcYear"])
        Append-CsvCell -Sb $sb -Value ([string]$record["pcSpecification"])
        Append-CsvCell -Sb $sb -Value ([string]$record["monitorModel"])
        Append-CsvCell -Sb $sb -Value (Format-OptionalYear -Value $record["monitorYear"])
        Append-CsvCell -Sb $sb -Value ($(if ($printerCount -gt 0) { "Ya" } else { "Tidak" }))
        Append-CsvCell -Sb $sb -Value ([string]$printerCount)
        for ($i = 0; $i -lt 5; $i++) {
            if ($i -lt $printerCount) {
                Append-CsvCell -Sb $sb -Value ([string]$printers[$i]["model"])
                Append-CsvCell -Sb $sb -Value (Format-OptionalYear -Value $printers[$i]["year"])
            } else {
                Append-CsvCell -Sb $sb -Value ""
                Append-CsvCell -Sb $sb -Value ""
            }
        }
        Append-CsvCell -Sb $sb -Value ($(if ($scannerCount -gt 0) { "Ya" } else { "Tidak" }))
        Append-CsvCell -Sb $sb -Value ([string]$scannerCount)
        for ($i = 0; $i -lt 5; $i++) {
            if ($i -lt $scannerCount) {
                Append-CsvCell -Sb $sb -Value ([string]$scanners[$i]["model"])
                Append-CsvCell -Sb $sb -Value (Format-OptionalYear -Value $scanners[$i]["year"])
            } else {
                Append-CsvCell -Sb $sb -Value ""
                Append-CsvCell -Sb $sb -Value ""
            }
        }
        Append-CsvCell -Sb $sb -Value ([string]$record["condition"])
        Append-CsvCell -Sb $sb -Value ([string]$record["notes"])
        Append-CsvCell -Sb $sb -Value ([string]$record["id"])
        for ($i = 0; $i -lt 5; $i++) {
            $cond = if ($i -lt $printerCount -and -not [string]::IsNullOrWhiteSpace([string]$printers[$i]["condition"])) { [string]$printers[$i]["condition"] } else { "Belum diisi" }
            Append-CsvCell -Sb $sb -Value $cond
        }
        for ($i = 0; $i -lt 5; $i++) {
            $cond = if ($i -lt $scannerCount -and -not [string]::IsNullOrWhiteSpace([string]$scanners[$i]["condition"])) { [string]$scanners[$i]["condition"] } else { "Belum diisi" }
            Append-CsvCell -Sb $sb -Value $cond -TrailingComma ($i -lt 4)
        }
        [void]$sb.Append("`r`n")
        $rowNumber++
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    return $utf8NoBom.GetBytes($sb.ToString())
}

function Write-DatabaseRecords {
    param([object[]]$Records)

    $dbPath = $SyncState.DatabasePath
    $bytes = Convert-RecordsToCsvBytes -Records $Records
    $databaseFolder = Split-Path -Parent $dbPath
    $temporaryPath = Join-Path $databaseFolder (".inventaris-" + [guid]::NewGuid().ToString("N") + ".tmp")
    $backupPath = $temporaryPath + ".bak"
    try {
        [System.IO.File]::WriteAllBytes($temporaryPath, $bytes)
        $written = $false
        $lastEx = $null
        for ($attempt = 0; $attempt -lt 3; $attempt++) {
            try {
                if (Test-Path -LiteralPath $dbPath -PathType Leaf) {
                    [System.IO.File]::Replace($temporaryPath, $dbPath, $backupPath)
                } else {
                    [System.IO.File]::Move($temporaryPath, $dbPath)
                }
                $written = $true
                break
            } catch [System.IO.IOException] {
                $lastEx = $_.Exception
                Start-Sleep -Milliseconds 80
            }
        }
        if (-not $written) {
            throw "File database CSV sedang dibuka atau dikunci aplikasi lain (mis. Excel). Tutup file tersebut lalu coba lagi. ($($lastEx.Message))"
        }
    } finally {
        if (Test-Path -LiteralPath $backupPath) { Remove-Item -LiteralPath $backupPath -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $temporaryPath) { Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction SilentlyContinue }
    }
}

function Get-ServerIPv4Address {
    $candidates = New-Object System.Collections.Generic.List[object]
    try {
        foreach ($networkInterface in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            if ($networkInterface.OperationalStatus -ne [System.Net.NetworkInformation.OperationalStatus]::Up -or
                $networkInterface.NetworkInterfaceType -eq [System.Net.NetworkInformation.NetworkInterfaceType]::Loopback -or
                $networkInterface.NetworkInterfaceType -eq [System.Net.NetworkInformation.NetworkInterfaceType]::Tunnel) {
                continue
            }

            $properties = $networkInterface.GetIPProperties()
            $hasGateway = @($properties.GatewayAddresses |
                Where-Object { $_.Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork -and -not $_.Address.ToString().Equals("0.0.0.0") }).Count -gt 0
            $ifaceName = "$($networkInterface.Name) $($networkInterface.Description)"
            $isVirtual = $ifaceName -match 'vEthernet|WSL|Hyper-V|VirtualBox|VMware|Loopback|TAP-|TUN|Tailscale|ZeroTier|WireGuard|OpenVPN'
            $isLanWifi = $networkInterface.NetworkInterfaceType -in @(
                [System.Net.NetworkInformation.NetworkInterfaceType]::Ethernet,
                [System.Net.NetworkInformation.NetworkInterfaceType]::GigabitEthernet,
                [System.Net.NetworkInformation.NetworkInterfaceType]::FastEthernetT,
                [System.Net.NetworkInformation.NetworkInterfaceType]::Wireless80211
            )

            foreach ($unicastAddress in $properties.UnicastAddresses) {
                $address = $unicastAddress.Address
                if ($address.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork -or
                    [System.Net.IPAddress]::IsLoopback($address) -or $address.ToString().StartsWith("169.254.")) {
                    continue
                }
                $priority = if ($isLanWifi -and -not $isVirtual -and $hasGateway) { 0 }
                    elseif (-not $isVirtual -and $hasGateway) { 1 }
                    elseif ($isLanWifi -and -not $isVirtual) { 2 }
                    elseif ($hasGateway) { 3 }
                    else { 4 }
                [void]$candidates.Add([pscustomobject]@{
                    Address = $address.ToString()
                    Priority = $priority
                })
            }
        }
    } catch {}

    if ($candidates.Count -gt 0) {
        $selected = $candidates | Sort-Object Priority, Address | Select-Object -First 1
        if ($null -ne $selected -and -not [string]::IsNullOrWhiteSpace($selected.Address)) {
            return $selected.Address
        }
    }

    $probe = New-Object System.Net.Sockets.UdpClient
    try {
        $probe.Connect([System.Net.IPAddress]::Parse("192.0.2.1"), 9)
        $routeAddress = ([System.Net.IPEndPoint]$probe.Client.LocalEndPoint).Address
        if (-not [System.Net.IPAddress]::IsLoopback($routeAddress) -and
            -not $routeAddress.ToString().StartsWith("169.254.")) {
            return $routeAddress.ToString()
        }
    } catch {
    } finally {
        $probe.Dispose()
    }

    return "127.0.0.1"
}

function Initialize-LocalIpSet {
    param([string]$ServerIp)
    $set = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::OrdinalIgnoreCase)
    [void]$set.Add("127.0.0.1")
    [void]$set.Add("::1")
    if (-not [string]::IsNullOrWhiteSpace($ServerIp) -and $ServerIp -ne "0.0.0.0") { [void]$set.Add($ServerIp) }
    try {
        foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            foreach ($uni in $nic.GetIPProperties().UnicastAddresses) {
                if ($null -ne $uni.Address) {
                    $addr = $uni.Address
                    if ($addr.Equals([System.Net.IPAddress]::Any) -or $addr.Equals([System.Net.IPAddress]::IPv6Any)) { continue }
                    [void]$set.Add($addr.ToString())
                }
            }
        }
    } catch {}
    return $set
}

function Initialize-InventoryConnection {
    $dbPath = $SyncState.DatabasePath
    $databaseFolder = Split-Path -Parent $dbPath
    if (-not (Test-Path -LiteralPath $databaseFolder -PathType Container)) {
        [void](New-Item -ItemType Directory -Path $databaseFolder -Force)
    }
    if (-not (Test-Path -LiteralPath $dbPath -PathType Leaf)) {
        Write-DatabaseRecords -Records @()
    } else {
        try {
            $firstNonEmpty = ""
            $fsInit = New-Object System.IO.FileStream($dbPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
            $srInit = New-Object System.IO.StreamReader($fsInit, [System.Text.Encoding]::UTF8, $true)
            try {
                while (-not $srInit.EndOfStream) {
                    $line = $srInit.ReadLine()
                    if (-not [string]::IsNullOrWhiteSpace($line)) {
                        $firstNonEmpty = $line.TrimStart([char]0xFEFF).Trim()
                        break
                    }
                }
            } finally {
                $srInit.Dispose()
            }

            if ([string]::IsNullOrWhiteSpace($firstNonEmpty)) {
                Write-DatabaseRecords -Records @()
            } else {
                $delim = if ($firstNonEmpty.Contains(";") -and -not $firstNonEmpty.Contains(",")) { ";" } else { "," }
                $rawRows = @(Import-Csv -LiteralPath $dbPath -Encoding UTF8 -Delimiter $delim)
                $needsNormalize = $false
                foreach ($r in $rawRows) {
                    $bProp = $r.PSObject.Properties["Lokasi Gedung"]
                    $rmProp = $r.PSObject.Properties["Ruangan"]
                    $b = if ($bProp -and $bProp.Value) { ([string]$bProp.Value).Trim() } else { "" }
                    $rm = if ($rmProp -and $rmProp.Value) { ([string]$rmProp.Value).Trim() } else { "" }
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

    $SyncState.ServerIp = Get-ServerIPv4Address
    $SyncState.LocalIpSet = Initialize-LocalIpSet -ServerIp $SyncState.ServerIp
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
    $room = ([string](Get-ObjProp $Payload "room")).Trim()
    $building = Resolve-CanonicalBuildingName -Building ([string](Get-ObjProp $Payload "building")) -Room $room
    $deviceCondition = ([string](Get-ObjProp $Payload "condition")).Trim()
    if ([string]::IsNullOrWhiteSpace($building) -or $building.Length -gt 100) { throw "Lokasi gedung wajib diisi (maksimal 100 karakter)." }
    if ([string]::IsNullOrWhiteSpace($room) -or $room.Length -gt 100) { throw "Ruangan wajib diisi (maksimal 100 karakter)." }
    if ($deviceCondition -notin @("Baik", "Perlu Perbaikan", "Rusak")) { throw "Kondisi perangkat tidak valid." }

    $printers = New-Object System.Collections.Generic.List[object]
    $rawPrinters = Get-ObjProp $Payload "printers"
    if ($null -ne $rawPrinters) {
        foreach ($printer in @($rawPrinters)) {
            if ($null -eq $printer) { continue }
            if ($printers.Count -ge 5) { throw "Jumlah printer maksimal 5." }
            $model = ([string](Get-ObjProp $printer "model")).Trim()
            if ($model.Length -gt 120) { throw "Model printer maksimal 120 karakter." }
            $year = ConvertTo-OptionalYear -Value (Get-ObjProp $printer "year") -Label ("Tahun inventaris printer " + ($printers.Count + 1)) -RejectZero
            $peripheralCondition = ConvertTo-PeripheralCondition -Value (Get-ObjProp $printer "condition") -Label ("Kondisi printer " + ($printers.Count + 1))
            [void]$printers.Add(@{ model = $model; year = $year; condition = $peripheralCondition })
        }
    }

    $scanners = New-Object System.Collections.Generic.List[object]
    if (Test-ObjHasProp $Payload "scanners") {
        $rawScanners = Get-ObjProp $Payload "scanners"
        foreach ($scanner in @($rawScanners)) {
            if ($null -eq $scanner) { continue }
            if ($scanners.Count -ge 5) { throw "Jumlah scanner maksimal 5." }
            $model = ([string](Get-ObjProp $scanner "model")).Trim()
            if ($model.Length -gt 120) { throw "Model scanner maksimal 120 karakter." }
            $year = ConvertTo-OptionalYear -Value (Get-ObjProp $scanner "year") -Label ("Tahun inventaris scanner " + ($scanners.Count + 1)) -RejectZero
            $peripheralCondition = ConvertTo-PeripheralCondition -Value (Get-ObjProp $scanner "condition") -Label ("Kondisi scanner " + ($scanners.Count + 1))
            [void]$scanners.Add(@{ model = $model; year = $year; condition = $peripheralCondition })
        }
    } elseif (-not [string]::IsNullOrWhiteSpace([string](Get-ObjProp $Payload "scannerModel"))) {
        $model = ([string](Get-ObjProp $Payload "scannerModel")).Trim()
        if ($model.Length -gt 120) { throw "Model scanner maksimal 120 karakter." }
        $year = ConvertTo-OptionalYear -Value (Get-ObjProp $Payload "scannerYear") -Label "Tahun inventaris scanner" -RejectZero
        $peripheralCondition = ConvertTo-PeripheralCondition -Value (Get-ObjProp $Payload "scannerCondition") -Label "Kondisi scanner"
        [void]$scanners.Add(@{ model = $model; year = $year; condition = $peripheralCondition })
    }

    $scannersArr = $scanners.ToArray()
    $recId = [string](Get-ObjProp $Payload "id")
    if ([string]::IsNullOrWhiteSpace($recId)) { $recId = [guid]::NewGuid().ToString() }

    $record = @{
        id = $recId
        no = 0
        building = $building
        room = $room
        pcModel = ([string](Get-ObjProp $Payload "pcModel")).Trim()
        pcYear = ConvertTo-OptionalYear -Value (Get-ObjProp $Payload "pcYear") -Label "Tahun inventaris PC" -RejectZero
        pcSpecification = ([string](Get-ObjProp $Payload "pcSpecification")).Trim()
        monitorModel = ([string](Get-ObjProp $Payload "monitorModel")).Trim()
        monitorYear = ConvertTo-OptionalYear -Value (Get-ObjProp $Payload "monitorYear") -Label "Tahun inventaris monitor" -RejectZero
        printers = $printers.ToArray()
        scanners = $scannersArr
        scannerModel = if ($scannersArr.Length -gt 0) { $scannersArr[0]["model"] } else { "" }
        scannerYear = if ($scannersArr.Length -gt 0) { $scannersArr[0]["year"] } else { 0 }
        condition = $deviceCondition
        notes = ([string](Get-ObjProp $Payload "notes")).Trim()
    }

    foreach ($field in @(
        @{ name = "pcModel"; limit = 120 }, @{ name = "pcSpecification"; limit = 1000 },
        @{ name = "monitorModel"; limit = 120 }, @{ name = "notes"; limit = 500 }
    )) {
        $value = [string]$record[$field.name]
        if ($value.Length -gt $field.limit) { throw "$($field.name) melebihi batas $($field.limit) karakter." }
    }
    return $record
}

function Test-TcpPortsOpenParallel {
    param([string]$HostName, [int[]]$Ports, [int]$TimeoutMs = 180)
    $openPorts = New-Object System.Collections.Generic.List[int]
    $probes = New-Object System.Collections.Generic.List[object]
    try {
        foreach ($p in $Ports) {
            $tcp = $null
            try {
                $tcp = New-Object System.Net.Sockets.TcpClient
                $async = $tcp.BeginConnect($HostName, $p, $null, $null)
                [void]$probes.Add(@{ Port = $p; Tcp = $tcp; Async = $async })
            } catch {
                if ($null -ne $tcp) { $tcp.Close() }
            }
        }
        if ($probes.Count -gt 0) {
            $handles = @($probes | ForEach-Object { $_["Async"].AsyncWaitHandle })
            [void][System.Threading.WaitHandle]::WaitAll($handles, $TimeoutMs)
            foreach ($pr in $probes) {
                if ($pr["Async"].IsCompleted) {
                    try {
                        $pr["Tcp"].EndConnect($pr["Async"])
                        [void]$openPorts.Add([int]$pr["Port"])
                    } catch {}
                }
            }
        }
    } finally {
        foreach ($pr in $probes) {
            try { $pr["Tcp"].Close() } catch {}
        }
    }
    return $openPorts.ToArray()
}

# --- Client scan functions (must stay PowerShell 2.0 / .NET 2.0 compatible for Windows 7-11) ---
function ConvertFrom-MonitorEdidBytes {
    param([byte[]]$Edid)
    if ($null -eq $Edid -or $Edid.Length -lt 128) { return $null }
    $c1 = [char](([int]([math]::Floor($Edid[8] / 4)) -band 0x1F) + 64)
    $c2 = [char](((($Edid[8] -band 0x03) * 8) -bor ([int]([math]::Floor($Edid[9] / 32)) -band 0x07)) + 64)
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
            $h = [int]$Edid[$offset + 12] + (([int]$Edid[$offset + 14] -band 0xF0) * 16)
            $v = [int]$Edid[$offset + 13] + (([int]$Edid[$offset + 14] -band 0x0F) * 256)
            if ($h -gt 0 -and $v -gt 0 -and $h -lt 3000 -and $v -lt 3000) { $hMm = $h; $vMm = $v }
        }
    }
    $inches = 0
    if ($hMm -gt 0 -and $vMm -gt 0) {
        $inches = [math]::Round(([math]::Sqrt(($hMm * $hMm) + ($vMm * $vMm)) / 25.4), 0)
    } elseif ($Edid[21] -gt 0 -and $Edid[22] -gt 0) {
        $inches = [math]::Round(([math]::Sqrt(([double]$Edid[21] * $Edid[21]) + ([double]$Edid[22] * $Edid[22])) / 2.54), 0)
    }
    New-Object PSObject -Property @{ Manufacturer = $mfg; Name = $name; Inches = $inches }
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
        [string[]]$Property = @(),
        $CimSession = $null,
        [string]$ComputerName = ""
    )

    if ($null -eq $CimSession) {
        $targetHost = if (([string]$ComputerName).Trim().Length -eq 0) { "." } else { ([string]$ComputerName).Trim() }
        if (-not ("System.Management.ManagementObjectSearcher" -as [type])) {
            try { Add-Type -AssemblyName System.Management -ErrorAction SilentlyContinue } catch {}
        }
        if ("System.Management.ManagementObjectSearcher" -as [type]) {
            $scope = $null
            if ($targetHost -eq ".") {
                if (-not $script:__WmiScopes) { $script:__WmiScopes = @{} }
                $scope = $script:__WmiScopes[$Namespace]
                if ($null -eq $scope -or -not $scope.IsConnected) {
                    try {
                        $scope = New-Object System.Management.ManagementScope("\\.\$Namespace")
                        $scope.Connect()
                        $script:__WmiScopes[$Namespace] = $scope
                    } catch {
                        $scope = $null
                    }
                }
            } else {
                try {
                    $scope = New-Object System.Management.ManagementScope("\\$targetHost\$Namespace")
                    $scope.Options.Timeout = [TimeSpan]::FromSeconds(2)
                    $scope.Connect()
                } catch {
                    $scope = $null
                }
            }
            if ($null -ne $scope) {
                $cols = if ($null -ne $Property -and $Property.Length -gt 0) { $Property -join ", " } else { "*" }
                $where = if (([string]$Filter).Trim().Length -gt 0) { " WHERE $Filter" } else { "" }
                $queries = if ($cols -eq "*") { @("SELECT * FROM $ClassName$where") } else { @("SELECT $cols FROM $ClassName$where", "SELECT * FROM $ClassName$where") }
                $enumTimeout = if ($targetHost -eq ".") { [TimeSpan]::FromSeconds(4) } else { [TimeSpan]::FromMilliseconds(2500) }
                foreach ($queryText in $queries) {
                    $searcher = $null
                    $collection = $null
                    try {
                        $opts = New-Object System.Management.EnumerationOptions
                        $opts.ReturnImmediately = $true
                        $opts.Rewindable = $false
                        $opts.Timeout = $enumTimeout
                        $searcher = New-Object System.Management.ManagementObjectSearcher($scope, (New-Object System.Management.ObjectQuery($queryText)), $opts)
                        $list = New-Object "System.Collections.Generic.List[object]"
                        $collection = $searcher.Get()
                        foreach ($obj in $collection) { [void]$list.Add($obj) }
                        return $list.ToArray()
                    } catch {
                        if ($cols -eq "*") {
                            if ($targetHost -eq "." -and $script:__WmiScopes) { $script:__WmiScopes.Remove($Namespace) }
                            break
                        }
                    } finally {
                        if ($null -ne $collection) { try { $collection.Dispose() } catch {} }
                        if ($null -ne $searcher) { try { $searcher.Dispose() } catch {} }
                    }
                }
            }
        }
        if ($targetHost -eq "." -and (Get-Command Get-WmiObject -ErrorAction SilentlyContinue)) {
            try {
                $wmiParams = @{ Class = $ClassName; Namespace = $Namespace; ErrorAction = "Stop" }
                if ($Filter) { $wmiParams["Filter"] = $Filter }
                return @(Get-WmiObject @wmiParams)
            } catch {}
        }
        return @()
    }

    try {
        $params = @{ ClassName = $ClassName; Namespace = $Namespace; ErrorAction = "Stop"; CimSession = $CimSession }
        if ($Filter) { $params["Filter"] = $Filter }
        if ($null -ne $Property -and $Property.Length -gt 0) { $params["Property"] = $Property }
        return @(Get-CimInstance @params)
    } catch {
        if ($null -ne $Property -and $Property.Length -gt 0) {
            try {
                $params.Remove("Property")
                return @(Get-CimInstance @params)
            } catch {}
        }
        return @()
    }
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
        if ($null -eq $mod) { continue }
        $smbiosProp = $mod.PSObject.Properties["SMBIOSMemoryType"]
        $memTypeProp = $mod.PSObject.Properties["MemoryType"]
        $smbiosVal = if ($null -ne $smbiosProp -and $null -ne $smbiosProp.Value) { [int]$smbiosProp.Value } else { 0 }
        $memTypeVal = if ($null -ne $memTypeProp -and $null -ne $memTypeProp.Value) { [int]$memTypeProp.Value } else { 0 }
        if ($smbiosVal -gt 0 -and $typeMap.ContainsKey($smbiosVal)) { $ddr = $typeMap[$smbiosVal]; break }
        if ($memTypeVal -ge 20 -and $typeMap.ContainsKey($memTypeVal)) { $ddr = $typeMap[$memTypeVal]; break }
    }
    if (-not $ddr) {
        foreach ($mod in @($Modules)) {
            if ($null -eq $mod) { continue }
            $clkProp = $mod.PSObject.Properties["ConfiguredClockSpeed"]
            $spdProp = $mod.PSObject.Properties["Speed"]
            $spd = if ($null -ne $clkProp -and $null -ne $clkProp.Value -and [int]$clkProp.Value -gt 0) { [int]$clkProp.Value } elseif ($null -ne $spdProp -and $null -ne $spdProp.Value -and [int]$spdProp.Value -gt 0) { [int]$spdProp.Value } else { 0 }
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

    $isLocalQuery = ($null -eq $CimSession -and (([string]$RemoteComputerName).Trim().Length -eq 0))
    $wmiComputer = if ($null -eq $CimSession -and (([string]$RemoteComputerName).Trim().Length -gt 0)) { ([string]$RemoteComputerName).Trim() } else { "" }

    $memProps = @("Capacity", "SMBIOSMemoryType", "MemoryType", "ConfiguredClockSpeed", "Speed")
    $memModules = @(Get-WmiOrCimInstances -ClassName "Win32_PhysicalMemory" -Property $memProps -CimSession $CimSession -ComputerName $wmiComputer)
    $memoryBytes = 0.0
    foreach ($mod in $memModules) {
        if ($mod -and $mod.Capacity) {
            try { $memoryBytes += [double]$mod.Capacity } catch {}
        }
    }

    $machineName = ""
    $model = ""
    $processor = ""
    $computer = $null
    if ($isLocalQuery) {
        $machineName = ([string]$env:COMPUTERNAME).Trim()
        try {
            $cpuReg = ([string][Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\CentralProcessor\0", "ProcessorNameString", "")).Trim()
            if ($cpuReg) { $processor = [regex]::Replace($cpuReg, '\s+', ' ') }
        } catch {}
        try {
            $mfg = ([string][Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS", "SystemManufacturer", "")).Trim()
            $prd = ([string][Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS", "SystemProductName", "")).Trim()
            $placeholder = '^(?:to be filled by o\.?e\.?m\.?|system product name|system manufacturer|default string|none|not applicable|invalid|sku|oem)$'
            if ($mfg -match $placeholder) { $mfg = "" }
            if ($prd -match $placeholder) { $prd = "" }
            if (-not $prd) {
                $bbPrd = ([string][Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS", "BaseBoardProduct", "")).Trim()
                if ($bbPrd -and $bbPrd -notmatch $placeholder) { $prd = $bbPrd }
            }
            if (-not $mfg) {
                $bbMfg = ([string][Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS", "BaseBoardManufacturer", "")).Trim()
                if ($bbMfg -and $bbMfg -notmatch $placeholder) { $mfg = $bbMfg }
            }
            $model = (@($mfg, $prd) | Where-Object { $_.Length -gt 0 }) -join " "
        } catch {}
        if (-not $machineName -or -not $model -or $memoryBytes -le 0) {
            $computer = Get-WmiOrCimInstances -ClassName "Win32_ComputerSystem" -Property @("Name", "Manufacturer", "Model", "TotalPhysicalMemory") | Select-Object -First 1
        }
    } else {
        $computer = Get-WmiOrCimInstances -ClassName "Win32_ComputerSystem" -Property @("Name", "Manufacturer", "Model", "TotalPhysicalMemory") -CimSession $CimSession -ComputerName $wmiComputer | Select-Object -First 1
        if ($null -eq $computer) { throw "Informasi sistem komputer tidak terbaca." }
    }

    if ($null -ne $computer) {
        if (-not $machineName) { $machineName = ([string]$computer.Name).Trim() }
        if ($memoryBytes -le 0 -and $computer.TotalPhysicalMemory) {
            try { $memoryBytes = [double]$computer.TotalPhysicalMemory } catch {}
        }
        if (-not $model) {
            $model = (@([string]$computer.Manufacturer, [string]$computer.Model) | Where-Object { ([string]$_).Trim().Length -gt 0 }) -join " "
        }
    }
    if (-not $machineName) { throw "Informasi sistem komputer tidak terbaca." }

    $ramGbText = if ($memoryBytes -gt 0) { "{0:N0} GB" -f [math]::Round($memoryBytes / 1GB) } else { "" }
    $ramDdr = if ($ramGbText) { Get-MemoryDdrLabel -Modules $memModules } else { "" }
    $ram = if ($ramGbText -and $ramDdr) { "$ramGbText $ramDdr" } else { $ramGbText }

    if (-not $processor) {
        $processor = @(
            Get-WmiOrCimInstances -ClassName "Win32_Processor" -Property @("Name") -CimSession $CimSession -ComputerName $wmiComputer |
                ForEach-Object { ([string]$_.Name).Trim() } |
                Where-Object { $_ } |
                Select-Object -Unique
        ) -join "; "
    }
    $disk = @(
        Get-WmiOrCimInstances -ClassName "Win32_DiskDrive" -Property @("Model", "Manufacturer", "Size") -CimSession $CimSession -ComputerName $wmiComputer |
            ForEach-Object {
                $sz = 0.0
                try { $sz = [double]$_.Size } catch {}
                if ($sz -gt 0) {
                    Format-StorageDriveSpec -Model ([string]$_.Model) -Manufacturer ([string]$_.Manufacturer) -SizeBytes $sz
                }
            } |
            Where-Object { $_ }
    ) -join "; "

    $monitorLabelList = New-Object "System.Collections.Generic.List[string]"
    try {
        $basicParamsByInstance = @{}
        foreach ($param in @(Get-WmiOrCimInstances -Namespace "root\wmi" -ClassName "WmiMonitorBasicDisplayParams" -Property @("InstanceName", "MaxHorizontalImageSize", "MaxVerticalImageSize") -CimSession $CimSession -ComputerName $wmiComputer)) {
            if ($param -and $param.InstanceName) { $basicParamsByInstance[$param.InstanceName] = $param }
        }
        foreach ($monitor in @(Get-WmiOrCimInstances -Namespace "root\wmi" -ClassName "WmiMonitorID" -Property @("InstanceName", "ManufacturerName", "UserFriendlyName") -CimSession $CimSession -ComputerName $wmiComputer)) {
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
            $hklmRemote = if (([string]$RemoteComputerName).Trim().Length -gt 0) {
                [Microsoft.Win32.RegistryKey]::OpenRemoteBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $RemoteComputerName)
            } else { $null }
            try {
                foreach ($pnp in @(Get-WmiOrCimInstances -ClassName "Win32_PnPEntity" -Filter "PNPClass='Monitor' AND Status='OK'" -CimSession $CimSession -ComputerName $wmiComputer)) {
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
    if (([string]$monitorModel).Trim().Length -eq 0) {
        try {
            $monitorModel = @(
                Get-WmiOrCimInstances -ClassName "Win32_DesktopMonitor" -CimSession $CimSession -ComputerName $wmiComputer |
                    Where-Object { ([string]$_.Name).Trim().Length -gt 0 -and $_.Name -notmatch "Generic" } |
                    ForEach-Object { $_.Name.Trim() } |
                    Select-Object -Unique
            ) -join "; "
        } catch {}
    }
    if ($monitorModel.Length -gt 120) {
        $monitorModel = $monitorModel.Substring(0, 120).Trim()
    }
    $result = @{
        machineName = $machineName
        model = $model.Trim()
        ram = $ram
        hardDisk = $disk
        processor = $processor
        monitorModel = $monitorModel
    }
    # Printer & scanner hanya disertakan jika WMI berhasil dibaca (null = tidak diketahui, form tetap manual).
    try {
        $printerProps = @("Name", "PortName", "Local", "Network", "ServerName", "WorkOffline", "PrinterStatus", "ExtendedPrinterStatus", "DetectedErrorState", "ExtendedDetectedErrorState", "PrinterState")
        $allPrinters = @(Get-WmiOrCimInstances -ClassName "Win32_Printer" -Filter "Local = TRUE" -Property $printerProps -CimSession $CimSession -ComputerName $wmiComputer)
        $printerNames = Get-InstalledPrinterNames -CimSession $CimSession -AllPrinters $allPrinters -ComputerName $wmiComputer
        if ($null -ne $printerNames) {
            $result["printers"] = $printerNames
            $result["scanners"] = Get-InstalledScannerNames -CimSession $CimSession -AllPrinters $allPrinters -ComputerName $wmiComputer
        }
    } catch {}
    return $result
}

function Get-CachedLocalHardwareSpecs {
    param([int]$MaxAgeSeconds = 600)

    $cached = $SyncState.SpecsCache
    if ($null -ne $cached) {
        $effectiveMaxAge = if ($cached.Incomplete) { [Math]::Min($MaxAgeSeconds, 15) } else { $MaxAgeSeconds }
        if (([DateTime]::UtcNow.Ticks - $cached.Ticks) -lt ([TimeSpan]::FromSeconds($effectiveMaxAge).Ticks)) {
            return $cached.Value
        }
    }
    [System.Threading.Monitor]::Enter($SyncState.SpecsLock)
    try {
        $cached = $SyncState.SpecsCache
        if ($null -ne $cached) {
            $effectiveMaxAge = if ($cached.Incomplete) { [Math]::Min($MaxAgeSeconds, 15) } else { $MaxAgeSeconds }
            if (([DateTime]::UtcNow.Ticks - $cached.Ticks) -lt ([TimeSpan]::FromSeconds($effectiveMaxAge).Ticks)) {
                return $cached.Value
            }
        }
        $specsValue = Get-HardwareSpecsValue
        $isIncomplete = [string]::IsNullOrWhiteSpace([string]$specsValue["ram"]) -or [string]::IsNullOrWhiteSpace([string]$specsValue["hardDisk"])
        $SyncState.SpecsCache = [pscustomobject]@{ Ticks = [DateTime]::UtcNow.Ticks; Value = $specsValue; Incomplete = $isIncomplete }
        return $specsValue
    } finally {
        [System.Threading.Monitor]::Exit($SyncState.SpecsLock)
    }
}

function Get-SanitizedClientScanToken {
    param([string]$RawToken)

    $tok = ([string]$RawToken).Trim()
    if ($tok -match '^[A-Za-z0-9_-]{4,64}$') { return $tok }
    return ""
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
    $fnPrn = ${function:Get-InstalledPrinterNames}.ToString()
    $fnWired = ${function:Test-WiredPrinter}.ToString()
    $fnOff = ${function:Test-PrinterOffline}.ToString()
    $fnKey = ${function:Get-PeripheralNameKey}.ToString()
    $fnSame = ${function:Test-SamePeripheralModel}.ToString()
    $fnScn = ${function:Get-InstalledScannerNames}.ToString()
    return @"
`$ErrorActionPreference = 'Continue'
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
function Get-InstalledPrinterNames {
$fnPrn
}
function Test-WiredPrinter {
$fnWired
}
function Test-PrinterOffline {
$fnOff
}
function Get-PeripheralNameKey {
$fnKey
}
function Test-SamePeripheralModel {
$fnSame
}
function Get-InstalledScannerNames {
$fnScn
}
function Format-JsonString([string]`$Val) {
    if (`$null -eq `$Val) { return '""' }
    `$s = `$Val.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
    return '"' + `$s + '"'
}
`$specs = `$null
try {
    `$specs = Get-HardwareSpecsValue
} catch {
    `$fallbackMachine = ([string]`$env:COMPUTERNAME).Trim()
    `$fallbackCpu = ''
    try {
        `$fallbackCpu = ([string][Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\CentralProcessor\0', 'ProcessorNameString', '')).Trim()
        if (`$fallbackCpu) { `$fallbackCpu = [regex]::Replace(`$fallbackCpu, '\s+', ' ') }
    } catch {}
    `$fallbackModel = ''
    try {
        `$mfg = ([string][Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS', 'SystemManufacturer', '')).Trim()
        `$prd = ([string][Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS', 'SystemProductName', '')).Trim()
        `$ph = '^(?:to be filled by o\.?e\.?m\.?|system product name|system manufacturer|default string|none|not applicable|invalid|sku|oem)$'
        if (`$mfg -match `$ph) { `$mfg = '' }
        if (`$prd -match `$ph) { `$prd = '' }
        if (-not `$prd) {
            `$bbPrd = ([string][Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS', 'BaseBoardProduct', '')).Trim()
            if (`$bbPrd -and `$bbPrd -notmatch `$ph) { `$prd = `$bbPrd }
        }
        if (-not `$mfg) {
            `$bbMfg = ([string][Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS', 'BaseBoardManufacturer', '')).Trim()
            if (`$bbMfg -and `$bbMfg -notmatch `$ph) { `$mfg = `$bbMfg }
        }
        `$fallbackModel = (@(`$mfg, `$prd) | Where-Object { `$_.Length -gt 0 }) -join ' '
    } catch {}
    `$specs = @{
        machineName = `$fallbackMachine
        model = `$fallbackModel
        ram = ''
        hardDisk = ''
        processor = `$fallbackCpu
        monitorModel = ''
    }
}
`$pairs = @()
foreach (`$k in @('machineName','model','ram','hardDisk','processor','monitorModel')) {
    `$pairs += (Format-JsonString `$k) + ':' + (Format-JsonString ([string]`$specs[`$k]))
}
foreach (`$k in @('printers','scanners')) {
    if (`$specs.ContainsKey(`$k)) {
        `$arr = @()
        foreach (`$n in @(`$specs[`$k])) { `$arr += (Format-JsonString ([string]`$n)) }
        `$pairs += (Format-JsonString `$k) + ':[' + (`$arr -join ',') + ']'
    }
}
`$json = '{' + (`$pairs -join ',') + '}'
`$postUrl = '$ServerBaseUrl/api/client-specs__INVENTARIS_TOKEN_QS__'
[System.Net.ServicePointManager]::Expect100Continue = `$false
`$uploaded = `$false
for (`$attempt = 1; `$attempt -le 2; `$attempt++) {
    `$wc = `$null
    try {
        `$wc = New-Object System.Net.WebClient
        `$wc.Proxy = `$null
        `$wc.Encoding = [System.Text.Encoding]::UTF8
        `$wc.Headers.Add('Content-Type', 'application/json; charset=utf-8')
        `$null = `$wc.UploadString(`$postUrl, 'POST', `$json)
        `$uploaded = `$true
        break
    } catch {
        if (`$attempt -lt 2) { Start-Sleep -Milliseconds 250 }
    } finally {
        if (`$null -ne `$wc) { try { `$wc.Dispose() } catch {} }
    }
}
if (`$uploaded) {
    Write-Host 'Spesifikasi PC berhasil dikirim ke server inventaris. Silakan kembali ke browser.'
}
"@
}

function Test-WiredPrinter {
    param($Printer)

    if ($null -eq $Printer) { return $false }
    if ($Printer.Network -eq $true) { return $false }
    if ($Printer.Local -eq $false) { return $false }
    if (([string]$Printer.ServerName).Trim().Length -gt 0) { return $false }
    $rawName = ([string]$Printer.Name).Trim()
    if (-not $rawName -or $rawName.StartsWith('\')) { return $false }
    $port = ([string]$Printer.PortName).Trim()
    if (-not $port -or $port.StartsWith('\')) { return $false }
    if ($port -match '(?i)^(FILE|PORTPROMPT|nul|XPSPort|SHRFAX|TS\d+|PDF|WSD|IP_|HTTP|IPP|LPR|BTH|CNBJNP|BRN|BRW|NPI|EPSONNET)' -or
        $port -match '^\d{1,3}(?:\.\d{1,3}){3}(?:[_:]\d+)?$') {
        return $false
    }
    return ($port -match '(?i)(?:USB\d*|DOT4[_-]?\d*|^(?:LPT|COM)\d+:?$|^(?:ESDPRT|TMUSB|EPUSB|USBPRINT)\d*)')
}

function Get-InstalledPrinterNames {
    param($CimSession = $null, $AllPrinters = $null, [string]$ComputerName = "")

    $printerProps = @("Name", "PortName", "Local", "Network", "ServerName", "WorkOffline", "PrinterStatus", "ExtendedPrinterStatus", "DetectedErrorState", "ExtendedDetectedErrorState", "PrinterState")
    $all = if ($null -ne $AllPrinters) { @($AllPrinters) } else { @(Get-WmiOrCimInstances -ClassName "Win32_Printer" -Filter "Local = TRUE" -Property $printerProps -CimSession $CimSession -ComputerName $ComputerName) }
    $virtualName = 'PDF|XPS|OneNote|Fax|Snagit|AnyDesk|Document Writer|Print to|Send to|Remote Desktop|Easy Print|WebEx|TeamViewer|Foxit|Nitro|Bullzip|PrimoPDF|FinePrint|Microsoft Shared|Root Print Queue|Software Printer|Virtual|Journal|Save as'
    $virtualPort = '^(FILE|PORTPROMPT|nul|XPSPort|SHRFAX|TS\d+|PDF)'
    $names = New-Object "System.Collections.Generic.List[string]"
    $seen = @{}
    foreach ($p in $all) {
        if ($null -eq $p) { continue }
        # Hanya deteksi printer lokal yang tersambung langsung lewat kabel (bukan printer sharing/jaringan).
        if (-not (Test-WiredPrinter -Printer $p)) { continue }
        $name = ([string]$p.Name).Trim()
        if (-not $name -or $name -match $virtualName) { continue }
        if (([string]$p.PortName).Trim() -match $virtualPort) { continue }
        # Hanya printer aktif: lewati yang berstatus Offline di Windows.
        if (Test-PrinterOffline -Printer $p) { continue }
        $name = [regex]::Replace($name, '\s*\((?:copy|salinan|redirected)\s*\d*\)|\s*\(from [^)]*\)|\s+in session \d+', '', 'IgnoreCase').Trim()
        if ($name.Contains('\')) { $name = $name.Substring($name.LastIndexOf('\') + 1).Trim() }
        if (-not $name) { continue }
        $key = $name.ToUpperInvariant()
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        [void]$names.Add($name.Substring(0, [Math]::Min($name.Length, 120)))
    }
    return ,$names.ToArray()
}

function Get-InstalledScannerNames {
    param($CimSession = $null, $AllPrinters = $null, [string]$ComputerName = "")

    $names = New-Object "System.Collections.Generic.List[string]"
    $seen = @{}
    $imageClassGuid = "{6bdd1fc6-810f-11d0-bec7-08002be2092f}"
    $virtualName = 'PDF|XPS|OneNote|Fax|Snagit|AnyDesk|Document Writer|Print to|Send to|Remote Desktop|Easy Print|WebEx|TeamViewer|Foxit|Nitro|Bullzip|PrimoPDF|FinePrint|Microsoft Shared|Root Print Queue|Software Printer|Virtual|Journal|Save as'
    $virtualPort = '^(FILE|PORTPROMPT|nul|XPSPort|SHRFAX|TS\d+|PDF)'
    $printerProps = @("Name", "PortName", "Local", "Network", "ServerName", "WorkOffline", "PrinterStatus", "ExtendedPrinterStatus", "DetectedErrorState", "ExtendedDetectedErrorState", "PrinterState")
    $allPrintersList = if ($null -ne $AllPrinters) { @($AllPrinters) } else { @(Get-WmiOrCimInstances -ClassName "Win32_Printer" -Filter "Local = TRUE" -Property $printerProps -CimSession $CimSession -ComputerName $ComputerName) }
    # Kumpulkan semua printer fisik (online maupun offline):
    # - Jika printernya online dan merk/model sama dengan scanner, cukup tampilkan printer saja.
    # - Jika printernya offline, scanner multifungsinya juga ikut dilewati.
    $printerNames = New-Object "System.Collections.Generic.List[string]"
    foreach ($pr in $allPrintersList) {
        if ($null -eq $pr) { continue }
        if (-not (Test-WiredPrinter -Printer $pr)) { continue }
        $prName = ([string]$pr.Name).Trim()
        if (-not $prName -or $prName -match $virtualName) { continue }
        if (([string]$pr.PortName).Trim() -match $virtualPort) { continue }
        [void]$printerNames.Add($prName)
    }
    $pnpProps = @("Name", "Status", "ConfigManagerErrorCode", "Present")
    foreach ($pnp in @(Get-WmiOrCimInstances -ClassName "Win32_PnPEntity" -Filter "ClassGuid='$imageClassGuid' AND Status='OK'" -Property $pnpProps -CimSession $CimSession -ComputerName $ComputerName)) {
        if ($null -eq $pnp) { continue }
        $name = ([string]$pnp.Name).Trim()
        if (-not $name -or $name -match '\bcam|camera|webcam|video|capture|kinect|infrared|\bIR\b|virtual') { continue }
        $status = ([string]$pnp.Status).Trim()
        if ($status -and $status -ne 'OK') { continue }
        $errCode = 0
        try { $errCode = [int]$pnp.ConfigManagerErrorCode } catch {}
        if ($errCode -ne 0) { continue }
        if ($pnp.Present -eq $false) { continue }
        $matchesPrinter = $false
        foreach ($prName in $printerNames) {
            if (Test-SamePeripheralModel -FirstName $name -SecondName $prName) {
                $matchesPrinter = $true
                break
            }
        }
        if ($matchesPrinter) { continue }
        $key = $name.ToUpperInvariant()
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        [void]$names.Add($name.Substring(0, [Math]::Min($name.Length, 120)))
    }
    return ,$names.ToArray()
}

function Test-PrinterOffline {
    param($Printer)

    if ($null -eq $Printer) { return $false }
    if ($Printer.WorkOffline -eq $true) { return $true }
    $status = 0; $ext = 0; $err = 0; $extErr = 0; $state = 0
    try { $status = [int]$Printer.PrinterStatus } catch {}
    try { $ext = [int]$Printer.ExtendedPrinterStatus } catch {}
    try { $err = [int]$Printer.DetectedErrorState } catch {}
    try { $extErr = [int]$Printer.ExtendedDetectedErrorState } catch {}
    try { $state = [int]$Printer.PrinterState } catch {}
    if ($status -eq 7 -or $ext -eq 7 -or $err -eq 9 -or $extErr -eq 9) { return $true }
    if ($state -eq 8 -or $state -eq 13) { return $true }
    return $false
}

function Get-PeripheralNameKey {
    param([string]$Name)

    $key = ([string]$Name).Trim()
    if (-not $key) { return "" }
    if ($key.Contains('\')) { $key = $key.Substring($key.LastIndexOf('\') + 1) }
    $key = [regex]::Replace($key, '^\s*WIA[-\s]+', '', 'IgnoreCase')
    $key = [regex]::Replace($key, '\s*\((?:copy|salinan|redirected|usb|lan|network|scanner|printer|wia|twain)[^)]*\)', '', 'IgnoreCase')
    $key = [regex]::Replace($key, '\s*\(from [^)]*\)|\s+in session \d+', '', 'IgnoreCase')
    $key = [regex]::Replace($key, '\b(?:series|printer|scanner|class driver|wia|twain|lan|usb|network)\b', '', 'IgnoreCase')
    $key = [regex]::Replace($key, '[^A-Za-z0-9]+', ' ')
    return $key.Trim().ToUpperInvariant()
}

function Test-SamePeripheralModel {
    param([string]$FirstName, [string]$SecondName)

    $a = Get-PeripheralNameKey -Name $FirstName
    $b = Get-PeripheralNameKey -Name $SecondName
    if (-not $a -or -not $b) { return $false }
    if ($a -eq $b) { return $true }
    $short = if ($a.Length -le $b.Length) { $a } else { $b }
    $long = if ($a.Length -le $b.Length) { $b } else { $a }
    if ($short.IndexOf(' ') -gt 0 -and $long.StartsWith($short + ' ')) { return $true }
    return $false
}

function ConvertFrom-PeripheralCsvText {
    param([string]$Text, [string]$Label)

    $list = New-Object System.Collections.Generic.List[object]
    if ([string]::IsNullOrWhiteSpace($Text)) { return ,$list.ToArray() }
    $ic = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
    $dot = [char]0x00B7
    foreach ($rawLine in ($Text -split "[\r\n]+")) {
        $line = $rawLine.Trim()
        if (-not $line) { continue }
        if ([regex]::IsMatch($line, '^(tidak(\s+ada)?|-|n/a)$', $ic)) { continue }
        if ($list.Count -ge 5) { throw "Jumlah $($Label.ToLower()) di CSV maksimal 5." }
        $line = [regex]::Replace($line, '^\s*' + [regex]::Escape($Label) + '\s*\d*\s*:\s*', '', $ic)
        $slot = $list.Count + 1
        $model = ""
        $year = 0
        $condition = "Belum diisi"
        foreach ($part in $line.Split($dot)) {
            $p = $part.Trim()
            if (-not $p) { continue }
            $m = [regex]::Match($p, '^(?:tahun|th\.?)\s*(\d{4})$', $ic)
            if ($m.Success) {
                $year = ConvertTo-OptionalYear -Value $m.Groups[1].Value -Label "Tahun inventaris $($Label.ToLower()) $slot"
                continue
            }
            $m = [regex]::Match($p, '^(?:kondisi\s+)?(baik|perlu perbaikan|rusak)$', $ic)
            if ($m.Success) {
                $condition = switch ($m.Groups[1].Value.ToLowerInvariant()) { "baik" { "Baik" } "rusak" { "Rusak" } default { "Perlu Perbaikan" } }
                continue
            }
            if (-not $model -and $p -ne "Belum diisi") { $model = $p }
        }
        [void]$list.Add(@{ model = $model; year = $year; condition = $condition })
    }
    return ,$list.ToArray()
}

function Get-NetBiosHostNameFromIp {
    param(
        [string]$ClientIp,
        [int]$TimeoutMs = 160
    )

    if ([string]::IsNullOrWhiteSpace($ClientIp)) { return "" }
    $udp = $null
    try {
        $ipObj = [System.Net.IPAddress]::Parse($ClientIp)
        if ($ipObj.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) { return "" }
        $udp = New-Object System.Net.Sockets.UdpClient
        $udp.Client.ReceiveTimeout = $TimeoutMs
        $udp.Client.SendTimeout = $TimeoutMs
        [byte[]]$req = @(
            0xAB,0xCD, 0x00,0x00, 0x00,0x01, 0x00,0x00, 0x00,0x00, 0x00,0x00,
            0x20,0x43,0x4B,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,
            0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x41,0x00,
            0x00,0x21, 0x00,0x01
        )
        $ep = New-Object System.Net.IPEndPoint($ipObj, 137)
        [void]$udp.Send($req, $req.Length, $ep)
        $remoteEp = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
        $resp = $udp.Receive([ref]$remoteEp)
        if ($null -ne $resp -and $resp.Length -gt 57) {
            $numNames = [int]$resp[56]
            for ($i = 0; $i -lt $numNames; $i++) {
                $off = 57 + ($i * 18)
                if ($off + 17 -ge $resp.Length) { break }
                $suffix = $resp[$off + 15]
                $flags = ([int]$resp[$off + 16] * 256) + [int]$resp[$off + 17]
                $isGroup = ($flags -band 0x8000) -ne 0
                if (-not $isGroup -and $suffix -eq 0x00) {
                    $rawName = [System.Text.Encoding]::ASCII.GetString($resp, $off, 15).Trim()
                    if ($rawName -and $rawName -notmatch '^\s*$') {
                        return $rawName.ToUpperInvariant()
                    }
                }
            }
        }
    } catch {} finally {
        if ($null -ne $udp) { try { $udp.Close() } catch {} }
    }
    return ""
}

function Get-ClientHostNameFromIp {
    param(
        [string]$ClientIp,
        [int]$TimeoutMs = 250
    )

    if ([string]::IsNullOrWhiteSpace($ClientIp)) { return "" }
    try {
        $async = [System.Net.Dns]::BeginGetHostEntry($ClientIp, $null, $null)
        if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            $entry = [System.Net.Dns]::EndGetHostEntry($async)
            if ($null -ne $entry -and -not [string]::IsNullOrWhiteSpace($entry.HostName)) {
                $hostOnly = ($entry.HostName.Split('.')[0]).Trim()
                if ($hostOnly -and $hostOnly -ne $ClientIp) {
                    return $hostOnly.ToUpperInvariant()
                }
            }
        }
    } catch {}
    return (Get-NetBiosHostNameFromIp -ClientIp $ClientIp -TimeoutMs ([Math]::Min($TimeoutMs, 160)))
}

function Get-RemoteClientHardwareSpecs {
    param(
        [string]$ClientIp,
        [string]$ClientToken = "",
        [switch]$FastOnly,
        [switch]$ForceRefresh,
        [switch]$PushedOnly
    )

    $nowTicks = [DateTime]::UtcNow.Ticks
    $pushedMaxAgeTicks = [TimeSpan]::FromHours(12).Ticks
    $sanitizedToken = Get-SanitizedClientScanToken -RawToken $ClientToken
    if ($sanitizedToken) {
        $tokKey = "tok:" + $sanitizedToken
        if ($SyncState.PushedClientSpecs.ContainsKey($tokKey)) {
            $pushed = $SyncState.PushedClientSpecs[$tokKey]
            if (($nowTicks - $pushed.Ticks) -lt $pushedMaxAgeTicks) {
                return $pushed.Value
            }
        }
    }
    if ($SyncState.PushedClientSpecs.ContainsKey($ClientIp)) {
        $pushed = $SyncState.PushedClientSpecs[$ClientIp]
        if (($nowTicks - $pushed.Ticks) -lt $pushedMaxAgeTicks) {
            return $pushed.Value
        }
    }
    if ($PushedOnly) { return $null }
    if (-not $ForceRefresh -and $SyncState.RemoteSpecsCache.ContainsKey($ClientIp)) {
        $cached = $SyncState.RemoteSpecsCache[$ClientIp]
        $isCompleteCached = ($null -ne $cached.Value -and -not $cached.Value["partial"])
        $maxAge = if ($isCompleteCached) { [TimeSpan]::FromMinutes(5).Ticks } else { [TimeSpan]::FromSeconds(45).Ticks }
        if (($nowTicks - $cached.Ticks) -lt $maxAge) {
            return $cached.Value
        }
    }

    $dnsAsync = $null
    try { $dnsAsync = [System.Net.Dns]::BeginGetHostEntry($ClientIp, $null, $null) } catch {}
    $probeTimeoutMs = if ($FastOnly) { 140 } else { 240 }
    $openPorts = Test-TcpPortsOpenParallel -HostName $ClientIp -Ports @(5985, 135) -TimeoutMs $probeTimeoutMs
    $protocols = New-Object System.Collections.Generic.List[string]
    if ($openPorts -contains 5985) { [void]$protocols.Add("Wsman") }
    if ($openPorts -contains 135) { [void]$protocols.Add("Dcom") }

    $hostName = ""
    if ($null -ne $dnsAsync) {
        try {
            if ($dnsAsync.AsyncWaitHandle.WaitOne(45, $false)) {
                $entry = [System.Net.Dns]::EndGetHostEntry($dnsAsync)
                if ($null -ne $entry -and -not [string]::IsNullOrWhiteSpace($entry.HostName)) {
                    $hostOnly = ($entry.HostName.Split('.')[0]).Trim()
                    if ($hostOnly -and $hostOnly -ne $ClientIp) { $hostName = $hostOnly.ToUpperInvariant() }
                }
            }
        } catch {}
    }
    if (-not $hostName) {
        $hostName = Get-NetBiosHostNameFromIp -ClientIp $ClientIp -TimeoutMs $(if ($FastOnly) { 90 } else { 130 })
    }

    $specsValue = $null
    if ($protocols.Count -gt 0) {
        $targets = New-Object System.Collections.Generic.List[string]
        if (-not [string]::IsNullOrWhiteSpace($hostName)) { [void]$targets.Add($hostName) }
        if ($targets -notcontains $ClientIp) { [void]$targets.Add($ClientIp) }
        $cimTargets = if ($FastOnly -and $targets.Count -gt 1) { @($targets[0]) } else { $targets.ToArray() }

        $cimTimeoutSec = if ($FastOnly) { 2 } else { 3 }
        $stopRemoteRetry = $false
        foreach ($proto in $protocols) {
            foreach ($target in $cimTargets) {
                $session = $null
                try {
                    $opt = New-CimSessionOption -Protocol $proto
                    $session = New-CimSession -ComputerName $target -OperationTimeoutSec $cimTimeoutSec -SkipTestConnection -SessionOption $opt -ErrorAction Stop
                    $specsValue = Get-HardwareSpecsValue -CimSession $session -RemoteComputerName $target
                    if ($null -ne $specsValue -and -not [string]::IsNullOrWhiteSpace([string]$specsValue["machineName"])) { break }
                } catch {
                    $specsValue = $null
                    $errText = [string]$_.Exception.Message
                    if ($errText -match 'Access is denied|akses ditolak|UnauthorizedAccess|0x80070005|0x800706BA') {
                        $stopRemoteRetry = $true
                        break
                    }
                } finally {
                    if ($null -ne $session) { Remove-CimSession -CimSession $session -ErrorAction SilentlyContinue }
                }
            }
            if ($null -ne $specsValue -or $stopRemoteRetry) { break }
        }

        # Fallback classic WMI (DCOM) untuk klien Windows 7 atau jika WinRM/CIM session gagal (bukan karena akses ditolak).
        if ($null -eq $specsValue -and -not $FastOnly -and -not $stopRemoteRetry -and ($openPorts -contains 135)) {
            try {
                $specsValue = Get-HardwareSpecsValue -RemoteComputerName $targets[0]
                if ($null -eq $specsValue -or [string]::IsNullOrWhiteSpace([string]$specsValue["machineName"])) {
                    $specsValue = $null
                }
            } catch {
                $specsValue = $null
            }
        }
    }

    if ($null -eq $specsValue -and -not [string]::IsNullOrWhiteSpace($hostName)) {
        $specsValue = @{
            partial = $true
            machineName = $hostName
        }
    }

    $SyncState.RemoteSpecsCache[$ClientIp] = [pscustomobject]@{ Ticks = [DateTime]::UtcNow.Ticks; Value = $specsValue }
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
        $trimmed = $candidate.Trim()
        if ($trimmed -eq $ETag -or $trimmed -eq "W/$ETag" -or $trimmed -eq "*") { return $true }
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
        [switch]$VaryAcceptEncoding,
        [switch]$HeadOnly,
        [string]$ExtraHeadersText = ""
    )

    $extraHeaders = $ExtraHeadersText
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
    $len = if ($null -eq $Body) { 0 } else { $Body.Length }
    $ctHeader = if ([string]::IsNullOrWhiteSpace($ContentType)) { "" } else { "Content-Type: $ContentType`r`n" }
    $header = "HTTP/1.1 $StatusCode $StatusText`r`n" +
        $ctHeader +
        "Content-Length: $len`r`n" +
        $extraHeaders +
        "Cache-Control: $CacheControl`r`n" +
        "X-Content-Type-Options: nosniff`r`n" +
        "Connection: close`r`n`r`n"
    $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
    if (-not $HeadOnly -and $len -gt 0 -and $len -le 65536) {
        $combined = New-Object byte[] ($headerBytes.Length + $len)
        [System.Buffer]::BlockCopy($headerBytes, 0, $combined, 0, $headerBytes.Length)
        [System.Buffer]::BlockCopy($Body, 0, $combined, $headerBytes.Length, $len)
        $Stream.Write($combined, 0, $combined.Length)
    } else {
        $Stream.Write($headerBytes, 0, $headerBytes.Length)
        if (-not $HeadOnly -and $len -gt 0) { $Stream.Write($Body, 0, $len) }
    }
}

function Send-CachedPayloadResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        $Request,
        [string]$ContentType,
        $CacheEntry,
        [switch]$HeadOnly
    )
    if (Test-IfNoneMatch -Request $Request -ETag $CacheEntry.ETag) {
        Send-NotModifiedResponse -Stream $Stream -ETag $CacheEntry.ETag
        return
    }
    $useGzip = (Test-AcceptsGzip -Request $Request) -and $null -ne $CacheEntry.GzipBytes -and ($CacheEntry.GzipBytes.Length -lt $CacheEntry.RawBytes.Length)
    if ($useGzip) {
        Send-HttpResponse -Stream $Stream -StatusCode 200 -StatusText "OK" -ContentType $ContentType `
            -Body $CacheEntry.GzipBytes -ContentEncoding "gzip" -ETag $CacheEntry.ETag -CacheControl "no-cache" -VaryAcceptEncoding -HeadOnly:$HeadOnly
    } else {
        Send-HttpResponse -Stream $Stream -StatusCode 200 -StatusText "OK" -ContentType $ContentType `
            -Body $CacheEntry.RawBytes -ETag $CacheEntry.ETag -CacheControl "no-cache" -VaryAcceptEncoding -HeadOnly:$HeadOnly
    }
}

function Get-IndexCacheEntry {
    $filePath = Join-Path $SyncState.Root "index.html"
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($filePath).Ticks
    $cached = $SyncState.IndexCache
    if ($null -ne $cached -and $cached.Stamp -eq $stamp) {
        return $cached
    }
    $raw = [System.IO.File]::ReadAllBytes($filePath)
    $gzip = Compress-GzipBytes -Data $raw
    $etag = '"' + "idx-$stamp-$($raw.Length)" + '"'
    $entry = [pscustomobject]@{
        Stamp = $stamp
        RawBytes = $raw
        GzipBytes = $gzip
        ETag = $etag
    }
    $SyncState.IndexCache = $entry
    return $entry
}

function Get-AssetCacheEntry {
    param([string]$FilePath)
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($FilePath).Ticks
    $cached = $SyncState.AssetCache[$FilePath]
    if ($null -ne $cached -and $cached.Stamp -eq $stamp) {
        return $cached
    }
    $raw = [System.IO.File]::ReadAllBytes($FilePath)
    $gzip = if ($raw.Length -ge 512) { Compress-GzipBytes -Data $raw } else { $null }
    $etag = '"' + "ast-$stamp-$($raw.Length)" + '"'
    $entry = [pscustomobject]@{
        Stamp = $stamp
        RawBytes = $raw
        GzipBytes = $gzip
        ETag = $etag
    }
    $SyncState.AssetCache[$FilePath] = $entry
    return $entry
}

function New-ItemsCacheEntry {
    param(
        [object[]]$Items,
        [int64]$Stamp
    )
    $normalized = @($Items)
    for ($idx = 0; $idx -lt $normalized.Count; $idx++) {
        $normalized[$idx]["no"] = $idx + 1
    }
    $json = ConvertTo-FastJson -Value @{ items = [object[]]$normalized }
    $raw = [System.Text.Encoding]::UTF8.GetBytes($json)
    $gzip = if ($raw.Length -ge 256) { Compress-GzipBytes -Data $raw } else { $null }
    $etag = '"' + "items-$Stamp-$($raw.Length)" + '"'
    return [pscustomobject]@{
        Stamp = $Stamp
        Items = $normalized
        RawBytes = $raw
        GzipBytes = $gzip
        ETag = $etag
    }
}

function Get-ItemsCacheEntryUnlocked {
    $dbPath = $SyncState.DatabasePath
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($dbPath).Ticks
    $cached = $SyncState.ItemsCache
    if ($null -ne $cached -and $cached.Stamp -eq $stamp) {
        return $cached
    }
    $items = @(Get-DatabaseRecords)
    $entry = New-ItemsCacheEntry -Items $items -Stamp $stamp
    $SyncState.ItemsCache = $entry
    return $entry
}

function Get-ItemsCacheEntry {
    [System.Threading.Monitor]::Enter($SyncState.DbLock)
    try {
        return Get-ItemsCacheEntryUnlocked
    } finally {
        [System.Threading.Monitor]::Exit($SyncState.DbLock)
    }
}

function Get-CachedDatabaseRecordsUnlocked {
    $entry = Get-ItemsCacheEntryUnlocked
    return @($entry.Items)
}

function Save-DatabaseRecordsAndRefreshCacheUnlocked {
    param([object[]]$Records)

    $list = @($Records)
    for ($idx = 0; $idx -lt $list.Count; $idx++) {
        $list[$idx]["no"] = $idx + 1
    }
    Write-DatabaseRecords -Records $list
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($SyncState.DatabasePath).Ticks
    $entry = New-ItemsCacheEntry -Items $list -Stamp $stamp
    $SyncState.ItemsCache = $entry
    return $entry
}

function Get-InventoryExportCsvBytes {
    [System.Threading.Monitor]::Enter($SyncState.DbLock)
    try {
        $records = @(Get-CachedDatabaseRecordsUnlocked)
        return ,(Convert-RecordsToCsvBytes -Records $records)
    } finally {
        [System.Threading.Monitor]::Exit($SyncState.DbLock)
    }
}

function Send-JsonResponse {
    param(
        [System.Net.Sockets.NetworkStream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        $Value,
        $Request = $null,
        [string]$ETag = "",
        [switch]$HeadOnly
    )
    $json = ConvertTo-FastJson -Value $Value
    $body = [System.Text.Encoding]::UTF8.GetBytes($json)
    if ($null -ne $Request -and $body.Length -ge 512 -and (Test-AcceptsGzip -Request $Request)) {
        $gz = Compress-GzipBytes -Data $body
        if ($gz.Length -lt $body.Length) {
            Send-HttpResponse -Stream $Stream -StatusCode $StatusCode -StatusText $StatusText `
                -ContentType "application/json; charset=utf-8" -Body $gz -ContentEncoding "gzip" -ETag $ETag -VaryAcceptEncoding -HeadOnly:$HeadOnly
            return
        }
    }
    Send-HttpResponse -Stream $Stream -StatusCode $StatusCode -StatusText $StatusText `
        -ContentType "application/json; charset=utf-8" -Body $body -ETag $ETag -HeadOnly:$HeadOnly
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

    $assetsRoot = [System.IO.Path]::GetFullPath((Join-Path $SyncState.Root "assets")).TrimEnd([System.IO.Path]::DirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
    $candidate = [System.IO.Path]::GetFullPath((Join-Path $assetsRoot $relative))
    if (-not $candidate.StartsWith($assetsRoot, [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) { return $null }
    return $candidate
}

function Test-IsLocalServerAddress {
    param([System.Net.IPAddress]$Address)
    if ($null -eq $Address) { return $false }
    if ($Address.IsIPv4MappedToIPv6) { $Address = $Address.MapToIPv4() }
    if ($Address.Equals([System.Net.IPAddress]::Any) -or $Address.Equals([System.Net.IPAddress]::IPv6Any)) { return $false }
    if ([System.Net.IPAddress]::IsLoopback($Address)) { return $true }
    $target = $Address.ToString()
    if ($target -eq $SyncState.ServerIp) { return $true }
    if ($null -ne $SyncState.LocalIpSet) { return $SyncState.LocalIpSet.Contains($target) }
    return $false
}

function Parse-RequestTarget {
    param([string]$RawTarget)
    $target = [string]$RawTarget
    if ($target -match '^https?://[^/]+(.*)$') {
        $target = $Matches[1]
    }
    if ([string]::IsNullOrEmpty($target)) { $target = "/" }
    $qIndex = $target.IndexOf("?")
    if ($qIndex -ge 0) {
        return @{
            Path = $target.Substring(0, $qIndex)
            Query = $target.Substring($qIndex)
        }
    }
    return @{
        Path = $target
        Query = ""
    }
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
            if ($rawBuffer.Length -eq 0) { return $null }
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

    $parsedTarget = Parse-RequestTarget -RawTarget $requestParts[1]
    return [pscustomobject]@{
        Method = $requestParts[0].ToUpperInvariant()
        Path = $parsedTarget["Path"]
        Query = $parsedTarget["Query"]
        Headers = $requestHeaders
        Body = $body
    }
}

function Invoke-HttpClient {
    param([System.Net.Sockets.TcpClient]$Client)

    $Client.NoDelay = $true
    $Client.ReceiveTimeout = 2000
    $Client.SendTimeout = 5000
    $stream = $null
    try {
        $stream = $Client.GetStream()
        $request = Read-HttpRequest -Stream $stream
        if ($null -eq $request) { return }

        $method = $request.Method
        $isHead = ($method -eq "HEAD")
        $isGetOrHead = ($method -eq "GET" -or $isHead)
        $path = $request.Path
        $remoteAddress = $Client.Client.RemoteEndPoint.Address
        if ($remoteAddress.IsIPv4MappedToIPv6) { $remoteAddress = $remoteAddress.MapToIPv4() }

        if ($method -eq "OPTIONS") {
            Send-HttpResponse -Stream $stream -StatusCode 204 -StatusText "No Content" -ContentType "" -Body ([byte[]]@()) `
                -ExtraHeadersText "Allow: GET, HEAD, POST, DELETE, OPTIONS`r`n" -HeadOnly
        } elseif ($isGetOrHead -and ($path -eq "/" -or $path -eq "/index.html")) {
            $cacheEntry = Get-IndexCacheEntry
            Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "text/html; charset=utf-8" -CacheEntry $cacheEntry -HeadOnly:$isHead
        } elseif ($isGetOrHead -and $path -eq "/favicon.ico") {
            Send-HttpResponse -Stream $stream -StatusCode 204 -StatusText "No Content" -ContentType "" -Body ([byte[]]@()) -CacheControl "public, max-age=86400" -HeadOnly
        } elseif ($isGetOrHead -and $path.StartsWith("/assets/", [System.StringComparison]::Ordinal)) {
            $assetPath = Resolve-AssetFilePath -RequestPath $path
            if ($null -eq $assetPath) {
                $body = [System.Text.Encoding]::UTF8.GetBytes("Not found.")
                Send-HttpResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -ContentType "text/plain; charset=utf-8" -Body $body -HeadOnly:$isHead
            } else {
                $assetEntry = Get-AssetCacheEntry -FilePath $assetPath
                $contentType = Get-AssetContentType -FilePath $assetPath
                Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType $contentType -CacheEntry $assetEntry -HeadOnly:$isHead
            }
        } elseif (($path -eq "/api/health" -or $path -eq "/api/server-info") -and $isGetOrHead) {
            $sIp = $SyncState.ServerIp
            $sPort = $SyncState.Port
            $isServerHost = Test-IsLocalServerAddress -Address $remoteAddress
            $hostUrl = if (-not [string]::IsNullOrWhiteSpace($env:COMPUTERNAME)) { "http://$($env:COMPUTERNAME):$sPort" } else { "http://localhost:$sPort" }
            $info = @{
                ok = $true
                app = "inventaris"
                serverIp = $sIp
                port = $sPort
                isServerHost = $isServerHost
                lanUrl = "http://${sIp}:$sPort"
                hostUrl = $hostUrl
                localUrl = "http://localhost:$sPort"
            }
            Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $info -Request $request -HeadOnly:$isHead
        } elseif ($path -eq "/api/scan" -and $isGetOrHead) {
            $fallbackHost = "$($SyncState.ServerIp):$($SyncState.Port)"
            $hostHeader = if ($request.Headers -and $request.Headers.ContainsKey("host") -and -not [string]::IsNullOrWhiteSpace($request.Headers["host"])) {
                $request.Headers["host"].Trim()
            } else {
                $fallbackHost
            }
            $clientToken = if ($request.Query -match '(?:^|[?&])t=([^&]+)') { Get-SanitizedClientScanToken -RawToken ([uri]::UnescapeDataString($Matches[1])) } else { "" }
            if (-not $SyncState.ScanScriptCache.ContainsKey($hostHeader)) {
                $SyncState.ScanScriptCache[$hostHeader] = Get-ClientScanScriptText -ServerBaseUrl ("http://" + $hostHeader)
            }
            $tokenQs = if ($clientToken) { "?t=$clientToken" } else { "" }
            $resolvedScript = ([string]$SyncState.ScanScriptCache[$hostHeader]).Replace("__INVENTARIS_TOKEN_QS__", $tokenQs)
            $scriptBytes = [System.Text.Encoding]::UTF8.GetBytes($resolvedScript)
            Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" -ContentType "text/plain; charset=utf-8" -Body $scriptBytes -HeadOnly:$isHead
        } elseif ($path -eq "/api/client-specs" -and $method -eq "POST") {
            try {
                $payloadText = [System.Text.Encoding]::UTF8.GetString($request.Body)
                $payload = ConvertFrom-FastJson -JsonText $payloadText
                $rawToken = if ($request.Query -match '(?:^|[?&])t=([^&]+)') { [uri]::UnescapeDataString($Matches[1]) } else { [string](Get-ObjProp $payload "clientToken") }
                $clientToken = Get-SanitizedClientScanToken -RawToken $rawToken
                $pushedValue = @{
                    machineName = ([string](Get-ObjProp $payload "machineName")).Trim()
                    model = ([string](Get-ObjProp $payload "model")).Trim()
                    ram = ([string](Get-ObjProp $payload "ram")).Trim()
                    hardDisk = ([string](Get-ObjProp $payload "hardDisk")).Trim()
                    processor = ([string](Get-ObjProp $payload "processor")).Trim()
                    monitorModel = ([string](Get-ObjProp $payload "monitorModel")).Trim()
                }
                foreach ($listKey in @("printers", "scanners")) {
                    if (Test-ObjHasProp $payload $listKey) {
                        $listNames = New-Object System.Collections.Generic.List[string]
                        foreach ($listItem in @(Get-ObjProp $payload $listKey)) {
                            $listText = ([string]$listItem).Trim()
                            if ($listText) { [void]$listNames.Add($listText) }
                        }
                        $pushedValue[$listKey] = $listNames.ToArray()
                    }
                }
                if ($pushedValue.ContainsKey("printers") -and $pushedValue.ContainsKey("scanners")) {
                    $filteredScanners = New-Object System.Collections.Generic.List[string]
                    foreach ($scName in @($pushedValue["scanners"])) {
                        $matchesPrinter = $false
                        foreach ($prName in @($pushedValue["printers"])) {
                            if (Test-SamePeripheralModel -FirstName $scName -SecondName $prName) {
                                $matchesPrinter = $true
                                break
                            }
                        }
                        if (-not $matchesPrinter) { [void]$filteredScanners.Add($scName) }
                    }
                    $pushedValue["scanners"] = $filteredScanners.ToArray()
                }
                $nowTicks = [DateTime]::UtcNow.Ticks
                $pushedEntry = [pscustomobject]@{ Ticks = $nowTicks; Value = $pushedValue }
                $remoteIpText = $remoteAddress.ToString()
                $SyncState.PushedClientSpecs[$remoteIpText] = $pushedEntry
                if ($clientToken) {
                    $SyncState.PushedClientSpecs["tok:" + $clientToken] = $pushedEntry
                }
                if ($SyncState.PushedClientSpecs.Count -gt 200) {
                    $expireTicks = [TimeSpan]::FromHours(12).Ticks
                    foreach ($k in @($SyncState.PushedClientSpecs.Keys)) {
                        $entry = $SyncState.PushedClientSpecs[$k]
                        if ($null -eq $entry -or ($nowTicks - $entry.Ticks) -ge $expireTicks) {
                            $SyncState.PushedClientSpecs.Remove($k)
                        }
                    }
                }
                Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{ ok = $true }
            } catch {
                Send-JsonResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Value @{ error = $_.Exception.Message }
            }
        } elseif ($path -eq "/api/specs" -and $isGetOrHead) {
            $fastMode = $request.Query -match '(?:^|[?&])mode=fast(?:&|$)'
            $forceRefresh = $request.Query -match '(?:^|[?&])refresh=1(?:&|$)'
            $pushedOnly = $request.Query -match '(?:^|[?&])pushedOnly=1(?:&|$)'
            $clientToken = if ($request.Query -match '(?:^|[?&])t=([^&]+)') { Get-SanitizedClientScanToken -RawToken ([uri]::UnescapeDataString($Matches[1])) } else { "" }
            try {
                if (Test-IsLocalServerAddress -Address $remoteAddress) {
                    $maxAgeSec = if ($forceRefresh) { 3 } else { 600 }
                    $specsValue = Get-CachedLocalHardwareSpecs -MaxAgeSeconds $maxAgeSec
                    Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $specsValue -Request $request -HeadOnly:$isHead
                } else {
                    $remoteIpText = $remoteAddress.ToString()
                    $remoteSpecs = Get-RemoteClientHardwareSpecs -ClientIp $remoteIpText -ClientToken $clientToken -FastOnly:$fastMode -ForceRefresh:$forceRefresh -PushedOnly:$pushedOnly
                    if ($null -ne $remoteSpecs) {
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $remoteSpecs -Request $request -HeadOnly:$isHead
                    } else {
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{ available = $false } -Request $request -HeadOnly:$isHead
                    }
                }
            } catch {
                Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{ available = $false } -Request $request -HeadOnly:$isHead
            }
        } elseif ($path -eq "/api/import" -and $method -eq "POST") {
            try {
                $importOut = Import-DatabaseCsvBytes -CsvBytes $request.Body
                Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $importOut.Result -Request $request -ETag $importOut.ETag
            } catch {
                Send-JsonResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Value @{ error = $_.Exception.Message }
            }
        } elseif ($path -eq "/api/export" -and $isGetOrHead) {
            $body = Get-InventoryExportCsvBytes
            $fileName = "inventaris-" + (Get-Date -Format "yyyy-MM-dd") + ".csv"
            Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" `
                -ContentType "text/csv; charset=utf-8" `
                -Body $body -ContentDisposition "attachment; filename=`"$fileName`"" -HeadOnly:$isHead
        } elseif ($path -eq "/api/items" -and $isGetOrHead) {
            $itemsCacheEntry = Get-ItemsCacheEntry
            Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "application/json; charset=utf-8" -CacheEntry $itemsCacheEntry -HeadOnly:$isHead
        } elseif ($path -eq "/api/items" -and $method -eq "POST") {
            $record = $null
            try {
                $payloadText = [System.Text.Encoding]::UTF8.GetString($request.Body)
                $payload = ConvertFrom-FastJson -JsonText $payloadText
                $record = ConvertTo-InventoryRecord -Payload $payload
            } catch {
                Send-JsonResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Value @{ error = $_.Exception.Message }
                return
            }

            $entryOut = $null
            [System.Threading.Monitor]::Enter($SyncState.DbLock)
            try {
                $items = @(Get-CachedDatabaseRecordsUnlocked)
                $found = $false
                for ($index = 0; $index -lt $items.Count; $index++) {
                    if ($items[$index]["id"] -eq $record["id"]) {
                        $items[$index] = $record
                        $found = $true
                        break
                    }
                }
                if (-not $found) {
                    $nextList = New-Object System.Collections.Generic.List[object]($items.Count + 1)
                    foreach ($it in $items) { [void]$nextList.Add($it) }
                    [void]$nextList.Add($record)
                    $items = $nextList.ToArray()
                }
                $entryOut = Save-DatabaseRecordsAndRefreshCacheUnlocked -Records $items
            } finally {
                [System.Threading.Monitor]::Exit($SyncState.DbLock)
            }
            Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "application/json; charset=utf-8" -CacheEntry $entryOut
        } elseif ($path.StartsWith("/api/items/") -and $method -eq "DELETE") {
            $id = [uri]::UnescapeDataString($path.Substring("/api/items/".Length))
            $entryOut = $null
            $notFound = $false
            [System.Threading.Monitor]::Enter($SyncState.DbLock)
            try {
                $items = @(Get-CachedDatabaseRecordsUnlocked)
                $remaining = New-Object System.Collections.Generic.List[object]
                foreach ($it in $items) {
                    if ($it["id"] -ne $id) { [void]$remaining.Add($it) }
                }
                if ($remaining.Count -eq $items.Count) {
                    $notFound = $true
                } else {
                    $entryOut = Save-DatabaseRecordsAndRefreshCacheUnlocked -Records $remaining.ToArray()
                }
            } finally {
                [System.Threading.Monitor]::Exit($SyncState.DbLock)
            }
            if ($notFound) {
                Send-JsonResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Value @{ error = "Data tidak ditemukan di database CSV." }
                return
            }
            Send-CachedPayloadResponse -Stream $stream -Request $request -ContentType "application/json; charset=utf-8" -CacheEntry $entryOut
        } elseif ($method -notin @("GET", "HEAD", "POST", "DELETE", "OPTIONS")) {
            $body = [System.Text.Encoding]::UTF8.GetBytes("Method not allowed.")
            Send-HttpResponse -Stream $stream -StatusCode 405 -StatusText "Method Not Allowed" -ContentType "text/plain; charset=utf-8" -Body $body
        } else {
            $body = [System.Text.Encoding]::UTF8.GetBytes("Not found.")
            Send-HttpResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -ContentType "text/plain; charset=utf-8" -Body $body -HeadOnly:$isHead
        }
    } catch {
        Write-Warning "Ups, ada permintaan yang gagal nih: $($_.Exception.Message)"
        if ($null -ne $stream) {
            $message = if ($_.Exception.Message -match 'dikunci|Excel|digunakan') {
                $_.Exception.Message
            } else {
                "Gagal memproses data inventaris. Periksa file database CSV, lalu tutup jika sedang dikunci aplikasi lain."
            }
            try {
                Send-JsonResponse -Stream $stream -StatusCode 500 -StatusText "Internal Server Error" -Value @{ error = $message }
            } catch {
                Write-Warning "Aduh, balasan error-nya juga gagal dikirim: $($_.Exception.Message)"
            }
        }
    } finally {
        if ($null -ne $stream) { try { $stream.Dispose() } catch {} }
        try { $Client.Close() } catch {}
    }
}

$SyncState = [hashtable]::Synchronized(@{
    Root = $root
    DatabasePath = $databasePath
    ServerIp = "127.0.0.1"
    Port = $port
    Headers = $headers
    LocalIpSet = $null
    DbLock = New-Object object
    SpecsLock = New-Object object
    IndexCache = $null
    AssetCache = [hashtable]::Synchronized(@{})
    ItemsCache = $null
    SpecsCache = $null
    ScanScriptCache = [hashtable]::Synchronized(@{})
    RemoteSpecsCache = [hashtable]::Synchronized(@{})
    PushedClientSpecs = [hashtable]::Synchronized(@{})
})

try {
    Initialize-InventoryConnection
    try {
        $null = Get-IndexCacheEntry
        $null = Get-ItemsCacheEntry
    } catch {}
} catch {
    $msg = "Waduh, database inventaris gagal disiapin: $($_.Exception.Message)"
    Write-StartupErrorLog -Message $msg
    Write-Error $msg
    exit 1
}

$serverIp = $SyncState.ServerIp

$candidatePorts = @($port, 8780, 8767, 8768, 8865, 8876, 8965) | Select-Object -Unique
$listener = $null
$boundPort = 0
$lastBindError = ""
foreach ($tryPort in $candidatePorts) {
    try {
        $candListener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Any, $tryPort)
        $candListener.Start()
        $listener = $candListener
        $boundPort = $tryPort
        break
    } catch {
        $lastBindError = $_.Exception.Message
        if ($null -ne $candListener) { try { $candListener.Stop() } catch {} }
    }
}
if ($null -eq $listener) {
    $msg = "Yah, server nggak bisa nyala di port $($candidatePorts -join ', '). Detail: $lastBindError"
    Write-StartupErrorLog -Message $msg
    Write-Error $msg
    exit 1
}
$port = $boundPort
$SyncState.Port = $port
try {
    $utf8NoBomActive = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($activeServerFile, [string]$port, $utf8NoBomActive)
} catch {}

$iss = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
$exportFunctions = @(
    "New-JsonSerializer", "ConvertTo-FastJson", "ConvertFrom-FastJson", "Get-ObjProp", "Test-ObjHasProp",
    "ConvertTo-OptionalYear", "Format-OptionalYear", "Resolve-CanonicalBuildingName",
    "Get-RowFieldByName", "Get-FirstRowFieldByNames", "Normalize-CompareText", "Get-ExtractedPcName",
    "Get-RecordDeviceKey", "Get-RecordContentKey", "Read-CsvRecordsFromPath", "Get-DatabaseRecords",
    "Import-DatabaseCsvBytes", "Append-CsvCell", "Convert-RecordsToCsvBytes", "Write-DatabaseRecords",
    "ConvertTo-PeripheralCondition", "ConvertTo-InventoryRecord", "Test-TcpPortsOpenParallel",
    "ConvertFrom-MonitorEdidBytes", "Format-MonitorLabel", "Get-WmiOrCimInstances", "Get-MemoryDdrLabel",
    "Get-StorageBrandName", "Format-StorageDriveSpec", "Get-HardwareSpecsValue", "Get-CachedLocalHardwareSpecs", "Get-SanitizedClientScanToken", "Get-ClientScanScriptText",
    "Get-InstalledPrinterNames", "Get-InstalledScannerNames", "Test-WiredPrinter", "Test-PrinterOffline", "Get-PeripheralNameKey", "Test-SamePeripheralModel", "ConvertFrom-PeripheralCsvText",
    "Get-NetBiosHostNameFromIp", "Get-ClientHostNameFromIp", "Get-RemoteClientHardwareSpecs", "Compress-GzipBytes", "Test-AcceptsGzip", "Test-IfNoneMatch",
    "Send-NotModifiedResponse", "Send-HttpResponse", "Send-CachedPayloadResponse",
    "Get-IndexCacheEntry", "Get-AssetCacheEntry", "New-ItemsCacheEntry", "Get-ItemsCacheEntryUnlocked",
    "Get-ItemsCacheEntry", "Get-CachedDatabaseRecordsUnlocked", "Save-DatabaseRecordsAndRefreshCacheUnlocked",
    "Get-InventoryExportCsvBytes", "Send-JsonResponse", "Get-AssetContentType", "Resolve-AssetFilePath",
    "Test-IsLocalServerAddress", "Parse-RequestTarget", "Read-HttpRequest", "Invoke-HttpClient"
)
foreach ($fnName in $exportFunctions) {
    $fnBody = (Get-Item "function:$fnName").ScriptBlock.ToString()
    [void]$iss.Commands.Add((New-Object System.Management.Automation.Runspaces.SessionStateFunctionEntry($fnName, $fnBody)))
}
[void]$iss.Variables.Add((New-Object System.Management.Automation.Runspaces.SessionStateVariableEntry("SyncState", $SyncState, $null)))

$pool = [runspacefactory]::CreateRunspacePool(2, 8, $iss, $Host)
$pool.CleanupInterval = [TimeSpan]::FromMinutes(2)
$pool.Open()

$url = if ($serverIp -and $serverIp -ne "127.0.0.1") { "http://${serverIp}:$port/" } else { "http://localhost:$port/" }
Write-Host "Server inventaris aktif di $url (akses lokal: http://localhost:$port/)"
Write-Host "Database CSV: $databasePath"
Write-Host "Server siap menerima koneksi dari jaringan. Jika PC lain belum terhubung, izinkan TCP $port di Windows Firewall."
Write-Host "Tekan Ctrl+C untuk menghentikan server."

$activeJobs = New-Object System.Collections.Generic.List[object]

# Pre-warm server hardware specs cache asynchronously so the first client check is instant
$warmupPs = [powershell]::Create()
$warmupPs.RunspacePool = $pool
[void]$warmupPs.AddScript({
    try {
        $null = Get-CachedLocalHardwareSpecs -MaxAgeSeconds 600
    } catch {}
})
$warmupHandle = $warmupPs.BeginInvoke()
[void]$activeJobs.Add([pscustomobject]@{ PowerShell = $warmupPs; Handle = $warmupHandle })

if (-not $NoBrowser) {
    try { Start-Process -FilePath $url } catch {
        try { Start-Process -FilePath "http://localhost:$port/" } catch {}
    }
}

try {
    $acceptTask = $listener.AcceptTcpClientAsync()
    while ($true) {
        if ($acceptTask.Wait(1000)) {
            $client = $acceptTask.GetAwaiter().GetResult()
            $acceptTask = $listener.AcceptTcpClientAsync()

            $ps = [powershell]::Create()
            $ps.RunspacePool = $pool
            [void]$ps.AddScript({ param($c) Invoke-HttpClient -Client $c }).AddArgument($client)
            $handle = $ps.BeginInvoke()
            [void]$activeJobs.Add([pscustomobject]@{ PowerShell = $ps; Handle = $handle })
        }

        for ($i = $activeJobs.Count - 1; $i -ge 0; $i--) {
            $job = $activeJobs[$i]
            if ($job.Handle.IsCompleted) {
                try { $null = $job.PowerShell.EndInvoke($job.Handle) } catch {}
                $job.PowerShell.Dispose()
                $activeJobs.RemoveAt($i)
            }
        }
    }
} finally {
    try { if (Test-Path -LiteralPath $activeServerFile -PathType Leaf) { Remove-Item -LiteralPath $activeServerFile -Force -ErrorAction SilentlyContinue } } catch {}
    try { $listener.Stop() } catch {}
    foreach ($job in $activeJobs) {
        try { $job.PowerShell.Stop() } catch {}
        try { $job.PowerShell.Dispose() } catch {}
    }
    try { $pool.Close(); $pool.Dispose() } catch {}
}
