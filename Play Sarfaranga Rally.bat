@echo off
rem Starts a small local web server if it is not running yet, then opens the game in the browser.
cd /d "%~dp0"
if not exist "build\web\index.html" echo The browser build is missing. See README.md. & pause & exit /b 1
set "PY=C:\Users\778wa\tools\skardu-py\Scripts\python.exe"
if not exist "%PY%" set "PY=python"
if "%PY%"=="python" where python >nul 2>nul || set "PY=py"
powershell -NoProfile -Command "try { Invoke-WebRequest -UseBasicParsing -Method Head -TimeoutSec 2 http://127.0.0.1:8070/index.html | Out-Null } catch { exit 1 }"
if errorlevel 1 start "Sarfaranga Rally server - close this window to stop" /min "%PY%" -m http.server 8070 --bind 127.0.0.1 --directory "build\web"
timeout /t 2 /nobreak >nul
start "" http://127.0.0.1:8070/
