@echo off
title Autonomous AI Software Development System

:: cd /d "%~dp0"
cd C:\Users\gokul\Documents\projects\Autonomous AI Software Development System\autonomous_ai_software_development_system\dashboard

echo Starting Autonomous AI Software Development System...
echo.

if not exist "..\.venv\Scripts\python.exe" (
    echo ERROR: Python virtual environment not found.
    echo Expected: ..\.venv\Scripts\python.exe
    pause
    exit /b 1
)

..\.venv\Scripts\python.exe -m backend.app

echo.
echo Application stopped.
pause
