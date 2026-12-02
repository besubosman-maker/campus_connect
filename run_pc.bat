@echo off
title EthioConnect - PC Launcher
cd /d "%~dp0"

echo ============================================
echo   EthioConnect (PC Web App Launcher)
echo ============================================
echo.

if exist "build\web\index.html" (
    where python >nul 2>nul
    if %errorlevel%==0 (
        echo Starting local server at http://127.0.0.1:8080 ...
        start "" http://127.0.0.1:8080
        python -m http.server 8080 --bind 127.0.0.1 --directory build\web
        goto :eof
    )
)

echo Launching via Flutter Chrome dev server...
flutter run -d chrome
