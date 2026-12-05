@echo off
rem Connects to the TV over ADB and opens its screen with scrcpy.
rem Usage: tv-scrcpy.bat [tv-ip]   (default IP below)
rem Requires adb and scrcpy in PATH, or set SCRCPY_DIR to the scrcpy folder.

setlocal
set "TV_IP=%~1"
if "%TV_IP%"=="" set "TV_IP=192.168.1.132"
set "TV=%TV_IP%:5555"
if not "%SCRCPY_DIR%"=="" cd /d "%SCRCPY_DIR%"

echo Connecting to %TV%...
adb connect %TV% | find "connected" >nul
if errorlevel 1 (
    echo Could not connect to the TV. Check that it is on and on the same Wi-Fi.
    adb connect %TV%
    pause
    exit /b 1
)

scrcpy -s %TV%
if errorlevel 1 pause
