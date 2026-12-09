@echo off
setlocal
title Inventaris Aset IT - Versi Web

REM Versi web: membuka aplikasi melalui browser dan mengirim data ke server Excel.
set "SERVER_URL=http://192.168.20.29:8765"
set "DETECTOR_URL=%SERVER_URL%/api/client-detector"

REM Jalankan detektor PC lokal agar model dan spesifikasi dapat dibaca di browser.
start "" /b powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "Invoke-WebRequest -UseBasicParsing -Uri '%DETECTOR_URL%' -TimeoutSec 10 | Select-Object -ExpandProperty Content | Invoke-Expression"

REM Pasang auto-start untuk versi web ini saat Windows login.
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command ^
 "$bat='%~f0';" ^
 "$runKey='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run';" ^
 "New-Item -Path $runKey -Force -ErrorAction SilentlyContinue | Out-Null;" ^
 " $command='cmd.exe /c start \"\" /min \"{0}\"' -f $bat;" ^
 "Set-ItemProperty -Path $runKey -Name 'InventarisWebClient' -Value $command"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Sleep -Seconds 2"
start "" "%SERVER_URL%/"
endlocal
