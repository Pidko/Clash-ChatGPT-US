@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-ChatGPT-US.ps1" %*
echo.
pause
