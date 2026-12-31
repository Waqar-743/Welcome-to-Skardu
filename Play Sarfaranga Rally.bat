@echo off
setlocal
cd /d "%~dp0"
if not exist "build\web\index.html" (
  echo This copy has no browser build. Git does not include build\web.
  echo Play online at https://waqar-743.github.io/Welcome-to-Skardu/
  echo Or follow the build steps in README.md, then open this file again.
  pause
  exit /b 1
)
powershell -NoProfile -Command "try { Invoke-WebRequest -UseBasicParsing -Method Head -TimeoutSec 2 http://127.0.0.1:8070/index.html | Out-Null } catch { exit 1 }"
if not errorlevel 1 goto play
if not defined PYTHON if exist "%USERPROFILE%\tools\skardu-py\Scripts\python.exe" set "PYTHON=%USERPROFILE%\tools\skardu-py\Scripts\python.exe"
if not defined PYTHON (
  for %%P in (py.exe python.exe python3.exe) do if not defined PYTHON if not "%%~$PATH:P"=="" set "PYTHON=%%~$PATH:P"
)
if not defined PYTHON (
  echo Install Python 3 or set PYTHON to its executable to play locally.
  pause
  exit /b 1
)
start "Sarfaranga Rally server - close this window to stop" /min "%PYTHON%" -m http.server 8070 --bind 127.0.0.1 --directory "build\web"
timeout /t 2 /nobreak >nul
:play
start "" http://127.0.0.1:8070/
