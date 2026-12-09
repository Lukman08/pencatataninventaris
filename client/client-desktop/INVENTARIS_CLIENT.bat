@echo off
setlocal
title Inventaris Aset IT

REM Buka aplikasi inventaris desktop lokal. Data dikirim ke server melalui API
REM dan server menyimpannya langsung ke file Excel yang dikonfigurasi.
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0INVENTARIS_CLIENT.ps1"

if errorlevel 1 (
    echo.
    echo Gagal membuka aplikasi inventaris.
    echo Pastikan server inventaris aktif dan Windows PowerShell tersedia.
    pause
)

endlocal
