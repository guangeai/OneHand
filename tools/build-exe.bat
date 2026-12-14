@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0.."

echo ============================================
echo   OneHand - build single-file exe
echo ============================================
echo.

set "COMPILER=tools\compiler\Ahk2Exe.exe"
set "SCRIPT=src\Hotkeys.v2.ahk"
set "OUTDIR=dist"
set "OUTNAME=OneHand-v1.3.0.exe"

if not exist "%SCRIPT%" (
  echo [ERROR] script not found: %SCRIPT%
  goto :fail
)

rem ---- compiler: download Ahk2Exe if missing ----
if not exist "%COMPILER%" (
  echo Compiler not found. Downloading Ahk2Exe ...
  if not exist "tools\compiler" mkdir "tools\compiler"
  curl -L --max-time 120 -o "tools\compiler\ahk2exe.zip" "https://github.com/AutoHotkey/Ahk2Exe/releases/download/Ahk2Exe1.1.37.02a2/Ahk2Exe1.1.37.02a2.zip"
  if errorlevel 1 (
    echo [ERROR] download failed. Get it manually:
    echo   https://github.com/AutoHotkey/Ahk2Exe/releases
    goto :fail
  )
  tar -xf "tools\compiler\ahk2exe.zip" -C "tools\compiler"
  del "tools\compiler\ahk2exe.zip"
)

if not exist "%COMPILER%" (
  echo [ERROR] compiler still missing after download.
  goto :fail
)

rem ---- base: AutoHotkey v2 runtime, used as the stub ----
set "BASE="
for %%P in (
  "%LOCALAPPDATA%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
  "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
  "%ProgramFiles(x86)%\AutoHotkey\v2\AutoHotkey64.exe"
) do (
  if not defined BASE if exist %%P set "BASE=%%~P"
)
if not defined BASE (
  for /f "delims=" %%I in ('where AutoHotkey64.exe 2^>nul') do (
    if not defined BASE set "BASE=%%I"
  )
)
if not defined BASE (
  echo [ERROR] AutoHotkey v2 not found. Install it first:
  echo   winget install AutoHotkey.AutoHotkey
  goto :fail
)

if not exist "%OUTDIR%" mkdir "%OUTDIR%"
if exist "%OUTDIR%\%OUTNAME%" del "%OUTDIR%\%OUTNAME%"

echo Compiler : %COMPILER%
echo Base     : %BASE%
echo Output   : %OUTDIR%\%OUTNAME%
echo.

rem ---- /compress 0 is deliberate: UPX is the single biggest cause of
rem ---- antivirus false positives on AHK-compiled exes. Never turn it on.
"%COMPILER%" /in "%SCRIPT%" /out "%OUTDIR%\%OUTNAME%" /base "%BASE%" /icon "assets\icon.ico" /compress 0
if errorlevel 1 goto :fail

if not exist "%OUTDIR%\%OUTNAME%" (
  echo [ERROR] compile returned success but no output file.
  goto :fail
)

echo.
echo ==== built ====
for %%F in ("%OUTDIR%\%OUTNAME%") do echo   %%~fF   %%~zF bytes
echo.
echo SHA256:
certutil -hashfile "%OUTDIR%\%OUTNAME%" SHA256 | findstr /v ":"
echo.
pause
exit /b 0

:fail
echo.
echo BUILD FAILED.
pause
exit /b 1
