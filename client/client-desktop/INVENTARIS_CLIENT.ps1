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
        $Monitors = Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue
        $MonitorNames = foreach ($Monitor in $Monitors) {
            $Manufacturer = (($Monitor.ManufacturerName | Where-Object { $_ -ne 0 }) |
                ForEach-Object { [char]$_ }) -join ""
            $Name = (($Monitor.UserFriendlyName | Where-Object { $_ -ne 0 }) |
                ForEach-Object { [char]$_ }) -join ""
            (($Manufacturer, $Name) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join " "
        }
        $DetectedMonitorModel = ($MonitorNames | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join "; "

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

$HardwareInfo = Get-DetectedPcInformation
$PcName = $HardwareInfo.PcName
$PcModel = $HardwareInfo.PcModel
$PcProcessor = $HardwareInfo.PcProcessor
$PcRam = $HardwareInfo.PcRam
$PcStorage = $HardwareInfo.PcStorage
$MonitorModel = $HardwareInfo.MonitorModel

$Form = New-Object System.Windows.Forms.Form
$Form.Text = "Inventaris Aset IT - $Hostname"
$WorkingArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$FormHeight = [math]::Min(900, [math]::Max(640, $WorkingArea.Height - 40))
$Form.Size = New-Object System.Drawing.Size(720, $FormHeight)
$Form.StartPosition = "CenterScreen"
$Form.FormBorderStyle = "FixedDialog"
$Form.MaximizeBox = $false
$Form.AutoScroll = $true
$Form.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$Form.BackColor = [System.Drawing.Color]::FromArgb(245, 247, 250)

$FontBold = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
$FontTitle = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)

$Header = New-Object System.Windows.Forms.Panel
$Header.Location = New-Object System.Drawing.Point(0, 0)
$Header.Size = New-Object System.Drawing.Size(700, 74)
$Header.BackColor = [System.Drawing.Color]::FromArgb(31, 78, 121)
$Form.Controls.Add($Header)

$Title = New-Object System.Windows.Forms.Label
$Title.Text = "FORM INVENTARIS ASET IT"
$Title.Location = New-Object System.Drawing.Point(20, 12)
$Title.Size = New-Object System.Drawing.Size(660, 30)
$Title.ForeColor = [System.Drawing.Color]::White
$Title.Font = $FontTitle
$Header.Controls.Add($Title)

$SubTitle = New-Object System.Windows.Forms.Label
$SubTitle.Text = "PC: $Hostname  |  Data disimpan ke Excel server"
$SubTitle.Location = New-Object System.Drawing.Point(22, 43)
$SubTitle.Size = New-Object System.Drawing.Size(480, 20)
$SubTitle.ForeColor = [System.Drawing.Color]::FromArgb(220, 235, 250)
$Header.Controls.Add($SubTitle)

$ServerStatus = New-Object System.Windows.Forms.Label
$ServerStatus.Text = "Server: belum dicek"
$ServerStatus.Location = New-Object System.Drawing.Point(510, 45)
$ServerStatus.Size = New-Object System.Drawing.Size(170, 20)
$ServerStatus.ForeColor = [System.Drawing.Color]::White
$Header.Controls.Add($ServerStatus)

function Add-Label($Text, $Y, $X = 20, $Width = 500, $Parent = $Form) {
    $Label = New-Object System.Windows.Forms.Label
    $Label.Text = $Text
    $Label.AutoSize = $false
    $Label.Location = New-Object System.Drawing.Point($X, $Y)
    $Label.Size = New-Object System.Drawing.Size($Width, 20)
    $Label.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
    $Label.Font = $FontBold
    $Parent.Controls.Add($Label)
}

function Add-TextBox($Y, $Text = "", $X = 20, $Width = 500, $Parent = $Form) {
    $Control = New-Object System.Windows.Forms.TextBox
    $Control.Location = New-Object System.Drawing.Point($X, $Y)
    $Control.Size = New-Object System.Drawing.Size($Width, 24)
    $Control.Text = $Text
    $Control.BorderStyle = "FixedSingle"
    $Control.Font = New-Object System.Drawing.Font("Segoe UI", 9)
    $Control.BackColor = [System.Drawing.Color]::White
    $Control.ForeColor = [System.Drawing.Color]::FromArgb(29, 42, 68)
    $Parent.Controls.Add($Control)
    return $Control
}

function New-PeripheralSection($Number, $Title, $Accent, $CardColor) {
    $Group = New-Object System.Windows.Forms.Panel
    $Group.Location = New-Object System.Drawing.Point(20, 0)
    $Group.Size = New-Object System.Drawing.Size(650, 82)
    $Group.BorderStyle = "FixedSingle"
    $Group.BackColor = [System.Drawing.Color]::White
    $Form.Controls.Add($Group)

    $AccentBar = New-Object System.Windows.Forms.Panel
    $AccentBar.Location = New-Object System.Drawing.Point(0, 0)
    $AccentBar.Size = New-Object System.Drawing.Size(5, 82)
    $AccentBar.BackColor = $Accent
    $Group.Controls.Add($AccentBar)

    $NumberBadge = New-Object System.Windows.Forms.Label
    $NumberBadge.Text = [string]$Number
    $NumberBadge.Location = New-Object System.Drawing.Point(14, 4)
    $NumberBadge.Size = New-Object System.Drawing.Size(24, 22)
    $NumberBadge.BackColor = $CardColor
    $NumberBadge.ForeColor = $Accent
    $NumberBadge.Font = $FontBold
    $NumberBadge.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $Group.Controls.Add($NumberBadge)

    $SectionTitle = New-Object System.Windows.Forms.Label
    $SectionTitle.Text = $Title
    $SectionTitle.Location = New-Object System.Drawing.Point(44, 5)
    $SectionTitle.Size = New-Object System.Drawing.Size(220, 20)
    $SectionTitle.ForeColor = $Accent
    $SectionTitle.Font = $FontBold
    $Group.Controls.Add($SectionTitle)

    $AvailableLabel = New-Object System.Windows.Forms.Label
    $AvailableLabel.Text = "Ada $($Title.ToLowerInvariant())?"
    $AvailableLabel.Location = New-Object System.Drawing.Point(14, 28)
    $AvailableLabel.Size = New-Object System.Drawing.Size(290, 18)
    $AvailableLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
    $Group.Controls.Add($AvailableLabel)

    $Available = New-Object System.Windows.Forms.ComboBox
    $Available.Location = New-Object System.Drawing.Point(14, 47)
    $Available.Size = New-Object System.Drawing.Size(290, 24)
    $Available.DropDownStyle = "DropDownList"
    $Available.FlatStyle = "Flat"
    $Available.BackColor = [System.Drawing.Color]::White
    $Available.Items.AddRange(@("Tidak", "Ya"))
    $Available.SelectedIndex = 0
    $Group.Controls.Add($Available)

    $CountLabel = New-Object System.Windows.Forms.Label
    $CountLabel.Text = "Jumlah $($Title.ToLowerInvariant())"
    $CountLabel.Location = New-Object System.Drawing.Point(320, 28)
    $CountLabel.Size = New-Object System.Drawing.Size(300, 18)
    $CountLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
    $CountLabel.Visible = $false
    $Group.Controls.Add($CountLabel)

    $CountSelect = New-Object System.Windows.Forms.ComboBox
    $CountSelect.Location = New-Object System.Drawing.Point(320, 47)
    $CountSelect.Size = New-Object System.Drawing.Size(300, 24)
    $CountSelect.DropDownStyle = "DropDownList"
    $CountSelect.FlatStyle = "Flat"
    $CountSelect.BackColor = [System.Drawing.Color]::White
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
        $RowPanel.Location = New-Object System.Drawing.Point(14, (78 + ($Index * 92)))
        $RowPanel.Size = New-Object System.Drawing.Size(620, 86)
        $RowPanel.BorderStyle = "FixedSingle"
        $RowPanel.BackColor = $CardColor
        $RowPanel.Visible = $false
        $Group.Controls.Add($RowPanel)

        $RowTitle = New-Object System.Windows.Forms.Label
        $RowTitle.Text = "$Title $($Index + 1)"
        $RowTitle.Location = New-Object System.Drawing.Point(10, 4)
        $RowTitle.Size = New-Object System.Drawing.Size(590, 18)
        $RowTitle.ForeColor = $Accent
        $RowTitle.Font = $FontBold
        $RowPanel.Controls.Add($RowTitle)

        $ModelLabel = New-Object System.Windows.Forms.Label
        $ModelLabel.Text = "Model"
        $ModelLabel.Location = New-Object System.Drawing.Point(10, 24)
        $ModelLabel.Size = New-Object System.Drawing.Size(250, 18)
        $ModelLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
        $RowPanel.Controls.Add($ModelLabel)

        $YearLabel = New-Object System.Windows.Forms.Label
        $YearLabel.Text = "Tahun inventaris"
        $YearLabel.Location = New-Object System.Drawing.Point(270, 24)
        $YearLabel.Size = New-Object System.Drawing.Size(100, 18)
        $YearLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
        $RowPanel.Controls.Add($YearLabel)

        $ConditionLabel = New-Object System.Windows.Forms.Label
        $ConditionLabel.Text = "Kondisi barang"
        $ConditionLabel.Location = New-Object System.Drawing.Point(380, 24)
        $ConditionLabel.Size = New-Object System.Drawing.Size(220, 18)
        $ConditionLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
        $RowPanel.Controls.Add($ConditionLabel)

        $Model = New-Object System.Windows.Forms.TextBox
        $Model.Location = New-Object System.Drawing.Point(10, 43)
        $Model.Size = New-Object System.Drawing.Size(250, 24)
        $Model.BorderStyle = "FixedSingle"
        $RowPanel.Controls.Add($Model)

        $Year = New-Object System.Windows.Forms.TextBox
        $Year.Location = New-Object System.Drawing.Point(270, 43)
        $Year.Size = New-Object System.Drawing.Size(100, 24)
        $Year.BorderStyle = "FixedSingle"
        $Year.Text = [string]$CurrentYear
        $RowPanel.Controls.Add($Year)

        $Condition = New-Object System.Windows.Forms.ComboBox
        $Condition.Location = New-Object System.Drawing.Point(380, 43)
        $Condition.Size = New-Object System.Drawing.Size(220, 24)
        $Condition.DropDownStyle = "DropDownList"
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
        AccentBar = $AccentBar
        Available = $Available
        CountLabel = $CountLabel
        CountSelect = $CountSelect
        Rows = $Rows
        Models = $Models
        Years = $Years
        Conditions = $Conditions
    }
}

