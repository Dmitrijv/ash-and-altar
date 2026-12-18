@echo off
setlocal
set "SEED=471064"

set "PSModulePath="
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\godot-setup.ps1" -Mode Play -Seed "%SEED%"
if errorlevel 1 (
    pause
    exit /b 1
)
