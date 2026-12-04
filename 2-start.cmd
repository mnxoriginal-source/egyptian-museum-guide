@echo off
rem Starts the API, an Android emulator and the app. See START_HERE.md
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run\start.ps1" %*
