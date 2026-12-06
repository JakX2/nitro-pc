@echo off
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0launcher\nitro_launcher.ps1" %*
if errorlevel 1 pause
