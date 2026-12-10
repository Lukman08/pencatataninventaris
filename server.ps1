$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$workbookPath = Join-Path (Join-Path $root "database") "datainventarisit2026.xlsx"
$serverIp = ""
$port = 8765
$script:sharedStrings = @()
$spreadsheetNamespace = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
$currentHeaders = @(
    "No", "Lokasi Gedung", "Ruangan", "Model PC", "Tahun Inventaris PC",
    "Spesifikasi PC", "Model Monitor", "Tahun Inventaris Monitor",
    "Ada Printer?", "Jumlah Printer",
    "Printer 1 Model", "Printer 1 Tahun Inventaris", "Printer 2 Model", "Printer 2 Tahun Inventaris",
    "Printer 3 Model", "Printer 3 Tahun Inventaris", "Printer 4 Model", "Printer 4 Tahun Inventaris",
    "Printer 5 Model", "Printer 5 Tahun Inventaris", "Ada Scanner?", "Jumlah Scanner",
    "Scanner 1 Model", "Scanner 1 Tahun Inventaris", "Scanner 2 Model", "Scanner 2 Tahun Inventaris",
    "Scanner 3 Model", "Scanner 3 Tahun Inventaris", "Scanner 4 Model", "Scanner 4 Tahun Inventaris",
    "Scanner 5 Model", "Scanner 5 Tahun Inventaris", "Kondisi Perangkat", "Catatan", "ID"
)
$headers = @($currentHeaders) + @(
    "Printer 1 Kondisi", "Printer 2 Kondisi", "Printer 3 Kondisi", "Printer 4 Kondisi", "Printer 5 Kondisi",
    "Scanner 1 Kondisi", "Scanner 2 Kondisi", "Scanner 3 Kondisi", "Scanner 4 Kondisi", "Scanner 5 Kondisi"
)
$previousHeaders = @(
    "No", "Lokasi Gedung", "Ruangan", "Model PC", "Tahun Inventaris PC",
    "Spesifikasi PC", "Model Monitor", "Tahun Inventaris Monitor",
    "Ada Printer?", "Jumlah Printer",
    "Printer 1 Model", "Printer 1 Tahun Inventaris", "Printer 2 Model", "Printer 2 Tahun Inventaris",
    "Printer 3 Model", "Printer 3 Tahun Inventaris", "Printer 4 Model", "Printer 4 Tahun Inventaris",
    "Printer 5 Model", "Printer 5 Tahun Inventaris", "Model Scanner", "Tahun Inventaris Scanner",
    "Kondisi Perangkat", "Catatan", "ID"
)
$legacyHeaders = @(
    "ID", "Kode Barang", "Nama Barang", "Jenis Barang", "Tahun Inventaris",
    "RAM", "Hard disk", "Prosesor", "Jumlah", "Satuan", "Lokasi",
    "Kondisi", "Tanggal Masuk", "Catatan"
)

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-ColumnName {
    param([int]$Index)

    $name = ""
    while ($Index -gt 0) {
        $remainder = ($Index - 1) % 26
        $name = [string][char]([int][char]"A" + $remainder) + $name
        $Index = [math]::Floor(($Index - 1) / 26)
    }
    return $name
}

function Get-ColumnIndex {
    param([string]$Reference)

    $letters = [regex]::Match($Reference, "^[A-Z]+").Value
    $index = 0
    foreach ($letter in $letters.ToCharArray()) {
        $index = ($index * 26) + ([int]$letter - [int][char]"A" + 1)
    }
    return $index
}

function Set-WorkbookSharedStrings {
    param([System.IO.Compression.ZipArchive]$Archive)

    $script:sharedStrings = @()
    $entry = $Archive.GetEntry("xl/sharedStrings.xml")
    if ($null -eq $entry) { return }

    $reader = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
    try {
        $document = New-Object System.Xml.XmlDocument
        $document.LoadXml($reader.ReadToEnd())
    } finally {
        $reader.Dispose()
    }

    $namespaceManager = New-Object System.Xml.XmlNamespaceManager($document.NameTable)
    $namespaceManager.AddNamespace("x", $spreadsheetNamespace)
    $values = New-Object System.Collections.Generic.List[string]
    foreach ($item in $document.SelectNodes("/x:sst/x:si", $namespaceManager)) {
        $values.Add($item.InnerText)
    }
    $script:sharedStrings = $values.ToArray()
}

function Get-CellText {
    param(
        [System.Xml.XmlElement]$Cell,
        [System.Xml.XmlNamespaceManager]$NamespaceManager
    )

    $inlineText = $Cell.SelectSingleNode("x:is/x:t", $NamespaceManager)
    if ($null -ne $inlineText) { return $inlineText.InnerText }
    $value = $Cell.SelectSingleNode("x:v", $NamespaceManager)
    if ($null -ne $value) {
        if ($Cell.GetAttribute("t") -eq "s") {
            $index = 0
            if (-not [int]::TryParse($value.InnerText, [ref]$index) -or
                $index -lt 0 -or $index -ge $script:sharedStrings.Count) {
                throw "Indeks shared string di workbook tidak valid."
            }
            return $script:sharedStrings[$index]
        }
        return $value.InnerText
    }
    return ""
}

function Get-WorksheetDocument {
    $archive = [System.IO.Compression.ZipFile]::OpenRead($workbookPath)
    try {
        Set-WorkbookSharedStrings -Archive $archive
        $entry = $archive.GetEntry("xl/worksheets/sheet1.xml")
        if ($null -eq $entry) { throw "Sheet pertama tidak ditemukan di file Excel." }
        $reader = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
        try {
            $document = New-Object System.Xml.XmlDocument
            $document.LoadXml($reader.ReadToEnd())
            return $document
        } finally {
            $reader.Dispose()
        }
    } finally {
        $archive.Dispose()
    }
}

