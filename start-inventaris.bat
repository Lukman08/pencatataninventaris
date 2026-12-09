@echo off
setlocal
REM Jalankan server tanpa menampilkan jendela PowerShell.
wscript.exe //b "%~dp0start-inventaris.vbs"
endlocal
