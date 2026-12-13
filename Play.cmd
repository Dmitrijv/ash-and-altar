@echo off
setlocal
set "PSModulePath="
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\godot-setup.ps1" -Mode Play
if errorlevel 1 (
    pause
    exit /b 1
)