$LocationSection = New-Object System.Windows.Forms.GroupBox
$LocationSection.Text = "1  Lokasi dan identitas PC"
$LocationSection.Location = New-Object System.Drawing.Point(20, 84)
$LocationSection.Size = New-Object System.Drawing.Size(650, 124)
$LocationSection.BackColor = [System.Drawing.Color]::White
$LocationSection.ForeColor = [System.Drawing.Color]::FromArgb(22, 139, 131)
$LocationSection.Font = $FontBold
$Form.Controls.Add($LocationSection)

$BuildingLabel = New-Object System.Windows.Forms.Label
$BuildingLabel.Text = "Lokasi gedung *"
$BuildingLabel.Location = New-Object System.Drawing.Point(14, 22)
$BuildingLabel.Size = New-Object System.Drawing.Size(190, 20)
$BuildingLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
$LocationSection.Controls.Add($BuildingLabel)

$InBuilding = New-Object System.Windows.Forms.ComboBox
$InBuilding.Location = New-Object System.Drawing.Point(14, 43)
$InBuilding.Size = New-Object System.Drawing.Size(190, 26)
$InBuilding.DropDownStyle = "DropDownList"
$InBuilding.FlatStyle = "Flat"
$InBuilding.Items.AddRange(@(
    "Pilih lokasi gedung", "Management", "Penunjang Medis", "Instalasi Farmasi",
    "Pendaftaran / Medrek", "Poliklinik", "Rawat Inap", "Unit Lainya"
))
$InBuilding.SelectedIndex = 0
$LocationSection.Controls.Add($InBuilding)

