@echo off
setlocal enabledelayedexpansion
cd /d "%~dp0"

echo ===================================================
echo   OREX Amman Runner - Windows Auto-Setup and Launcher
echo ===================================================

:: ---------------------------------------------------
:: 1. Check / Install Python 3
:: ---------------------------------------------------
set "PYTHON_EXE=python"
%PYTHON_EXE% --version >nul 2>&1
if errorlevel 1 (
    echo [Setup] Python not found. Attempting auto-install via winget...
    where winget >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Neither Python nor winget was found.
        echo Please install Python 3.10+ from https://www.python.org/downloads/
        pause
        exit /b 1
    )
    winget install -e --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements
    if exist "%LOCALAPPDATA%\Programs\Python\Python312\python.exe" (
        set "PYTHON_EXE=%LOCALAPPDATA%\Programs\Python\Python312\python.exe"
        set "PATH=%LOCALAPPDATA%\Programs\Python\Python312;%LOCALAPPDATA%\Programs\Python\Python312\Scripts;%PATH%"
    ) else if exist "%ProgramFiles%\Python312\python.exe" (
        set "PYTHON_EXE=%ProgramFiles%\Python312\python.exe"
        set "PATH=%ProgramFiles%\Python312;%ProgramFiles%\Python312\Scripts;%PATH%"
    )
    "!PYTHON_EXE!" --version >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Python was installed, but please close and re-run run_game.bat so PATH refreshes.
        pause
        exit /b 1
    )
)

:: ---------------------------------------------------
:: 2. Check / Install Python CV Dependencies
:: ---------------------------------------------------
echo [1/5] Checking Python CV dependencies (opencv-python, mediapipe)...
"!PYTHON_EXE!" -c "import cv2, mediapipe" >nul 2>&1
if errorlevel 1 (
    echo [Setup] Installing Python dependencies...
    "!PYTHON_EXE!" -m pip install --upgrade pip
    if exist "requirements.txt" (
        "!PYTHON_EXE!" -m pip install -r requirements.txt
    ) else (
        "!PYTHON_EXE!" -m pip install opencv-python mediapipe
    )
    if errorlevel 1 (
        echo [WARN] Failed to install CV dependencies. Keyboard controls will still work.
    )
) else (
    echo Python CV dependencies OK.
)

:: ---------------------------------------------------
:: 3. Check / Download MediaPipe Face Model
:: ---------------------------------------------------
echo [2/5] Checking MediaPipe face detection model...
if not exist "blaze_face_short_range.tflite" (
    echo [Setup] Downloading blaze_face_short_range.tflite...
    powershell -NoProfile -Command "Invoke-WebRequest -Uri 'https://storage.googleapis.com/mediapipe-models/face_detector/blaze_face_short_range/float16/1/blaze_face_short_range.tflite' -OutFile 'blaze_face_short_range.tflite'"
)

:: ---------------------------------------------------
:: 4. Check / Install Summer Engine (and Node.js if needed)
:: ---------------------------------------------------
echo [3/5] Checking Summer Engine installation...
set "ENGINE_EXE="
for /f "delims=" %%F in ('dir /b /s "%LOCALAPPDATA%\Summer\engines\summerengine.exe" 2^>nul') do (
    set "ENGINE_EXE=%%F"
)

if not defined ENGINE_EXE (
    echo [Setup] Summer Engine not found. Checking Node.js / Summer CLI...
    where npx.cmd >nul 2>&1
    if errorlevel 1 (
        echo [Setup] Node.js not found. Attempting auto-install via winget...
        where winget >nul 2>&1
        if errorlevel 1 (
            echo [ERROR] Node.js is required to install Summer Engine.
            echo Please install Node.js LTS from https://nodejs.org/ and re-run run_game.bat.
            pause
            exit /b 1
        )
        winget install -e --id OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements
        if exist "%ProgramFiles%\nodejs\npx.cmd" (
            set "PATH=%ProgramFiles%\nodejs;%PATH%"
        )
    )
    echo [Setup] Downloading and installing Summer Engine...
    call npx.cmd -y summer-engine@latest dev . --yes
    for /f "delims=" %%F in ('dir /b /s "%LOCALAPPDATA%\Summer\engines\summerengine.exe" 2^>nul') do (
        set "ENGINE_EXE=%%F"
    )
) else (
    echo Summer Engine OK.
)

:: ---------------------------------------------------
:: 5. Launch Tracker, Live Dashboard, and 3D Game
:: ---------------------------------------------------
echo [4/5] Launching MediaPipe Face Tracker and Live Dashboard...
start "OREX Face Tracker" /min cmd /c ""!PYTHON_EXE!" face_tracker.py"
start "OREX Dashboard" /min cmd /c ""!PYTHON_EXE!" dashboard.py"
start "" "http://127.0.0.1:8080"

echo [5/5] Launching OREX Amman Runner 3D Game...
if defined ENGINE_EXE (
    start "OREX Amman Runner" "!ENGINE_EXE!" --path . --resolution 1280x720
) else (
    where summer >nul 2>&1
    if errorlevel 1 (
        call npx.cmd -y summer-engine@latest dev . --yes
    ) else (
        summer editor --project . --mode play
    )
)

endlocal
