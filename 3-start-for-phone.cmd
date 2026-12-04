@echo off
rem Starts the API so phones on the same Wi-Fi can use the app. See START_HERE.md
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run\start.ps1" -Phone
pause
