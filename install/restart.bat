@echo off
setlocal enabledelayedexpansion

rem ============================================
rem  OneHand restart helper
rem  Use when OneHand is not running, or after editing config.
rem  Note: kills ALL AutoHotkey64 processes (other AHK scripts too).
rem ============================================

set "SCRIPT=%USERPROFILE%\Scripts\OneHand.ahk"
set "AHK="

rem --- probe common AutoHotkey v2 install locations ---
if exist "%LOCALAPPDATA%\Programs\AutoHotkey\v2\AutoHotkey64.exe" set "AHK=%LOCALAPPDATA%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
if not defined AHK if exist "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe" set "AHK=%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
if not defined AHK if exist "%ProgramFiles(x86)%\AutoHotkey\v2\AutoHotkey64.exe" set "AHK=%ProgramFiles(x86)%\AutoHotkey\v2\AutoHotkey64.exe"
if not defined AHK if exist "%USERPROFILE%\scoop\shims\AutoHotkey64.exe" set "AHK=%USERPROFILE%\scoop\shims\AutoHotkey64.exe"
if not defined AHK for /f "delims=" %%i in ('where AutoHotkey64.exe 2^>nul') do if not defined AHK set "AHK=%%i"

if not defined AHK (
    echo [ERROR] AutoHotkey v2 not found.
    echo Install it first:  winget install AutoHotkey.AutoHotkey
    echo Or download from https://www.autohotkey.com/
    echo.
    pause
    exit /b 1
)

if not exist "%SCRIPT%" (
    echo [ERROR] Script not found: %SCRIPT%
    echo Run install\setup-startup.bat first.
    echo.
    pause
    exit /b 1
)

echo Stopping existing AutoHotkey processes...
taskkill /IM AutoHotkey64.exe /F >nul 2>&1

echo Starting OneHand...
start "" "%AHK%" "%SCRIPT%"
timeout /t 2 >nul

tasklist /FI "IMAGENAME eq AutoHotkey64.exe" | find /I "AutoHotkey64.exe" >nul
if errorlevel 1 (
    echo [FAILED] OneHand did not start.
    echo Look for an AutoHotkey error dialog on screen.
    echo.
    pause
    exit /b 1
)
echo [OK] OneHand is running. Look for the tray icon.
timeout /t 2 >nul
exit /b 0
