@echo off
echo ============================================
echo EDI Sensor App - Complete Setup Script
echo ============================================
echo.

cd /d D:\Hackathon\EDIAPP

echo [1/4] Creating Flutter project...
call flutter create --org com.edisensor --project-name edi_sensor_app .
if errorlevel 1 (
    echo ERROR: Flutter create failed. Make sure Flutter is installed.
    pause
    exit /b 1
)

echo.
echo [2/4] Creating directory structure...
mkdir lib\models 2>nul
mkdir lib\services 2>nul
mkdir lib\providers 2>nul
mkdir lib\screens 2>nul
mkdir lib\widgets 2>nul
mkdir lib\utils 2>nul
mkdir pc_receiver 2>nul

echo.
echo [3/4] Creating all source files...

REM ============================================
REM pubspec.yaml
REM ============================================
(
echo name: edi_sensor_app
echo description: Multi-modal sensor simulator and real-time data transmitter.
echo publish_to: 'none'
echo version: 1.0.0+1
echo.
echo environment:
echo   sdk: '^>=3.0.0 ^<4.0.0'
echo.
echo dependencies:
echo   flutter:
echo     sdk: flutter
echo   sensors_plus: ^4.0.2
echo   shared_preferences: ^2.2.2
echo   provider: ^6.1.1
echo   cupertino_icons: ^1.0.6
echo.
echo dev_dependencies:
echo   flutter_test:
echo     sdk: flutter
echo   flutter_lints: ^3.0.1
echo.
echo flutter:
echo   uses-material-design: true
) > pubspec.yaml

REM ============================================
REM analysis_options.yaml
REM ============================================
(
echo include: package:flutter_lints/flutter.yaml
echo.
echo linter:
echo   rules:
echo     prefer_const_constructors: false
echo     prefer_const_literals_to_create_immutables: false
) > analysis_options.yaml

echo Files created. Now running flutter pub get...
call flutter pub get

echo.
echo [4/4] Setup complete!
echo.
echo ============================================
echo IMPORTANT: Now run the file generator script
echo   powershell -ExecutionPolicy Bypass -File generate_code.ps1
echo OR
echo   Just copy the provided Dart files manually
echo ============================================
echo.
pause
