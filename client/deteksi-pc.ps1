$ErrorActionPreference = "Stop"
$port = 8766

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

$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $port)
$listener.Start()

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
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
                Send-Json -Stream $stream -StatusCode 200 -StatusText "OK" -Value @{
                    machineName = $computer.Name
                    model = $model.Trim()
                    ram = $ram
                    hardDisk = $disk
                    processor = $processor
                }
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
