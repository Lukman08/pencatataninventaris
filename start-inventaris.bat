@echo off
setlocal
REM Jalankan server secara senyap tanpa jendela terminal.
start "" wscript.exe //nologo "%~dp0start-inventaris.vbs"
endlocal
