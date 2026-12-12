@echo off
cd /d "%~dp0"
node tools/server.js --open
if errorlevel 1 pause