$RoomLabel = New-Object System.Windows.Forms.Label
$RoomLabel.Text = "Nama ruangan *"
$RoomLabel.Location = New-Object System.Drawing.Point(224, 22)
$RoomLabel.Size = New-Object System.Drawing.Size(190, 20)
$RoomLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
$LocationSection.Controls.Add($RoomLabel)

$InRoom = New-Object System.Windows.Forms.TextBox
$InRoom.Location = New-Object System.Drawing.Point(224, 43)
$InRoom.Size = New-Object System.Drawing.Size(190, 26)
$InRoom.BorderStyle = "FixedSingle"
$InRoom.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$LocationSection.Controls.Add($InRoom)

$PcNameLabel = New-Object System.Windows.Forms.Label
$PcNameLabel.Text = "Nama PC"
$PcNameLabel.Location = New-Object System.Drawing.Point(434, 22)
$PcNameLabel.Size = New-Object System.Drawing.Size(190, 20)
$PcNameLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
$LocationSection.Controls.Add($PcNameLabel)

$InPcName = New-Object System.Windows.Forms.TextBox
$InPcName.Location = New-Object System.Drawing.Point(434, 43)
$InPcName.Size = New-Object System.Drawing.Size(190, 26)
$InPcName.MaxLength = 100
$InPcName.Text = $PcName
$InPcName.BorderStyle = "FixedSingle"
$InPcName.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$LocationSection.Controls.Add($InPcName)

