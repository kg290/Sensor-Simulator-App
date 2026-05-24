@echo off
echo ============================================
echo EDI Sensor App - Start Receiver
echo ============================================
echo.

REM Set up ADB port forwarding
echo Setting up ADB port forwarding...
adb reverse tcp:5000 tcp:5000
if errorlevel 1 (
    echo WARNING: ADB reverse may have failed. 
    echo Make sure your phone is connected via USB.
    echo.
)

echo.
echo Starting Python receiver...
echo Press Ctrl+C to stop.
echo.

cd /d D:\Projects\EDIAPP\pc_receiver
python receiver.py

pause
