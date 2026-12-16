@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0end-inventaris.ps1"
echo.
echo Tekan tombol apa aja buat nutup jendela ini ya, santuy aja~
pause >nul
endlocal
