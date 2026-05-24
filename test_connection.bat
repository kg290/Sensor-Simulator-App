@echo off
echo ============================================
echo EDI Sensor App - Connection Test
echo ============================================
echo.

echo Step 1: Setting up ADB reverse port forwarding...
adb reverse tcp:5000 tcp:5000
echo.

echo Step 2: Testing connection from PC...
cd /d "%~dp0pc_receiver"
python check_connection.py
echo.

pause
