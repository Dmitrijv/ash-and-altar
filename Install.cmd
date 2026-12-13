@echo off
setlocal
set "PSModulePath="
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\godot-setup.ps1" -Mode Install
if errorlevel 1 (
    pause
    exit /b 1
)
echo Ready. Double-click Play.cmd to start the game.
pause