$PcSection = New-Object System.Windows.Forms.GroupBox
$PcSection.Text = "2  Spesifikasi PC"
$PcSection.Location = New-Object System.Drawing.Point(20, 220)
$PcSection.Size = New-Object System.Drawing.Size(650, 270)
$PcSection.BackColor = [System.Drawing.Color]::White
$PcSection.ForeColor = [System.Drawing.Color]::FromArgb(52, 120, 209)
$PcSection.Font = $FontBold
$Form.Controls.Add($PcSection)

Add-Label "Merk/model PC" 24 14 290 $PcSection
$InPcModel = Add-TextBox 46 $PcModel 14 290 $PcSection
$InPcModel.MaxLength = 120

Add-Label "Tahun inventaris" 24 320 300 $PcSection
$InPcYear = Add-TextBox 46 ([string]$CurrentYear) 320 300 $PcSection

Add-Label "Processor" 84 14 290 $PcSection
$InPcProcessor = Add-TextBox 106 $PcProcessor 14 290 $PcSection
$InPcProcessor.MaxLength = 150

Add-Label "RAM" 84 320 300 $PcSection
$InPcRam = Add-TextBox 106 $PcRam 320 300 $PcSection
$InPcRam.MaxLength = 40

Add-Label "Hardisk/SSD (Storage)" 144 14 606 $PcSection
$InPcStorage = Add-TextBox 166 $PcStorage 14 606 $PcSection
$InPcStorage.MaxLength = 150

$PcDetectionButton = New-Object System.Windows.Forms.Button
$PcDetectionButton.Text = "Deteksi PC"
$PcDetectionButton.Location = New-Object System.Drawing.Point(320, 216)
$PcDetectionButton.Size = New-Object System.Drawing.Size(170, 30)
$PcDetectionButton.FlatStyle = "Flat"
$PcDetectionButton.BackColor = [System.Drawing.Color]::FromArgb(234, 241, 251)
$PcDetectionButton.ForeColor = [System.Drawing.Color]::FromArgb(35, 79, 158)
$PcDetectionButton.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(182, 201, 232)
$PcSection.Controls.Add($PcDetectionButton)

