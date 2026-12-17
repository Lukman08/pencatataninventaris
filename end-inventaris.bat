@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0end-inventaris.ps1"
echo.
echo Tekan tombol apa saja untuk menutup jendela ini.
pause >nul
endlocal
