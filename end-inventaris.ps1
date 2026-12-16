$ErrorActionPreference = "Stop"

$activeServerFile = Join-Path $env:TEMP "inventaris-server-active.txt"
$startupErrorLog = Join-Path $env:TEMP "inventaris-server-error.log"

# Port dibaca dari file penanda (server bisa pindah ke port cadangan). Default 8765.
$port = 8765
try {
    if (Test-Path -LiteralPath $activeServerFile -PathType Leaf) {
        $recorded = 0
        if ([int]::TryParse(([System.IO.File]::ReadAllText($activeServerFile)).Trim(), [ref]$recorded) -and $recorded -gt 0) {
            $port = $recorded
        }
    }
} catch {}

function Get-ServerProcessIds {
    param([int]$ListenPort)

    $found = New-Object "System.Collections.Generic.HashSet[int]"
    $filter = "Name='powershell.exe' OR Name='pwsh.exe'"

    # 1. Cari lewat CIM / WMI (hanya proses PowerShell, jadi ringan).
    foreach ($provider in @("Get-CimInstance", "Get-WmiObject")) {
        if (-not (Get-Command $provider -ErrorAction SilentlyContinue)) { continue }
        try {
            if ($provider -eq "Get-CimInstance") {
                $procs = Get-CimInstance -ClassName Win32_Process -Filter $filter -ErrorAction Stop
            } else {
                $procs = Get-WmiObject -Class Win32_Process -Filter $filter -ErrorAction Stop
            }
            foreach ($p in $procs) {
                if ($p.CommandLine -like "*server.ps1*") { [void]$found.Add([int]$p.ProcessId) }
            }
            break
        } catch {}
    }

    # 2. Cadangan: cari proses yang lagi listen di port server.
    if ($found.Count -eq 0) {
        try {
            foreach ($line in (& netstat.exe -ano -p tcp 2>$null)) {
                if ($line -match "^\s*TCP\s+\S+:$ListenPort\s+\S+\s+LISTENING\s+(\d+)\s*$") {
                    $pidVal = [int]$Matches[1]
                    $proc = Get-Process -Id $pidVal -ErrorAction SilentlyContinue
                    if ($null -ne $proc -and ($proc.ProcessName -eq "powershell" -or $proc.ProcessName -eq "pwsh")) {
                        [void]$found.Add($pidVal)
                    }
                }
            }
        } catch {}
    }
    return $found
}

$stopped = New-Object "System.Collections.Generic.List[string]"
foreach ($pidItem in (Get-ServerProcessIds -ListenPort $port)) {
    if ($pidItem -eq $PID) { continue }
    try {
        Stop-Process -Id $pidItem -Force -ErrorAction Stop
        [void]$stopped.Add([string]$pidItem)
    } catch {
        Write-Warning ("Waduh, proses $pidItem bandel nih, gagal dimatiin: " + $_.Exception.Message)
    }
}

foreach ($leftover in @($startupErrorLog, $activeServerFile)) {
    if (Test-Path -LiteralPath $leftover -PathType Leaf) {
        Remove-Item -LiteralPath $leftover -Force -ErrorAction SilentlyContinue
    }
}

if ($stopped.Count -gt 0) {
    Write-Host ("Oke fix, server inventaris udah dimatiin ya (PID: " + ($stopped -join ", ") + "). Istirahat dulu~ see you soon!")
} else {
    Write-Host "Eh, server inventarisnya lagi nggak nyala kok. Aman, nggak ada yang perlu dimatiin~"
}
