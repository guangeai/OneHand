@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"

rem ---- log file for troubleshooting ----
set "LOG=%~dp0install-log.txt"
echo [bat] batch started at %DATE% %TIME% > "%LOG%"

echo ============================================
echo   OneHand installer
echo ============================================
echo.
echo   Log: %LOG%
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup-startup.ps1"
set "RC=%ERRORLEVEL%"

echo.
echo ---- finished, exit code = %RC% ----
if not "%RC%"=="0" (
    echo Something failed. Read the log file above.
    echo If this window closed by itself, open install-log.txt manually:
    echo   %LOG%
)
echo.
pause
