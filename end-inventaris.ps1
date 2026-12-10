$ErrorActionPreference = "Stop"

$stopped = New-Object System.Collections.Generic.List[string]
$processes = Get-CimInstance -ClassName Win32_Process | Where-Object {
    $_.Name -eq "powershell.exe" -and
    (
        $_.CommandLine -like "*\server.ps1*" -or
        $_.CommandLine -like "*\deteksi-pc.ps1*" -or
        $_.CommandLine -like "*/api/client-detector*"
    )
}

foreach ($process in $processes) {
    try {
        Stop-Process -Id $process.ProcessId -Force -ErrorAction Stop
        $stopped.Add([string]$process.ProcessId)
    } catch {
        Write-Warning ("Gagal menghentikan proses $($process.ProcessId): $($_.Exception.Message)")
    }
}

if ($stopped.Count -gt 0) {
    Write-Host "Server dan detektor inventaris telah dihentikan."
} else {
    Write-Host "Server inventaris tidak sedang berjalan."
}
