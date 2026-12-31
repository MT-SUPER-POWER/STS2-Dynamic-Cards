@echo off
cd /d "%~dp0"
node scripts/preview.mjs guilty
if errorlevel 1 pause
