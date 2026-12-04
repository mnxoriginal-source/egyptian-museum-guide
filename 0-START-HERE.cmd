@echo off
rem One click: installs what is missing, sets everything up the first time, and starts the API for the phone.
rem Safe to run every time. Instructions: README-AR.txt
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run\auto.ps1"
pause
