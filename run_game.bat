@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

echo ===================================================
echo   OREX Amman Runner - Windows Launcher
echo ===================================================

where python >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Python is not installed or not in PATH.
    echo Please install Python 3.10+ from https://www.python.org/
    pause
    exit /b 1
)

echo [1/3] Checking Python CV dependencies (opencv-python, mediapipe)...
python -c "import cv2, mediapipe" >nul 2>&1
if errorlevel 1 (
    echo Installing opencv-python and mediapipe...
    python -m pip install --upgrade pip
    python -m pip install opencv-python mediapipe
    if errorlevel 1 (
        echo [WARN] Failed to install CV dependencies. Keyboard controls will still work.
    )
) else (
    echo Dependencies already installed.
)

echo [2/4] Launching MediaPipe Face Tracker in background...
start "OREX Face Tracker" /min cmd /c "python face_tracker.py"

echo [3/4] Launching Live Dashboard & Leaderboard (http://127.0.0.1:8080)...
start "OREX Dashboard" /min cmd /c "python dashboard.py"
start "" "http://127.0.0.1:8080"

echo [4/4] Launching OREX Amman Runner 3D Game...
set "ENGINE_EXE="
for /f "delims=" %%F in ('dir /b /s "%LOCALAPPDATA%\Summer\engines\summerengine.exe" 2^>nul') do (
    set "ENGINE_EXE=%%F"
)

if defined ENGINE_EXE (
    echo Starting: "!ENGINE_EXE!"
    start "OREX Amman Runner" "!ENGINE_EXE!" --path . --resolution 1280x720
) else (
    where summer >nul 2>&1
    if errorlevel 1 (
        npx.cmd -y summer-engine@latest dev . --yes
    ) else (
        summer editor --project . --mode play
    )
)

endlocal