$PcDetectionStatus = New-Object System.Windows.Forms.Label
$PcDetectionStatus.Text = if ($HardwareInfo.Success) { "PC terdeteksi" } else { "Belum terdeteksi" }
$PcDetectionStatus.Location = New-Object System.Drawing.Point(500, 220)
$PcDetectionStatus.Size = New-Object System.Drawing.Size(124, 24)
$PcDetectionStatus.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
$PcDetectionStatus.ForeColor = if ($HardwareInfo.Success) {
    [System.Drawing.Color]::FromArgb(34, 125, 74)
} else {
    [System.Drawing.Color]::FromArgb(180, 55, 55)
}
$PcSection.Controls.Add($PcDetectionStatus)

$ConditionLabel = New-Object System.Windows.Forms.Label
$ConditionLabel.Text = "Kondisi PC *"
$ConditionLabel.Location = New-Object System.Drawing.Point(14, 198)
$ConditionLabel.Size = New-Object System.Drawing.Size(290, 20)
$ConditionLabel.ForeColor = [System.Drawing.Color]::FromArgb(45, 55, 72)
$PcSection.Controls.Add($ConditionLabel)
$InCondition = New-Object System.Windows.Forms.ComboBox
$InCondition.Location = New-Object System.Drawing.Point(14, 220)
$InCondition.Size = New-Object System.Drawing.Size(290, 26)
$InCondition.DropDownStyle = "DropDownList"
$InCondition.FlatStyle = "Flat"
$InCondition.Items.AddRange(@("Baik", "Perlu Perbaikan", "Rusak"))
$InCondition.SelectedIndex = 0
$PcSection.Controls.Add($InCondition)

$MonitorSection = New-Object System.Windows.Forms.GroupBox
$MonitorSection.Text = "3  Monitor"
$MonitorSection.Location = New-Object System.Drawing.Point(20, 502)
$MonitorSection.Size = New-Object System.Drawing.Size(650, 92)
$MonitorSection.BackColor = [System.Drawing.Color]::White
$MonitorSection.ForeColor = [System.Drawing.Color]::FromArgb(116, 89, 189)
$MonitorSection.Font = $FontBold
$Form.Controls.Add($MonitorSection)

Add-Label "Model monitor" 22 14 290 $MonitorSection
$InMonitorModel = Add-TextBox 44 $MonitorModel 14 290 $MonitorSection

Add-Label "Tahun inventaris" 22 320 300 $MonitorSection
$InMonitorYear = Add-TextBox 44 ([string]$CurrentYear) 320 300 $MonitorSection

$PrinterSection = New-PeripheralSection 4 "Printer" ([System.Drawing.Color]::FromArgb(193, 122, 38)) ([System.Drawing.Color]::FromArgb(255, 244, 230))
$ScannerSection = New-PeripheralSection 5 "Scanner" ([System.Drawing.Color]::FromArgb(22, 129, 155)) ([System.Drawing.Color]::FromArgb(233, 246, 250))

$NotesLabel = New-Object System.Windows.Forms.Label
$NotesLabel.Text = "6  Catatan"
$NotesLabel.Location = New-Object System.Drawing.Point(20, 0)
$NotesLabel.Size = New-Object System.Drawing.Size(650, 20)
$NotesLabel.Font = $FontBold
$NotesLabel.ForeColor = [System.Drawing.Color]::FromArgb(191, 89, 97)
$Form.Controls.Add($NotesLabel)
$InNotes = Add-TextBox 0 "" 20 650
$InNotes.Multiline = $true
$InNotes.Height = 55