function ConvertTo-OptionalYear {
    param([object]$Value, [string]$Label, [int]$MinimumYear = 1900, [int]$MaximumYear = 9999, [switch]$RejectZero)

    if ([string]::IsNullOrWhiteSpace([string]$Value)) { return 0 }
    $year = 0
    $isInteger = [int]::TryParse([string]$Value, [ref]$year)
    if ($isInteger -and $year -eq 0 -and -not $RejectZero) { return 0 }
    if (-not $isInteger -or $year -lt $MinimumYear -or $year -gt $MaximumYear) {
        if ($MinimumYear -ge 2005) {
            throw "$Label tidak valid. Pastikan format tahun benar: isi 4 angka antara $MinimumYear-$MaximumYear."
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

function Get-WorkbookRecords {
    if (-not (Test-Path -LiteralPath $workbookPath -PathType Leaf)) {
        throw "File Excel tidak ditemukan: $workbookPath"
    }

    $sheetXml = Get-WorksheetDocument
    $namespaceManager = New-Object System.Xml.XmlNamespaceManager($sheetXml.NameTable)
    $namespaceManager.AddNamespace("x", $spreadsheetNamespace)
    $rows = $sheetXml.SelectNodes("/x:worksheet/x:sheetData/x:row", $namespaceManager)
    if ($rows.Count -eq 0) { return }

    $legacyHeaderMatch = $true
    for ($index = 0; $index -lt $legacyHeaders.Count; $index++) {
        $reference = (Get-ColumnName -Index ($index + 1)) + "1"
        $cell = $rows[0].SelectSingleNode("x:c[@r='$reference']", $namespaceManager)
        $actual = if ($null -ne $cell) { Get-CellText -Cell $cell -NamespaceManager $namespaceManager } else { "" }
        if ($actual -cne $legacyHeaders[$index]) { $legacyHeaderMatch = $false; break }
    }

    if ($legacyHeaderMatch) {
        $legacyRecords = New-Object System.Collections.Generic.List[object]
        for ($rowIndex = 1; $rowIndex -lt $rows.Count; $rowIndex++) {
            $values = New-Object string[] $legacyHeaders.Count
            foreach ($cell in $rows[$rowIndex].SelectNodes("x:c", $namespaceManager)) {
                $columnIndex = (Get-ColumnIndex -Reference $cell.GetAttribute("r")) - 1
                if ($columnIndex -ge 0 -and $columnIndex -lt $values.Length) {
                    $values[$columnIndex] = Get-CellText -Cell $cell -NamespaceManager $namespaceManager
                }
            }
            if ([string]::IsNullOrWhiteSpace($values[0])) { continue }

            $year = ConvertTo-OptionalYear -Value $values[4] -Label "Tahun inventaris lama"
            $categoryAndName = ($values[3] + " " + $values[2]).ToLowerInvariant()
            $pcModel = ""
            $monitorModel = ""
            $scannerModel = ""
            $printers = @()
            $specification = @(
                if ($values[7]) { "Prosesor: $($values[7])" }
                if ($values[5]) { "RAM: $($values[5])" }
                if ($values[6]) { "Hard disk: $($values[6])" }
            ) -join "; "

            if ($categoryAndName -match "printer|print") {
                $printers = @([pscustomobject]@{ model = $values[2]; year = $year; condition = "Belum diisi" })
            } elseif ($categoryAndName -match "scanner|scaner") {
                $scannerModel = $values[2]
            } elseif ($categoryAndName -match "monitor|display") {
                $monitorModel = $values[2]
            } elseif ($categoryAndName -match "komputer|computer|laptop|\bpc\b") {
                $pcModel = $values[2]
            }

            $legacyNotes = @()
            if ($values[13]) { $legacyNotes += $values[13] }
            $legacyDetails = @()
            if ($values[1]) { $legacyDetails += "Kode: $($values[1])" }
            if ($values[3]) { $legacyDetails += "Jenis: $($values[3])" }
            if ($values[8]) { $legacyDetails += "Jumlah: $($values[8]) $($values[9])".Trim() }
            if (-not $pcModel -and -not $monitorModel -and -not $scannerModel -and $printers.Count -eq 0) {
                $legacyDetails += "Nama barang: $($values[2])"
            }
            if ($legacyDetails.Count -gt 0) { $legacyNotes += "Data lama: " + ($legacyDetails -join "; ") }

            $building = "Unit lainnya"
            $room = if ([string]::IsNullOrWhiteSpace($values[10])) { "Belum diisi" } else { $values[10] }
            $legacyRecords.Add([pscustomobject]@{
                id = $values[0]
                no = $rowIndex
                building = $building
                room = $room
                pcModel = $pcModel
                pcYear = if ($pcModel) { $year } else { 0 }
                pcSpecification = $specification
                monitorModel = $monitorModel
                monitorYear = if ($monitorModel) { $year } else { 0 }
                printers = $printers
                scanners = if ($scannerModel) { @([pscustomobject]@{ model = $scannerModel; year = $year; condition = "Belum diisi" }) } else { @() }
                scannerModel = $scannerModel
                scannerYear = if ($scannerModel) { $year } else { 0 }
                condition = if ($values[11]) { $values[11] } else { "Baik" }
                notes = $legacyNotes -join " | "
            })
        }
        return $legacyRecords.ToArray()
    }

    $previousHeaderMatch = $true
    for ($index = 0; $index -lt $previousHeaders.Count; $index++) {
        $reference = (Get-ColumnName -Index ($index + 1)) + "1"
        $cell = $rows[0].SelectSingleNode("x:c[@r='$reference']", $namespaceManager)
        $actual = if ($null -ne $cell) { Get-CellText -Cell $cell -NamespaceManager $namespaceManager } else { "" }
        if ($actual -cne $previousHeaders[$index]) { $previousHeaderMatch = $false; break }
    }

    $currentHeaderMatch = $true
    for ($index = 0; $index -lt $currentHeaders.Count; $index++) {
        $reference = (Get-ColumnName -Index ($index + 1)) + "1"
        $cell = $rows[0].SelectSingleNode("x:c[@r='$reference']", $namespaceManager)
        $actual = if ($null -ne $cell) { Get-CellText -Cell $cell -NamespaceManager $namespaceManager } else { "" }
        if ($actual -cne $currentHeaders[$index]) { $currentHeaderMatch = $false; break }
    }

    $extendedHeaderMatch = $true
    for ($index = 0; $index -lt $headers.Count; $index++) {
        $reference = (Get-ColumnName -Index ($index + 1)) + "1"
        $cell = $rows[0].SelectSingleNode("x:c[@r='$reference']", $namespaceManager)
        $actual = if ($null -ne $cell) { Get-CellText -Cell $cell -NamespaceManager $namespaceManager } else { "" }
        if ($actual -cne $headers[$index]) { $extendedHeaderMatch = $false; break }
    }

    if (-not $previousHeaderMatch -and -not $currentHeaderMatch -and -not $extendedHeaderMatch) {
        throw "Format sheet pertama tidak sesuai. Baris pertama harus berisi header inventaris terbaru."
    }
    $isPreviousSchema = $previousHeaderMatch
    $isExtendedSchema = $extendedHeaderMatch
    $activeHeaders = if ($isPreviousSchema) {
        $previousHeaders
    } elseif ($isExtendedSchema) {
        $headers
    } else {
        $currentHeaders
    }

    $records = New-Object System.Collections.Generic.List[object]
    for ($rowIndex = 1; $rowIndex -lt $rows.Count; $rowIndex++) {
        $values = New-Object string[] $activeHeaders.Count
        foreach ($cell in $rows[$rowIndex].SelectNodes("x:c", $namespaceManager)) {
            $columnIndex = (Get-ColumnIndex -Reference $cell.GetAttribute("r")) - 1
            if ($columnIndex -ge 0 -and $columnIndex -lt $values.Length) {
                $values[$columnIndex] = Get-CellText -Cell $cell -NamespaceManager $namespaceManager
            }
        }
        if ([string]::IsNullOrWhiteSpace($values[1]) -and [string]::IsNullOrWhiteSpace($values[2])) { continue }

        $printerCount = 0
        if (-not [string]::IsNullOrWhiteSpace($values[9]) -and
            (-not [int]::TryParse($values[9], [ref]$printerCount) -or $printerCount -lt 0 -or $printerCount -gt 5)) {
            throw "Jumlah printer di workbook harus antara 0 sampai 5."
        }
        $printers = New-Object System.Collections.Generic.List[object]
        for ($printerIndex = 0; $printerIndex -lt $printerCount; $printerIndex++) {
            $columnIndex = 10 + ($printerIndex * 2)
            $printerYear = ConvertTo-OptionalYear -Value $values[$columnIndex + 1] -Label ("Tahun inventaris printer " + ($printerIndex + 1))
            $printerCondition = if ($isExtendedSchema) { $values[35 + $printerIndex] } else { "Belum diisi" }
            if ([string]::IsNullOrWhiteSpace($printerCondition)) { $printerCondition = "Belum diisi" }
            $printers.Add([pscustomobject]@{
                model = $values[$columnIndex]
                year = $printerYear
                condition = $printerCondition
            })
        }

        $scanners = New-Object System.Collections.Generic.List[object]
        if ($isPreviousSchema) {
            if (-not [string]::IsNullOrWhiteSpace($values[20])) {
                $scannerYear = ConvertTo-OptionalYear -Value $values[21] -Label "Tahun inventaris scanner"
                $scanners.Add([pscustomobject]@{ model = $values[20]; year = $scannerYear; condition = "Belum diisi" })
            }
        } else {
            $scannerCount = 0
            if (-not [string]::IsNullOrWhiteSpace($values[21]) -and
                (-not [int]::TryParse($values[21], [ref]$scannerCount) -or $scannerCount -lt 0 -or $scannerCount -gt 5)) {
                throw "Jumlah scanner di workbook harus antara 0 sampai 5."
            }
            for ($scannerIndex = 0; $scannerIndex -lt $scannerCount; $scannerIndex++) {
                $columnIndex = 22 + ($scannerIndex * 2)
                $scannerYear = ConvertTo-OptionalYear -Value $values[$columnIndex + 1] -Label ("Tahun inventaris scanner " + ($scannerIndex + 1))
                $scannerCondition = if ($isExtendedSchema) { $values[40 + $scannerIndex] } else { "Belum diisi" }
                if ([string]::IsNullOrWhiteSpace($scannerCondition)) { $scannerCondition = "Belum diisi" }
                $scanners.Add([pscustomobject]@{
                    model = $values[$columnIndex]
                    year = $scannerYear
                    condition = $scannerCondition
                })
            }
        }

        $idIndex = if ($isPreviousSchema) { 24 } else { 34 }
        $conditionIndex = if ($isPreviousSchema) { 22 } else { 32 }
        $notesIndex = if ($isPreviousSchema) { 23 } else { 33 }
        $id = $values[$idIndex]
        if ([string]::IsNullOrWhiteSpace($id)) { $id = [guid]::NewGuid().ToString() }
        $records.Add([pscustomobject]@{
            id = $id
            no = $rowIndex
            building = $values[1]
            room = $values[2]
            pcModel = $values[3]
            pcYear = ConvertTo-OptionalYear -Value $values[4] -Label "Tahun inventaris PC"
            pcSpecification = $values[5]
            monitorModel = $values[6]
            monitorYear = ConvertTo-OptionalYear -Value $values[7] -Label "Tahun inventaris monitor"
            printers = $printers.ToArray()
            scanners = $scanners.ToArray()
            scannerModel = if ($scanners.Count -gt 0) { $scanners[0].model } else { "" }
            scannerYear = if ($scanners.Count -gt 0) { $scanners[0].year } else { 0 }
            condition = $values[$conditionIndex]
            notes = $values[$notesIndex]
        })
    }
    return $records.ToArray()
}

function Initialize-InventoryConnection {
    $databaseFolder = Split-Path -Parent $workbookPath
    if (-not (Test-Path -LiteralPath $databaseFolder -PathType Container)) {
        throw "Folder database tidak ditemukan: $databaseFolder"
    }
    if (-not (Test-Path -LiteralPath $workbookPath -PathType Leaf)) {
        throw "File Excel tidak ditemukan: $workbookPath"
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

function Get-ConfiguredClientArchiveBytes {
    $files = @(
        @{ Source = "client\client-web\INVENTARIS_WEB_CLIENT.bat"; Entry = "client-web\INVENTARIS_WEB_CLIENT.bat" },
        @{ Source = "client\client-desktop\INVENTARIS_CLIENT.bat"; Entry = "client-desktop\INVENTARIS_CLIENT.bat" },
        @{ Source = "client\client-desktop\INVENTARIS_CLIENT.ps1"; Entry = "client-desktop\INVENTARIS_CLIENT.ps1" },
        @{ Source = "client\deteksi-pc.ps1"; Entry = "deteksi-pc.ps1" },
        @{ Source = "client\MANUAL_BOOK_CLIENT.txt"; Entry = "MANUAL_BOOK_CLIENT.txt" }
    )
    $output = New-Object System.IO.MemoryStream
    $archive = $null
    try {
        $archive = New-Object System.IO.Compression.ZipArchive(
            $output,
            [System.IO.Compression.ZipArchiveMode]::Create,
            $true
        )
        foreach ($file in $files) {
            $sourcePath = Join-Path $root $file.Source
            if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
                throw "File paket client tidak ditemukan: $sourcePath"
            }
            $entry = $archive.CreateEntry($file.Entry, [System.IO.Compression.CompressionLevel]::Optimal)
            $entryStream = $entry.Open()
            $reader = $null
            $writer = $null
            try {
                $reader = New-Object System.IO.StreamReader(
                    $sourcePath,
                    [System.Text.Encoding]::UTF8,
                    $true
                )
                $clientFileContents = $reader.ReadToEnd().Replace("192.168.20.29", $serverIp)
                $writer = New-Object System.IO.StreamWriter($entryStream, [System.Text.Encoding]::UTF8)
                $writer.Write($clientFileContents)
            } finally {
                if ($null -ne $writer) { $writer.Dispose() } else { $entryStream.Dispose() }
                if ($null -ne $reader) { $reader.Dispose() }
            }
        }
        $archive.Dispose()
        $archive = $null
        return $output.ToArray()
    } finally {
        if ($null -ne $archive) { $archive.Dispose() }
        $output.Dispose()
    }
}

function Add-WorksheetCell {
    param(
        [System.Xml.XmlDocument]$Document,
        [System.Xml.XmlElement]$Row,
        [string]$Reference,
        [string]$Value,
        [bool]$Numeric = $false,
        [int]$StyleIndex = -1
    )

    $cell = $Document.CreateElement("c", $spreadsheetNamespace)
    $cell.SetAttribute("r", $Reference)
    if ($StyleIndex -ge 0) { $cell.SetAttribute("s", [string]$StyleIndex) }
    if ($Numeric -and -not [string]::IsNullOrWhiteSpace($Value)) {
        $cell.SetAttribute("t", "n")
        $valueElement = $Document.CreateElement("v", $spreadsheetNamespace)
        $valueElement.InnerText = $Value
        [void]$cell.AppendChild($valueElement)
    } else {
        $cell.SetAttribute("t", "inlineStr")
        $inlineString = $Document.CreateElement("is", $spreadsheetNamespace)
        $textElement = $Document.CreateElement("t", $spreadsheetNamespace)
        [void]$textElement.SetAttribute("space", "http://www.w3.org/XML/1998/namespace", "preserve")
        $textElement.InnerText = $Value
        [void]$inlineString.AppendChild($textElement)
        [void]$cell.AppendChild($inlineString)
    }
    [void]$Row.AppendChild($cell)
}

function Ensure-WorkbookStyles {
    param([System.IO.Compression.ZipArchive]$Archive)

    $entry = $Archive.GetEntry("xl/styles.xml")
    if ($null -eq $entry) { throw "Pengaturan gaya workbook tidak ditemukan." }

    $reader = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
    try {
        $document = New-Object System.Xml.XmlDocument
        $document.PreserveWhitespace = $true
        $document.LoadXml($reader.ReadToEnd())
    } finally {
        $reader.Dispose()
    }

    $namespaceManager = New-Object System.Xml.XmlNamespaceManager($document.NameTable)
    $namespaceManager.AddNamespace("x", $spreadsheetNamespace)

    $fonts = $document.SelectSingleNode("/x:styleSheet/x:fonts", $namespaceManager)
    $fills = $document.SelectSingleNode("/x:styleSheet/x:fills", $namespaceManager)
    $borders = $document.SelectSingleNode("/x:styleSheet/x:borders", $namespaceManager)
    $cellXfs = $document.SelectSingleNode("/x:styleSheet/x:cellXfs", $namespaceManager)
    if ($null -eq $fonts -or $null -eq $fills -or $null -eq $borders -or $null -eq $cellXfs) {
        throw "Format gaya workbook tidak valid."
    }

    $headerFont = $document.CreateElement("font", $spreadsheetNamespace)
    [void]$headerFont.AppendChild($document.CreateElement("sz", $spreadsheetNamespace)).SetAttribute("val", "11")
    [void]$headerFont.AppendChild($document.CreateElement("b", $spreadsheetNamespace))
    $headerFontColor = $document.CreateElement("color", $spreadsheetNamespace)
    $headerFontColor.SetAttribute("rgb", "FFFFFFFF")
    [void]$headerFont.AppendChild($headerFontColor)
    $headerFontName = $document.CreateElement("name", $spreadsheetNamespace)
    $headerFontName.SetAttribute("val", "Calibri")
    [void]$headerFont.AppendChild($headerFontName)
    [void]$fonts.AppendChild($headerFont)
    $headerFontIndex = $fonts.ChildNodes.Count - 1

    $headerFill = $document.CreateElement("fill", $spreadsheetNamespace)
    $headerPattern = $document.CreateElement("patternFill", $spreadsheetNamespace)
    $headerPattern.SetAttribute("patternType", "solid")
    $headerForeground = $document.CreateElement("fgColor", $spreadsheetNamespace)
    $headerForeground.SetAttribute("rgb", "FF1F4E79")
    [void]$headerPattern.AppendChild($headerForeground)
    [void]$headerFill.AppendChild($headerPattern)
    [void]$fills.AppendChild($headerFill)
    $headerFillIndex = $fills.ChildNodes.Count - 1

    $alternateFill = $document.CreateElement("fill", $spreadsheetNamespace)
    $alternatePattern = $document.CreateElement("patternFill", $spreadsheetNamespace)
    $alternatePattern.SetAttribute("patternType", "solid")
    $alternateForeground = $document.CreateElement("fgColor", $spreadsheetNamespace)
    $alternateForeground.SetAttribute("rgb", "FFF2F6FC")
    [void]$alternatePattern.AppendChild($alternateForeground)
    [void]$alternateFill.AppendChild($alternatePattern)
    [void]$fills.AppendChild($alternateFill)
    $alternateFillIndex = $fills.ChildNodes.Count - 1

    $bodyBorder = $document.CreateElement("border", $spreadsheetNamespace)
    foreach ($sideName in @("left", "right", "top", "bottom")) {
        $side = $document.CreateElement($sideName, $spreadsheetNamespace)
        $side.SetAttribute("style", "thin")
        $color = $document.CreateElement("color", $spreadsheetNamespace)
        $color.SetAttribute("rgb", "FFD9E4F2")
        [void]$side.AppendChild($color)
        [void]$bodyBorder.AppendChild($side)
    }
    [void]$bodyBorder.AppendChild($document.CreateElement("diagonal", $spreadsheetNamespace))
    [void]$borders.AppendChild($bodyBorder)
    $bodyBorderIndex = $borders.ChildNodes.Count - 1

    $headerXf = $document.CreateElement("xf", $spreadsheetNamespace)
    $headerXf.SetAttribute("numFmtId", "0")
    $headerXf.SetAttribute("fontId", [string]$headerFontIndex)
    $headerXf.SetAttribute("fillId", [string]$headerFillIndex)
    $headerXf.SetAttribute("borderId", [string]$bodyBorderIndex)
    $headerXf.SetAttribute("xfId", "0")
    $headerXf.SetAttribute("applyFont", "1")
    $headerXf.SetAttribute("applyFill", "1")
    $headerXf.SetAttribute("applyBorder", "1")
    $headerXf.SetAttribute("applyAlignment", "1")
    $headerAlignment = $document.CreateElement("alignment", $spreadsheetNamespace)
    $headerAlignment.SetAttribute("horizontal", "center")
    $headerAlignment.SetAttribute("vertical", "center")
    $headerAlignment.SetAttribute("wrapText", "1")
    [void]$headerXf.AppendChild($headerAlignment)
    [void]$cellXfs.AppendChild($headerXf)
    $headerStyleIndex = $cellXfs.ChildNodes.Count - 1

    $bodyXf = $document.CreateElement("xf", $spreadsheetNamespace)
    $bodyXf.SetAttribute("numFmtId", "0")
    $bodyXf.SetAttribute("fontId", "0")
    $bodyXf.SetAttribute("fillId", "0")
    $bodyXf.SetAttribute("borderId", [string]$bodyBorderIndex)
    $bodyXf.SetAttribute("xfId", "0")
    $bodyXf.SetAttribute("applyBorder", "1")
    $bodyXf.SetAttribute("applyAlignment", "1")
    $bodyAlignment = $document.CreateElement("alignment", $spreadsheetNamespace)
    $bodyAlignment.SetAttribute("vertical", "top")
    $bodyAlignment.SetAttribute("wrapText", "1")
    [void]$bodyXf.AppendChild($bodyAlignment)
    [void]$cellXfs.AppendChild($bodyXf)
    $bodyStyleIndex = $cellXfs.ChildNodes.Count - 1

    $alternateXf = $document.CreateElement("xf", $spreadsheetNamespace)
    $alternateXf.SetAttribute("numFmtId", "0")
    $alternateXf.SetAttribute("fontId", "0")
    $alternateXf.SetAttribute("fillId", [string]$alternateFillIndex)
    $alternateXf.SetAttribute("borderId", [string]$bodyBorderIndex)
    $alternateXf.SetAttribute("xfId", "0")
    $alternateXf.SetAttribute("applyFill", "1")
    $alternateXf.SetAttribute("applyBorder", "1")
    $alternateXf.SetAttribute("applyAlignment", "1")
    $alternateAlignment = $document.CreateElement("alignment", $spreadsheetNamespace)
    $alternateAlignment.SetAttribute("vertical", "top")
    $alternateAlignment.SetAttribute("wrapText", "1")
    [void]$alternateXf.AppendChild($alternateAlignment)
    [void]$cellXfs.AppendChild($alternateXf)
    $alternateStyleIndex = $cellXfs.ChildNodes.Count - 1

    $conditionStyles = @{}
    foreach ($conditionStyle in @(
        [pscustomobject]@{ Value = "Baik"; Fill = "FFE7F4EA"; Font = "FF23613B" },
        [pscustomobject]@{ Value = "Perlu Perbaikan"; Fill = "FFFFF2D8"; Font = "FF8B5C00" },
        [pscustomobject]@{ Value = "Rusak"; Fill = "FFFCE8E6"; Font = "FF9C2F2F" },
        [pscustomobject]@{ Value = "Belum diisi"; Fill = "FFF0F2F5"; Font = "FF586576" }
    )) {
        $conditionFont = $document.CreateElement("font", $spreadsheetNamespace)
        $conditionFontSize = $document.CreateElement("sz", $spreadsheetNamespace)
        $conditionFontSize.SetAttribute("val", "10")
        [void]$conditionFont.AppendChild($conditionFontSize)
        [void]$conditionFont.AppendChild($document.CreateElement("b", $spreadsheetNamespace))
        $conditionFontColor = $document.CreateElement("color", $spreadsheetNamespace)
        $conditionFontColor.SetAttribute("rgb", $conditionStyle.Font)
        [void]$conditionFont.AppendChild($conditionFontColor)
        $conditionFontName = $document.CreateElement("name", $spreadsheetNamespace)
        $conditionFontName.SetAttribute("val", "Calibri")
        [void]$conditionFont.AppendChild($conditionFontName)
        [void]$fonts.AppendChild($conditionFont)
        $conditionFontIndex = $fonts.ChildNodes.Count - 1

        $conditionFill = $document.CreateElement("fill", $spreadsheetNamespace)
        $conditionPattern = $document.CreateElement("patternFill", $spreadsheetNamespace)
        $conditionPattern.SetAttribute("patternType", "solid")
        $conditionForeground = $document.CreateElement("fgColor", $spreadsheetNamespace)
        $conditionForeground.SetAttribute("rgb", $conditionStyle.Fill)
        [void]$conditionPattern.AppendChild($conditionForeground)
        [void]$conditionFill.AppendChild($conditionPattern)
        [void]$fills.AppendChild($conditionFill)
        $conditionFillIndex = $fills.ChildNodes.Count - 1

        $conditionXf = $document.CreateElement("xf", $spreadsheetNamespace)
        $conditionXf.SetAttribute("numFmtId", "0")
        $conditionXf.SetAttribute("fontId", [string]$conditionFontIndex)
        $conditionXf.SetAttribute("fillId", [string]$conditionFillIndex)
        $conditionXf.SetAttribute("borderId", [string]$bodyBorderIndex)
        $conditionXf.SetAttribute("xfId", "0")
        $conditionXf.SetAttribute("applyFont", "1")
        $conditionXf.SetAttribute("applyFill", "1")
        $conditionXf.SetAttribute("applyBorder", "1")
        $conditionXf.SetAttribute("applyAlignment", "1")
        $conditionAlignment = $document.CreateElement("alignment", $spreadsheetNamespace)
        $conditionAlignment.SetAttribute("horizontal", "center")
        $conditionAlignment.SetAttribute("vertical", "center")
        $conditionAlignment.SetAttribute("wrapText", "1")
        [void]$conditionXf.AppendChild($conditionAlignment)
        [void]$cellXfs.AppendChild($conditionXf)
        $conditionStyles[$conditionStyle.Value] = $cellXfs.ChildNodes.Count - 1
    }

    $fonts.SetAttribute("count", [string]$fonts.ChildNodes.Count)
    $fills.SetAttribute("count", [string]$fills.ChildNodes.Count)
    $borders.SetAttribute("count", [string]$borders.ChildNodes.Count)
    $cellXfs.SetAttribute("count", [string]$cellXfs.ChildNodes.Count)

    return [pscustomobject]@{
        Document = $document
        HeaderStyle = $headerStyleIndex
        BodyStyle = $bodyStyleIndex
        AlternateStyle = $alternateStyleIndex
        ConditionStyles = $conditionStyles
    }
}

function Write-WorkbookRecords {
    param([object[]]$Records)

    $sourceArchive = [System.IO.Compression.ZipFile]::OpenRead($workbookPath)
    $sheetDocument = New-Object System.Xml.XmlDocument
    $sheetDocument.PreserveWhitespace = $true
    try {
        $sheetEntry = $sourceArchive.GetEntry("xl/worksheets/sheet1.xml")
        if ($null -eq $sheetEntry) { throw "Sheet pertama tidak ditemukan di file Excel." }
        $reader = New-Object System.IO.StreamReader($sheetEntry.Open(), [System.Text.Encoding]::UTF8)
        try { $sheetDocument.LoadXml($reader.ReadToEnd()) }
        finally { $reader.Dispose() }
    } catch {
        $sourceArchive.Dispose()
        throw
    }

    $temporaryPath = Join-Path (Split-Path -Parent $workbookPath) (".inventaris-" + [guid]::NewGuid().ToString("N") + ".tmp")
    $targetArchive = $null
    try {
        $namespaceManager = New-Object System.Xml.XmlNamespaceManager($sheetDocument.NameTable)
        $namespaceManager.AddNamespace("x", $spreadsheetNamespace)
        $workbookStyles = Ensure-WorkbookStyles -Archive $sourceArchive
        $sheetData = $sheetDocument.SelectSingleNode("/x:worksheet/x:sheetData", $namespaceManager)
        if ($null -eq $sheetData) { throw "Bagian data sheet pertama tidak ditemukan." }
        while ($sheetData.HasChildNodes) { [void]$sheetData.RemoveChild($sheetData.FirstChild) }

        $headerRow = $sheetDocument.CreateElement("row", $spreadsheetNamespace)
        $headerRow.SetAttribute("r", "1")
        $headerRow.SetAttribute("ht", "38")
        $headerRow.SetAttribute("customHeight", "1")
        for ($columnIndex = 0; $columnIndex -lt $headers.Count; $columnIndex++) {
            Add-WorksheetCell -Document $sheetDocument -Row $headerRow -Reference ((Get-ColumnName -Index ($columnIndex + 1)) + "1") -Value $headers[$columnIndex] -StyleIndex $workbookStyles.HeaderStyle
        }
        [void]$sheetData.AppendChild($headerRow)

        $rowNumber = 2
        foreach ($record in @($Records)) {
            $printers = @($record.printers)
            $printerCount = $printers.Count
            $scanners = @($record.scanners)
            if ($scanners.Count -eq 0 -and -not [string]::IsNullOrWhiteSpace([string]$record.scannerModel)) {
                $scanners = @([pscustomobject]@{ model = $record.scannerModel; year = $record.scannerYear; condition = "Belum diisi" })
            }
            $scannerCount = $scanners.Count
            $values = New-Object System.Collections.Generic.List[string]
            [void]$values.Add([string]($rowNumber - 1))
            [void]$values.Add([string]$record.building)
            [void]$values.Add([string]$record.room)
            [void]$values.Add([string]$record.pcModel)
            [void]$values.Add((Format-OptionalYear -Value $record.pcYear))
            [void]$values.Add([string]$record.pcSpecification)
            [void]$values.Add([string]$record.monitorModel)
            [void]$values.Add((Format-OptionalYear -Value $record.monitorYear))
            [void]$values.Add($(if ($printerCount -gt 0) { "Ya" } else { "Tidak" }))
            [void]$values.Add([string]$printerCount)
            for ($printerIndex = 0; $printerIndex -lt 5; $printerIndex++) {
                if ($printerIndex -lt $printerCount) {
                    [void]$values.Add([string]$printers[$printerIndex].model)
                    [void]$values.Add((Format-OptionalYear -Value $printers[$printerIndex].year))
                } else {
                    [void]$values.Add("")
                    [void]$values.Add("")
                }
            }
            [void]$values.Add($(if ($scannerCount -gt 0) { "Ya" } else { "Tidak" }))
            [void]$values.Add([string]$scannerCount)
            for ($scannerIndex = 0; $scannerIndex -lt 5; $scannerIndex++) {
                if ($scannerIndex -lt $scannerCount) {
                    [void]$values.Add([string]$scanners[$scannerIndex].model)
                    [void]$values.Add((Format-OptionalYear -Value $scanners[$scannerIndex].year))
                } else {
                    [void]$values.Add("")
                    [void]$values.Add("")
                }
            }
            [void]$values.Add([string]$record.condition)
            [void]$values.Add([string]$record.notes)
            [void]$values.Add([string]$record.id)
            for ($printerIndex = 0; $printerIndex -lt 5; $printerIndex++) {
                $peripheralCondition = if ($printerIndex -lt $printerCount -and
                    -not [string]::IsNullOrWhiteSpace([string]$printers[$printerIndex].condition)) {
                    [string]$printers[$printerIndex].condition
                } else {
                    "Belum diisi"
                }
                [void]$values.Add($peripheralCondition)
            }
            for ($scannerIndex = 0; $scannerIndex -lt 5; $scannerIndex++) {
                $peripheralCondition = if ($scannerIndex -lt $scannerCount -and
                    -not [string]::IsNullOrWhiteSpace([string]$scanners[$scannerIndex].condition)) {
                    [string]$scanners[$scannerIndex].condition
                } else {
                    "Belum diisi"
                }
                [void]$values.Add($peripheralCondition)
            }

            $row = $sheetDocument.CreateElement("row", $spreadsheetNamespace)
            $row.SetAttribute("r", [string]$rowNumber)
            $row.SetAttribute("ht", "42")
            $row.SetAttribute("customHeight", "1")
            for ($columnIndex = 0; $columnIndex -lt $values.Count; $columnIndex++) {
                $numeric = $columnIndex -in @(0, 4, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31)
                $styleIndex = if (($rowNumber - 2) % 2 -eq 1) { $workbookStyles.AlternateStyle } else { $workbookStyles.BodyStyle }
                if ($columnIndex -eq 32 -or ($columnIndex -ge 35 -and $columnIndex -le 44)) {
                    $conditionValue = [string]$values[$columnIndex]
                    if ($workbookStyles.ConditionStyles.ContainsKey($conditionValue)) {
                        $styleIndex = $workbookStyles.ConditionStyles[$conditionValue]
                    }
                }
                Add-WorksheetCell -Document $sheetDocument -Row $row -Reference ((Get-ColumnName -Index ($columnIndex + 1)) + $rowNumber) -Value $values[$columnIndex] -Numeric $numeric -StyleIndex $styleIndex
            }
            [void]$sheetData.AppendChild($row)
            $rowNumber++
        }

        $dimension = $sheetDocument.SelectSingleNode("/x:worksheet/x:dimension", $namespaceManager)
        $lastColumn = Get-ColumnName -Index $headers.Count
        if ($null -ne $dimension) { $dimension.SetAttribute("ref", "A1:$lastColumn" + ($rowNumber - 1)) }
        $columns = $sheetDocument.SelectSingleNode("/x:worksheet/x:cols", $namespaceManager)
        if ($null -eq $columns) {
            $columns = $sheetDocument.CreateElement("cols", $spreadsheetNamespace)
            [void]$sheetData.ParentNode.InsertBefore($columns, $sheetData)
        }
        while ($columns.HasChildNodes) { [void]$columns.RemoveChild($columns.FirstChild) }
        $columnWidths = @(
            8, 20, 22, 18, 13, 38, 18, 13, 12, 12,
            18, 13, 18, 13, 18, 13, 18, 13, 18, 13,
            12, 12, 18, 13, 18, 13, 18, 13, 18, 13,
            18, 13, 18, 30, 10,
            20, 20, 20, 20, 20, 20, 20, 20, 20, 20
        )
        for ($columnIndex = 0; $columnIndex -lt $columnWidths.Count; $columnIndex++) {
            $column = $sheetDocument.CreateElement("col", $spreadsheetNamespace)
            $column.SetAttribute("min", [string]($columnIndex + 1))
            $column.SetAttribute("max", [string]($columnIndex + 1))
            $column.SetAttribute("width", [string]$columnWidths[$columnIndex])
            $column.SetAttribute("customWidth", "1")
            if ($columnIndex -eq 34) { $column.SetAttribute("hidden", "1") }
            [void]$columns.AppendChild($column)
        }

        $sheetViews = $sheetDocument.SelectSingleNode("/x:worksheet/x:sheetViews", $namespaceManager)
        if ($null -eq $sheetViews) {
            $sheetViews = $sheetDocument.CreateElement("sheetViews", $spreadsheetNamespace)
            $sheetPr = $sheetDocument.SelectSingleNode("/x:worksheet/x:sheetPr", $namespaceManager)
            if ($null -ne $sheetPr) { [void]$sheetDocument.DocumentElement.InsertAfter($sheetViews, $sheetPr) }
            else { [void]$sheetDocument.DocumentElement.PrependChild($sheetViews) }
        }
        $sheetView = $sheetViews.SelectSingleNode("x:sheetView", $namespaceManager)
        if ($null -eq $sheetView) {
            $sheetView = $sheetDocument.CreateElement("sheetView", $spreadsheetNamespace)
            $sheetView.SetAttribute("workbookViewId", "0")
            [void]$sheetViews.AppendChild($sheetView)
        }
        foreach ($existingPane in @($sheetView.SelectNodes("x:pane", $namespaceManager))) { [void]$sheetView.RemoveChild($existingPane) }
        foreach ($existingSelection in @($sheetView.SelectNodes("x:selection", $namespaceManager))) { [void]$sheetView.RemoveChild($existingSelection) }
        $pane = $sheetDocument.CreateElement("pane", $spreadsheetNamespace)
        $pane.SetAttribute("ySplit", "1")
        $pane.SetAttribute("xSplit", "3")
        $pane.SetAttribute("topLeftCell", "D2")
        $pane.SetAttribute("activePane", "bottomRight")
        $pane.SetAttribute("state", "frozen")
        [void]$sheetView.InsertBefore($pane, $sheetView.FirstChild)
        $sheetView.SetAttribute("showGridLines", "0")
        $selection = $sheetDocument.CreateElement("selection", $spreadsheetNamespace)
        $selection.SetAttribute("pane", "bottomRight")
        $selection.SetAttribute("activeCell", "D2")
        $selection.SetAttribute("sqref", "D2")
        [void]$sheetView.AppendChild($selection)

        $existingFilter = $sheetDocument.SelectSingleNode("/x:worksheet/x:autoFilter", $namespaceManager)
        if ($null -ne $existingFilter) { [void]$sheetDocument.DocumentElement.RemoveChild($existingFilter) }
        $autoFilter = $sheetDocument.CreateElement("autoFilter", $spreadsheetNamespace)
        $autoFilter.SetAttribute("ref", "A1:$lastColumn" + ($rowNumber - 1))
        [void]$sheetDocument.DocumentElement.AppendChild($autoFilter)

        $sharedStringReferenceCount = $sheetDocument.SelectNodes("//x:c[@t='s']", $namespaceManager).Count
        foreach ($entry in $sourceArchive.Entries) {
            if ($entry.FullName -notmatch "^xl/worksheets/[^/]+\.xml$" -or $entry.FullName -eq "xl/worksheets/sheet1.xml") { continue }
            $otherSheetReader = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
            try {
                $otherSheet = New-Object System.Xml.XmlDocument
                $otherSheet.LoadXml($otherSheetReader.ReadToEnd())
            } finally {
                $otherSheetReader.Dispose()
            }
            $otherSheetNamespaces = New-Object System.Xml.XmlNamespaceManager($otherSheet.NameTable)
            $otherSheetNamespaces.AddNamespace("x", $spreadsheetNamespace)
            $sharedStringReferenceCount += $otherSheet.SelectNodes("//x:c[@t='s']", $otherSheetNamespaces).Count
        }

        $targetArchive = [System.IO.Compression.ZipFile]::Open($temporaryPath, [System.IO.Compression.ZipArchiveMode]::Create)
        foreach ($entry in $sourceArchive.Entries) {
            $targetEntry = $targetArchive.CreateEntry($entry.FullName)
            $targetEntry.LastWriteTime = $entry.LastWriteTime
            $output = $targetEntry.Open()
            try {
                if ($entry.FullName -eq "xl/worksheets/sheet1.xml") {
                    $settings = New-Object System.Xml.XmlWriterSettings
                    $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
                    $settings.Indent = $true
                    $settings.CloseOutput = $false
                    $writer = [System.Xml.XmlWriter]::Create($output, $settings)
                    try { $sheetDocument.Save($writer); $writer.Flush() }
                    finally { $writer.Dispose() }
                } elseif ($entry.FullName -eq "xl/styles.xml") {
                    $settings = New-Object System.Xml.XmlWriterSettings
                    $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
                    $settings.Indent = $true
                    $settings.CloseOutput = $false
                    $writer = [System.Xml.XmlWriter]::Create($output, $settings)
                    try { $workbookStyles.Document.Save($writer); $writer.Flush() }
                    finally { $writer.Dispose() }
                } elseif ($entry.FullName -eq "xl/sharedStrings.xml") {
                    $sharedStringsReader = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
                    try {
                        $sharedStringsDocument = New-Object System.Xml.XmlDocument
                        $sharedStringsDocument.LoadXml($sharedStringsReader.ReadToEnd())
                    } finally {
                        $sharedStringsReader.Dispose()
                    }
                    $sharedStringsDocument.DocumentElement.SetAttribute("count", [string]$sharedStringReferenceCount)
                    $settings = New-Object System.Xml.XmlWriterSettings
                    $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
                    $settings.Indent = $true
                    $settings.CloseOutput = $false
                    $writer = [System.Xml.XmlWriter]::Create($output, $settings)
                    try { $sharedStringsDocument.Save($writer); $writer.Flush() }
                    finally { $writer.Dispose() }
                } else {
                    $entryStream = $entry.Open()
                    try { $entryStream.CopyTo($output) }
                    finally { $entryStream.Dispose() }
                }
            } finally {
                $output.Dispose()
            }
        }
        $targetArchive.Dispose()
        $targetArchive = $null
        $sourceArchive.Dispose()
        $backupPath = $temporaryPath + ".bak"
        [System.IO.File]::Replace($temporaryPath, $workbookPath, $backupPath)
        Remove-Item -LiteralPath $backupPath -Force
    } finally {
        if ($null -ne $targetArchive) { $targetArchive.Dispose() }
        if ($null -ne $sourceArchive) { $sourceArchive.Dispose() }
        if (Test-Path -LiteralPath $temporaryPath) { Remove-Item -LiteralPath $temporaryPath -Force }
    }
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
    $building = ([string]$Payload.building).Trim()
    $room = ([string]$Payload.room).Trim()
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

function Get-FormattedExportWorkbookBytes {
    $exportPath = Join-Path $env:TEMP (".inventaris-export-" + [guid]::NewGuid().ToString("N") + ".xlsx")
    $archive = $null
    try {
        Copy-Item -LiteralPath $workbookPath -Destination $exportPath
        $archive = [System.IO.Compression.ZipFile]::Open($exportPath, [System.IO.Compression.ZipArchiveMode]::Update)

        $stylesEntry = $archive.GetEntry("xl/styles.xml")
        if ($null -eq $stylesEntry) { throw "Pengaturan gaya workbook tidak ditemukan." }
        $stylesReader = New-Object System.IO.StreamReader($stylesEntry.Open(), [System.Text.Encoding]::UTF8)
        try {
            $styles = New-Object System.Xml.XmlDocument
            $styles.LoadXml($stylesReader.ReadToEnd())
        } finally {
            $stylesReader.Dispose()
        }
        $styleNamespaces = New-Object System.Xml.XmlNamespaceManager($styles.NameTable)
        $styleNamespaces.AddNamespace("x", $spreadsheetNamespace)
        $fonts = $styles.SelectSingleNode("/x:styleSheet/x:fonts", $styleNamespaces)
        $fills = $styles.SelectSingleNode("/x:styleSheet/x:fills", $styleNamespaces)
        $cellXfs = $styles.SelectSingleNode("/x:styleSheet/x:cellXfs", $styleNamespaces)
        if ($null -eq $fonts -or $null -eq $fills -or $null -eq $cellXfs) {
            throw "Format gaya workbook tidak valid."
        }

        $titleFill = $styles.CreateElement("fill", $spreadsheetNamespace)
        $titlePattern = $styles.CreateElement("patternFill", $spreadsheetNamespace)
        $titlePattern.SetAttribute("patternType", "solid")
        $titleForeground = $styles.CreateElement("fgColor", $spreadsheetNamespace)
        $titleForeground.SetAttribute("rgb", "FF1F4E79")
        [void]$titlePattern.AppendChild($titleForeground)
        [void]$titleFill.AppendChild($titlePattern)
        [void]$fills.AppendChild($titleFill)
        $titleFillIndex = $fills.ChildNodes.Count - 1

        $titleFont = $styles.CreateElement("font", $spreadsheetNamespace)
        $titleSize = $styles.CreateElement("sz", $spreadsheetNamespace)
        $titleSize.SetAttribute("val", "16")
        [void]$titleFont.AppendChild($titleSize)
        [void]$titleFont.AppendChild($styles.CreateElement("b", $spreadsheetNamespace))
        $titleColor = $styles.CreateElement("color", $spreadsheetNamespace)
        $titleColor.SetAttribute("rgb", "FFFFFFFF")
        [void]$titleFont.AppendChild($titleColor)
        $titleFontName = $styles.CreateElement("name", $spreadsheetNamespace)
        $titleFontName.SetAttribute("val", "Calibri")
        [void]$titleFont.AppendChild($titleFontName)
        [void]$fonts.AppendChild($titleFont)
        $titleFontIndex = $fonts.ChildNodes.Count - 1

        $titleXf = $styles.CreateElement("xf", $spreadsheetNamespace)
        $titleXf.SetAttribute("numFmtId", "0")
        $titleXf.SetAttribute("fontId", [string]$titleFontIndex)
        $titleXf.SetAttribute("fillId", [string]$titleFillIndex)
        $titleXf.SetAttribute("borderId", "0")
        $titleXf.SetAttribute("xfId", "0")
        $titleXf.SetAttribute("applyFont", "1")
        $titleXf.SetAttribute("applyFill", "1")
        $titleXf.SetAttribute("applyAlignment", "1")
        $titleAlignment = $styles.CreateElement("alignment", $spreadsheetNamespace)
        $titleAlignment.SetAttribute("horizontal", "center")
        $titleAlignment.SetAttribute("vertical", "center")
        [void]$titleXf.AppendChild($titleAlignment)
        [void]$cellXfs.AppendChild($titleXf)
        $titleStyleIndex = $cellXfs.ChildNodes.Count - 1
        $fills.SetAttribute("count", [string]$fills.ChildNodes.Count)

        $subtitleFont = $styles.CreateElement("font", $spreadsheetNamespace)
        $subtitleSize = $styles.CreateElement("sz", $spreadsheetNamespace)
        $subtitleSize.SetAttribute("val", "10")
        [void]$subtitleFont.AppendChild($subtitleSize)
        $subtitleColor = $styles.CreateElement("color", $spreadsheetNamespace)
        $subtitleColor.SetAttribute("rgb", "FF44546A")
        [void]$subtitleFont.AppendChild($subtitleColor)
        $subtitleFontName = $styles.CreateElement("name", $spreadsheetNamespace)
        $subtitleFontName.SetAttribute("val", "Calibri")
        [void]$subtitleFont.AppendChild($subtitleFontName)
        [void]$fonts.AppendChild($subtitleFont)
        $subtitleFontIndex = $fonts.ChildNodes.Count - 1

        $subtitleFill = $styles.CreateElement("fill", $spreadsheetNamespace)
        $subtitlePattern = $styles.CreateElement("patternFill", $spreadsheetNamespace)
        $subtitlePattern.SetAttribute("patternType", "solid")
        $subtitleForeground = $styles.CreateElement("fgColor", $spreadsheetNamespace)
        $subtitleForeground.SetAttribute("rgb", "FFEAF1F8")
        [void]$subtitlePattern.AppendChild($subtitleForeground)
        [void]$subtitleFill.AppendChild($subtitlePattern)
        [void]$fills.AppendChild($subtitleFill)
        $subtitleFillIndex = $fills.ChildNodes.Count - 1

        $subtitleXf = $styles.CreateElement("xf", $spreadsheetNamespace)
        $subtitleXf.SetAttribute("numFmtId", "0")
        $subtitleXf.SetAttribute("fontId", [string]$subtitleFontIndex)
        $subtitleXf.SetAttribute("fillId", [string]$subtitleFillIndex)
        $subtitleXf.SetAttribute("borderId", "0")
        $subtitleXf.SetAttribute("xfId", "0")
        $subtitleXf.SetAttribute("applyFont", "1")
        $subtitleXf.SetAttribute("applyFill", "1")
        $subtitleXf.SetAttribute("applyAlignment", "1")
        $subtitleAlignment = $styles.CreateElement("alignment", $spreadsheetNamespace)
        $subtitleAlignment.SetAttribute("horizontal", "left")
        $subtitleAlignment.SetAttribute("vertical", "center")
        [void]$subtitleXf.AppendChild($subtitleAlignment)
        [void]$cellXfs.AppendChild($subtitleXf)
        $subtitleStyleIndex = $cellXfs.ChildNodes.Count - 1
        $fonts.SetAttribute("count", [string]$fonts.ChildNodes.Count)
        $fills.SetAttribute("count", [string]$fills.ChildNodes.Count)
        $cellXfs.SetAttribute("count", [string]$cellXfs.ChildNodes.Count)

        $sheetEntry = $archive.GetEntry("xl/worksheets/sheet1.xml")
        if ($null -eq $sheetEntry) { throw "Sheet pertama tidak ditemukan di file Excel." }
        $sheetReader = New-Object System.IO.StreamReader($sheetEntry.Open(), [System.Text.Encoding]::UTF8)
        try {
            $sheet = New-Object System.Xml.XmlDocument
            $sheet.PreserveWhitespace = $true
            $sheet.LoadXml($sheetReader.ReadToEnd())
        } finally {
            $sheetReader.Dispose()
        }
        $sheetNamespaces = New-Object System.Xml.XmlNamespaceManager($sheet.NameTable)
        $sheetNamespaces.AddNamespace("x", $spreadsheetNamespace)
        $sheetData = $sheet.SelectSingleNode("/x:worksheet/x:sheetData", $sheetNamespaces)
        $dimension = $sheet.SelectSingleNode("/x:worksheet/x:dimension", $sheetNamespaces)
        if ($null -eq $sheetData -or $null -eq $dimension) { throw "Struktur sheet pertama tidak valid." }

        $dimensionMatch = [regex]::Match($dimension.GetAttribute("ref"), "^A1:([A-Z]+)(\d+)$")
        if (-not $dimensionMatch.Success) { throw "Rentang data workbook tidak valid." }
        $lastColumn = $dimensionMatch.Groups[1].Value
        $lastRowNumber = [int]$dimensionMatch.Groups[2].Value + 2
        foreach ($row in @($sheetData.SelectNodes("x:row", $sheetNamespaces))) {
            $rowNumber = [int]$row.GetAttribute("r") + 2
            $row.SetAttribute("r", [string]$rowNumber)
            foreach ($cell in @($row.SelectNodes("x:c", $sheetNamespaces))) {
                $cellMatch = [regex]::Match($cell.GetAttribute("r"), "^([A-Z]+)(\d+)$")
                if (-not $cellMatch.Success) { throw "Referensi sel workbook tidak valid." }
                $cell.SetAttribute("r", $cellMatch.Groups[1].Value + [string]([int]$cellMatch.Groups[2].Value + 2))
            }
        }
        $dimension.SetAttribute("ref", "A1:$($lastColumn)$lastRowNumber")

        $autoFilter = $sheet.SelectSingleNode("/x:worksheet/x:autoFilter", $sheetNamespaces)
        if ($null -ne $autoFilter) { $autoFilter.SetAttribute("ref", "A3:$($lastColumn)$lastRowNumber") }

        $sheetViews = $sheet.SelectSingleNode("/x:worksheet/x:sheetViews", $sheetNamespaces)
        $sheetView = if ($null -ne $sheetViews) { $sheetViews.SelectSingleNode("x:sheetView", $sheetNamespaces) } else { $null }
        if ($null -eq $sheetView) { throw "Tampilan sheet pertama tidak ditemukan." }
        $pane = $sheetView.SelectSingleNode("x:pane", $sheetNamespaces)
        if ($null -eq $pane) {
            $pane = $sheet.CreateElement("pane", $spreadsheetNamespace)
            [void]$sheetView.PrependChild($pane)
        }
        $pane.SetAttribute("xSplit", "3")
        $pane.SetAttribute("ySplit", "3")
        $pane.SetAttribute("topLeftCell", "D4")
        $pane.SetAttribute("activePane", "bottomRight")
        $pane.SetAttribute("state", "frozen")
        foreach ($selection in @($sheetView.SelectNodes("x:selection", $sheetNamespaces))) { [void]$sheetView.RemoveChild($selection) }
        $selection = $sheet.CreateElement("selection", $spreadsheetNamespace)
        $selection.SetAttribute("pane", "bottomRight")
        $selection.SetAttribute("activeCell", "D4")
        $selection.SetAttribute("sqref", "D4")
        [void]$sheetView.AppendChild($selection)

        $mergeCells = $sheet.SelectSingleNode("/x:worksheet/x:mergeCells", $sheetNamespaces)
        if ($null -eq $mergeCells) {
            $mergeCells = $sheet.CreateElement("mergeCells", $spreadsheetNamespace)
            if ($null -ne $autoFilter) { [void]$sheet.DocumentElement.InsertAfter($mergeCells, $autoFilter) }
            else { [void]$sheet.DocumentElement.AppendChild($mergeCells) }
        } else {
            foreach ($mergeCell in @($mergeCells.SelectNodes("x:mergeCell", $sheetNamespaces))) {
                $mergeMatch = [regex]::Match($mergeCell.GetAttribute("ref"), "^([A-Z]+)(\d+):([A-Z]+)(\d+)$")
                if ($mergeMatch.Success) {
                    $mergeCell.SetAttribute("ref", $mergeMatch.Groups[1].Value + ([int]$mergeMatch.Groups[2].Value + 2) + ":" +
                        $mergeMatch.Groups[3].Value + ([int]$mergeMatch.Groups[4].Value + 2))
                }
            }
        }
        foreach ($reference in @("A1:$($lastColumn)1", "A2:$($lastColumn)2")) {
            $mergeCell = $sheet.CreateElement("mergeCell", $spreadsheetNamespace)
            $mergeCell.SetAttribute("ref", $reference)
            [void]$mergeCells.AppendChild($mergeCell)
        }
        $mergeCells.SetAttribute("count", [string]$mergeCells.SelectNodes("x:mergeCell", $sheetNamespaces).Count)

        $recordCount = [math]::Max(0, $sheetData.SelectNodes("x:row", $sheetNamespaces).Count - 1)
        $titleRow = $sheet.CreateElement("row", $spreadsheetNamespace)
        $titleRow.SetAttribute("r", "1")
        $titleRow.SetAttribute("ht", "34")
        $titleRow.SetAttribute("customHeight", "1")
        Add-WorksheetCell -Document $sheet -Row $titleRow -Reference "A1" -Value "LAPORAN INVENTARIS ASET TIM IT" -StyleIndex $titleStyleIndex

        $subtitleRow = $sheet.CreateElement("row", $spreadsheetNamespace)
        $subtitleRow.SetAttribute("r", "2")
        $subtitleRow.SetAttribute("ht", "26")
        $subtitleRow.SetAttribute("customHeight", "1")
        $subtitleText = "Tanggal ekspor: $(Get-Date -Format 'yyyy-MM-dd HH:mm') | Total data: $recordCount | Kondisi: hijau = Baik, kuning = Perlu Perbaikan, merah = Rusak, abu-abu = Belum diisi"
        Add-WorksheetCell -Document $sheet -Row $subtitleRow -Reference "A2" -Value $subtitleText -StyleIndex $subtitleStyleIndex
        if ($sheetData.HasChildNodes) {
            $firstRow = $sheetData.FirstChild
            [void]$sheetData.InsertBefore($subtitleRow, $firstRow)
            [void]$sheetData.InsertBefore($titleRow, $subtitleRow)
        } else {
            [void]$sheetData.AppendChild($titleRow)
            [void]$sheetData.AppendChild($subtitleRow)
        }

        $archive.GetEntry("xl/styles.xml").Delete()
        $archive.GetEntry("xl/worksheets/sheet1.xml").Delete()
        foreach ($entryData in @(
            [pscustomobject]@{ Name = "xl/styles.xml"; Document = $styles },
            [pscustomobject]@{ Name = "xl/worksheets/sheet1.xml"; Document = $sheet }
        )) {
            $entry = $archive.CreateEntry($entryData.Name, [System.IO.Compression.CompressionLevel]::Optimal)
            $output = $entry.Open()
            $settings = New-Object System.Xml.XmlWriterSettings
            $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
            $settings.Indent = $true
            $settings.CloseOutput = $false
            $writer = [System.Xml.XmlWriter]::Create($output, $settings)
            try { $entryData.Document.Save($writer); $writer.Flush() }
            finally { $writer.Dispose(); $output.Dispose() }
        }
        $archive.Dispose()
        $archive = $null
        $bytes = [System.IO.File]::ReadAllBytes($exportPath)
        return ,$bytes
    } finally {
        if ($null -ne $archive) { $archive.Dispose() }
        if (Test-Path -LiteralPath $exportPath) { Remove-Item -LiteralPath $exportPath -Force }
    }
}

$script:indexCache = $null
$script:itemsCache = $null
$script:specsCache = $null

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
    $stamp = [System.IO.File]::GetLastWriteTimeUtc($workbookPath).Ticks
    if ($null -ne $script:itemsCache -and $script:itemsCache.Stamp -eq $stamp) {
        return $script:itemsCache
    }
    $items = @(Get-WorkbookRecords)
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

function Test-WorkbookPresentationCurrent {
    $archive = [System.IO.Compression.ZipFile]::OpenRead($workbookPath)
    try {
        $sheetReader = New-Object System.IO.StreamReader($archive.GetEntry("xl/worksheets/sheet1.xml").Open(), [System.Text.Encoding]::UTF8)
        try {
            $sheet = New-Object System.Xml.XmlDocument
            $sheet.LoadXml($sheetReader.ReadToEnd())
        } finally {
            $sheetReader.Dispose()
        }

        $stylesReader = New-Object System.IO.StreamReader($archive.GetEntry("xl/styles.xml").Open(), [System.Text.Encoding]::UTF8)
        try {
            $styles = New-Object System.Xml.XmlDocument
            $styles.LoadXml($stylesReader.ReadToEnd())
        } finally {
            $stylesReader.Dispose()
        }

        $sheetNamespaces = New-Object System.Xml.XmlNamespaceManager($sheet.NameTable)
        $sheetNamespaces.AddNamespace("x", $spreadsheetNamespace)
        $styleNamespaces = New-Object System.Xml.XmlNamespaceManager($styles.NameTable)
        $styleNamespaces.AddNamespace("x", $spreadsheetNamespace)

        $headerRow = $sheet.SelectSingleNode("/x:worksheet/x:sheetData/x:row[@r='1']", $sheetNamespaces)
        if ($null -eq $headerRow -or $headerRow.SelectNodes("x:c", $sheetNamespaces).Count -ne $headers.Count) { return $false }

        $headerCell = $headerRow.SelectSingleNode("x:c[@r='A1']", $sheetNamespaces)
        $headerStyleIndex = 0
        if ($null -eq $headerCell -or -not [int]::TryParse($headerCell.GetAttribute("s"), [ref]$headerStyleIndex)) { return $false }
        $cellStyles = $styles.SelectNodes("/x:styleSheet/x:cellXfs/x:xf", $styleNamespaces)
        if ($headerStyleIndex -ge $cellStyles.Count) { return $false }
        $fillIndex = 0
        if (-not [int]::TryParse($cellStyles[$headerStyleIndex].GetAttribute("fillId"), [ref]$fillIndex)) { return $false }
        $fills = $styles.SelectNodes("/x:styleSheet/x:fills/x:fill", $styleNamespaces)
        if ($fillIndex -ge $fills.Count) { return $false }
        $headerColor = $fills[$fillIndex].SelectSingleNode("x:patternFill/x:fgColor", $styleNamespaces)
        if ($null -eq $headerColor -or $headerColor.GetAttribute("rgb") -ne "FF1F4E79") { return $false }

        $pane = $sheet.SelectSingleNode("/x:worksheet/x:sheetViews/x:sheetView/x:pane", $sheetNamespaces)
        if ($null -eq $pane -or $pane.GetAttribute("xSplit") -ne "3" -or
            $pane.GetAttribute("ySplit") -ne "1" -or $pane.GetAttribute("topLeftCell") -ne "D2") {
            return $false
        }
        foreach ($color in @("FFE7F4EA", "FFFFF2D8", "FFFCE8E6", "FFF0F2F5")) {
            if ($null -eq $styles.SelectSingleNode("//x:fill/x:patternFill/x:fgColor[@rgb='$color']", $styleNamespaces)) {
                return $false
            }
        }
        return $true
    } finally {
        $archive.Dispose()
    }
}

function Initialize-WorkbookPresentation {
    if (Test-WorkbookPresentationCurrent) { return }
    $records = @(Get-WorkbookRecords)
    Write-WorkbookRecords -Records $records
    Write-Host "Workbook diperbarui dengan format inventaris terbaru."
}

Initialize-InventoryConnection
try {
    Initialize-WorkbookPresentation
} catch {
    Write-Warning "Format otomatis workbook gagal. Tutup Excel jika file sedang terbuka, lalu mulai ulang server. $($_.Exception.Message)"
}

try {
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Any, $port)
    $listener.Start()
} catch {
    Write-Error "Tidak dapat menjalankan server pada port $port. Pastikan port tidak digunakan, lalu jalankan ulang start-inventaris.bat."
    exit 1
}

$url = "http://${serverIp}:$port/"
Write-Host "Aplikasi inventaris berjalan di $url"
Write-Host "Workbook: $workbookPath"
Write-Host "Server siap menerima koneksi dari jaringan. Jika klien lain tidak dapat terhubung, izinkan TCP $port pada Windows Firewall."
Write-Host "Tekan Ctrl+C untuk berhenti."
Start-Process -FilePath $url

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        $client.NoDelay = $true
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
            } elseif ($path -eq "/api/manual-book" -and $method -eq "GET") {
                $manualPath = Join-Path $root "client\MANUAL_BOOK_CLIENT.txt"
                if (-not (Test-Path -LiteralPath $manualPath -PathType Leaf)) {
                    Send-JsonResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Value @{ error = "Manual book tidak ditemukan." }
                } else {
                    $body = [System.IO.File]::ReadAllBytes($manualPath)
                    Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" -ContentType "text/plain; charset=utf-8" -Body $body
                }
            } elseif ($path -eq "/api/client-detector" -and $method -eq "GET") {
                $detectorPath = Join-Path $root "client\deteksi-pc.ps1"
                if (-not (Test-Path -LiteralPath $detectorPath -PathType Leaf)) {
                    Send-JsonResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Value @{ error = "File deteksi PC client tidak ditemukan." }
                } else {
                    $body = [System.IO.File]::ReadAllBytes($detectorPath)
                    Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" -ContentType "text/plain; charset=utf-8" -Body $body
                }
            } elseif ($path -eq "/api/client-download" -and $method -eq "GET") {
                $body = Get-ConfiguredClientArchiveBytes
                Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" `
                    -ContentType "application/zip" -Body $body `
                    -ContentDisposition 'attachment; filename="Inventaris-Client.zip"'
            } elseif ($path -eq "/api/specs" -and $method -eq "GET") {
                if ($remoteAddress.ToString() -ne $serverIp -and -not [System.Net.IPAddress]::IsLoopback($remoteAddress)) {
                    Send-JsonResponse -Stream $stream -StatusCode 403 -StatusText "Forbidden" -Value @{ error = "Browser tidak dapat membaca spesifikasi PC klien dari jarak jauh. Isi model dan spesifikasi PC secara manual." }
                } else {
                    $nowTicks = [DateTime]::UtcNow.Ticks
                    if ($null -ne $script:specsCache -and ($nowTicks - $script:specsCache.Ticks) -lt ([TimeSpan]::FromSeconds(60).Ticks)) {
                        Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $script:specsCache.Value
                    } else {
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
                    $monitorLabelList = New-Object System.Collections.Generic.List[string]
                    try {
                        $basicParamsByInstance = @{}
                        foreach ($param in @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams -ErrorAction SilentlyContinue)) {
                            if ($param -and $param.InstanceName) { $basicParamsByInstance[$param.InstanceName] = $param }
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
                            if ($label) { $monitorLabelList.Add($label) }
                        }
                    } catch {}
                    if ($monitorLabelList.Count -eq 0) {
                        try {
                            foreach ($pnp in @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='Monitor' AND Status='OK'" -ErrorAction SilentlyContinue)) {
                                if (-not $pnp.PNPDeviceID) { continue }
                                $regPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($pnp.PNPDeviceID)\Device Parameters"
                                $edidProp = Get-ItemProperty -LiteralPath $regPath -Name "EDID" -ErrorAction SilentlyContinue
                                $parsed = if ($edidProp -and $edidProp.EDID) { ConvertFrom-MonitorEdidBytes -Edid ([byte[]]$edidProp.EDID) } else { $null }
                                if ($null -ne $parsed) {
                                    $fallbackName = if ($parsed.Name) { $parsed.Name } elseif ($pnp.Name -and $pnp.Name -notmatch "Generic") { $pnp.Name } else { "" }
                                    $label = Format-MonitorLabel -Manufacturer $parsed.Manufacturer -Name $fallbackName -Inches $parsed.Inches
                                    if ($label) { $monitorLabelList.Add($label) }
                                } elseif ($pnp.Name -and $pnp.Name -notmatch "Generic") {
                                    $monitorLabelList.Add($pnp.Name.Trim())
                                }
                            }
                        } catch {}
                    }
                    $monitorModel = ($monitorLabelList | Select-Object -Unique) -join "; "
                    if ([string]::IsNullOrWhiteSpace($monitorModel)) {
                        try {
                            $monitorModel = @(
                                Get-CimInstance -ClassName Win32_DesktopMonitor -ErrorAction SilentlyContinue |
                                    Where-Object { -not [string]::IsNullOrWhiteSpace($_.Name) -and $_.Name -notmatch "Generic" } |
                                    ForEach-Object { $_.Name.Trim() } |
                                    Select-Object -Unique
                            ) -join "; "
                        } catch {}
                    }
                    if ($monitorModel.Length -gt 120) {
                        $monitorModel = $monitorModel.Substring(0, 120).Trim()
                    }
                    $specsValue = @{
                        machineName = $computer.Name
                        model = $model.Trim()
                        ram = $ram
                        hardDisk = $disk
                        processor = $processor
                        monitorModel = $monitorModel
                    }
                    $script:specsCache = [pscustomobject]@{ Ticks = [DateTime]::UtcNow.Ticks; Value = $specsValue }
                    Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value $specsValue
                    }
                }
            } elseif ($path -eq "/api/export" -and $method -eq "GET") {
                $body = Get-FormattedExportWorkbookBytes
                $fileName = "inventaris-" + (Get-Date -Format "yyyy-MM-dd") + ".xlsx"
                Send-HttpResponse -Stream $stream -StatusCode 200 -StatusText "OK" `
                    -ContentType "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" `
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

                $items = @(Get-WorkbookRecords)
                $found = $false
                for ($index = 0; $index -lt $items.Count; $index++) {
                    if ($items[$index].id -eq $record.id) {
                        $items[$index] = $record
                        $found = $true
                        break
                    }
                }
                if (-not $found) { $items = @($items) + @($record) }
                Write-WorkbookRecords -Records $items
                $script:itemsCache = $null
                $items = @(Get-WorkbookRecords)
                Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{ items = $items }
            } elseif ($path.StartsWith("/api/items/") -and $method -eq "DELETE") {
                $id = [uri]::UnescapeDataString($path.Substring("/api/items/".Length))
                $items = @(Get-WorkbookRecords)
                $remaining = @($items | Where-Object { $_.id -ne $id })
                if ($remaining.Count -eq $items.Count) {
                    Send-JsonResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Value @{ error = "Data tidak ditemukan di workbook." }
                    continue
                }
                Write-WorkbookRecords -Records $remaining
                $script:itemsCache = $null
                $remaining = @(Get-WorkbookRecords)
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
                $message = "Gagal memproses data inventaris. Periksa file Excel, lalu tutup workbook jika sedang terbuka."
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
