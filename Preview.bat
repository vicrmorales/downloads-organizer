@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0src\Start-DownloadsOrganizer.ps1" -Preview %*
pause