$CheckServerButton = New-Object System.Windows.Forms.Button
$CheckServerButton.Text = "Cek Server"
$CheckServerButton.Location = New-Object System.Drawing.Point(20, 0)
$CheckServerButton.Size = New-Object System.Drawing.Size(140, 38)
$CheckServerButton.FlatStyle = "Flat"
$CheckServerButton.BackColor = [System.Drawing.Color]::White
$CheckServerButton.ForeColor = [System.Drawing.Color]::FromArgb(35, 79, 158)
$CheckServerButton.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(182, 201, 232)
$Form.Controls.Add($CheckServerButton)

$SaveButton = New-Object System.Windows.Forms.Button
$SaveButton.Text = "SIMPAN KE EXCEL SERVER"
$SaveButton.Location = New-Object System.Drawing.Point(180, 0)
$SaveButton.Size = New-Object System.Drawing.Size(490, 42)
$SaveButton.Font = $FontBold
$SaveButton.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 215)
$SaveButton.ForeColor = [System.Drawing.Color]::White
$SaveButton.FlatStyle = "Flat"
$SaveButton.FlatAppearance.BorderSize = 0
$Form.Controls.Add($SaveButton)

$CreditPanel = New-Object System.Windows.Forms.Panel
$CreditPanel.Location = New-Object System.Drawing.Point(20, 0)
$CreditPanel.Size = New-Object System.Drawing.Size(650, 36)
$CreditPanel.BorderStyle = "FixedSingle"
$CreditPanel.BackColor = [System.Drawing.Color]::FromArgb(235, 246, 239)
$Form.Controls.Add($CreditPanel)

$CreditLabel = New-Object System.Windows.Forms.Label
$CreditLabel.Text = "From wild ideas to working solutions $([char]0x2014) crafted with $([char]0x2665) by IT TEAM $([char]0x00B7) 2026"
$CreditLabel.Dock = "Fill"
$CreditLabel.ForeColor = [System.Drawing.Color]::FromArgb(34, 91, 61)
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

        $Section.Group.Height = if ($VisibleRows -gt 0) { 84 + ($VisibleRows * 92) } else { 82 }
        $Section.AccentBar.Height = $Section.Group.Height
    }

    $PrinterSection.Group.Top = $MonitorSection.Bottom + 14
    $ScannerSection.Group.Top = $PrinterSection.Group.Top + $PrinterSection.Group.Height + 14
    $NotesLabel.Top = $ScannerSection.Group.Top + $ScannerSection.Group.Height + 18
    $InNotes.Top = $NotesLabel.Top + 21
    $CheckServerButton.Top = $InNotes.Top + 70
    $SaveButton.Top = $CheckServerButton.Top
    $CreditPanel.Top = $SaveButton.Top + 48
}

$PrinterSection.Available.Add_SelectedIndexChanged({ Update-FormLayout })
$PrinterSection.CountSelect.Add_SelectedIndexChanged({ Update-FormLayout })
$ScannerSection.Available.Add_SelectedIndexChanged({ Update-FormLayout })
$ScannerSection.CountSelect.Add_SelectedIndexChanged({ Update-FormLayout })
Update-FormLayout

$CheckServerButton.Add_Click({
    $CheckServerButton.Enabled = $false
    $ServerStatus.Text = "Server: memeriksa..."
    $ServerStatus.ForeColor = [System.Drawing.Color]::White
    try {
        $null = Invoke-RestMethod -Uri $ApiUrl -Method Get -TimeoutSec 5
        $ServerStatus.Text = "Server: terhubung"
        $ServerStatus.ForeColor = [System.Drawing.Color]::LightGreen
    } catch {
        $ServerStatus.Text = "Server: tidak terjangkau"
        $ServerStatus.ForeColor = [System.Drawing.Color]::Salmon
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
        [string]::IsNullOrWhiteSpace($InRoom.Text)) {
        [System.Windows.Forms.MessageBox]::Show(
            "Pilih lokasi gedung dan isi nama ruangan.",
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
        room = $InRoom.Text.Trim()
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
        $ServerStatus.Text = "Server: tersimpan"
        $ServerStatus.ForeColor = [System.Drawing.Color]::LightGreen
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

[void]$Form.ShowDialog()
