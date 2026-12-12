$ErrorActionPreference = "Stop"

$port = 8765
$stopped = New-Object System.Collections.Generic.List[string]
$targetPids = New-Object "System.Collections.Generic.HashSet[int]"

try {
    $processes = Get-CimInstance -ClassName Win32_Process -ErrorAction Stop | Where-Object {
        ($_.Name -eq "powershell.exe" -or $_.Name -eq "pwsh.exe") -and
        $_.CommandLine -like "*server.ps1*"
    }
    foreach ($p in $processes) {
        [void]$targetPids.Add([int]$p.ProcessId)
    }
} catch {
    try {
        $processes = Get-WmiObject -Class Win32_Process -ErrorAction Stop | Where-Object {
            ($_.Name -eq "powershell.exe" -or $_.Name -eq "pwsh.exe") -and
            $_.CommandLine -like "*server.ps1*"
        }
        foreach ($p in $processes) {
            [void]$targetPids.Add([int]$p.ProcessId)
        }
    } catch {
        try {
            $netstatLines = & netstat.exe -ano -p tcp 2>$null
            foreach ($line in $netstatLines) {
                if ($line -match "^\s*TCP\s+\S+:$port\s+\S+\s+LISTENING\s+(\d+)\s*$") {
                    $pidVal = [int]$Matches[1]
                    $proc = Get-Process -Id $pidVal -ErrorAction SilentlyContinue
                    if ($null -ne $proc -and ($proc.ProcessName -eq "powershell" -or $proc.ProcessName -eq "pwsh")) {
                        [void]$targetPids.Add($pidVal)
                    }
                }
            }
        } catch {}
    }
}

foreach ($pidItem in $targetPids) {
    if ($pidItem -eq $PID) { continue }
    try {
        Stop-Process -Id $pidItem -Force -ErrorAction Stop
        $stopped.Add([string]$pidItem)
    } catch {
        Write-Warning ("Gagal menghentikan proses $($pidItem): $($_.Exception.Message)")
    }
}

$startupErrorLog = Join-Path $env:TEMP "inventaris-server-error.log"
if (Test-Path -LiteralPath $startupErrorLog -PathType Leaf) {
    Remove-Item -LiteralPath $startupErrorLog -Force -ErrorAction SilentlyContinue
}
$activeServerFile = Join-Path $env:TEMP "inventaris-server-active.txt"
if (Test-Path -LiteralPath $activeServerFile -PathType Leaf) {
    Remove-Item -LiteralPath $activeServerFile -Force -ErrorAction SilentlyContinue
}

if ($stopped.Count -gt 0) {
    Write-Host ("Server inventaris telah dihentikan (PID: " + ($stopped -join ", ") + ").")
} else {
    Write-Host "Server inventaris tidak sedang berjalan."
}
