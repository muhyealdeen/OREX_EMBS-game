# OREX Amman Runner

A 3D endless runner set in **Amman, Jordan**, built with **Summer Engine (Godot 4.6)** and controlled in real time via **MediaPipe webcam face tracking** (with full keyboard fallback).

## Features
- **3-Lane Endless Runner** through sunlit Amman limestone hills, Jordanian flags, yellow Amman taxis, and Coaster buses (باصات كوستر) with Arabic route placards (`صويلح`, `وسط البلد`, `الجامعة الأردنية`, `الدوار السابع`).
- **OREX Branding** featured on the back and chest of the runner's 3D hoodie.
- **Sticky First-Face Webcam Tracking (`face_tracker.py`):** Locks onto the first/closest face and ignores bystanders, with live Picture-in-Picture (PiP) video streamed directly into the game HUD.
- **Organ Collectibles & Power-Ups:** Collect hearts, lungs, brains, and kidneys, plus Turkish Coffee (speed/invincibility) and Falafel (magnet) boosts.
- **Player Name & Leaderboard + Live Dashboard (`dashboard.py`):** Enter your name to compete on the persistent leaderboard, and view live telemetry & rankings in a separate browser window at `http://127.0.0.1:8080`.

## Quick Start (Windows)

### Prerequisites
- **Python 3.10+** (with `pip` in `PATH`)
- **Node.js** (only needed on first run if Summer Engine is not yet installed, so `npx summer-engine@latest` can install it)
- A Windows webcam (optional — keyboard controls are always active)

### Run the Game
Double-click **`run_game.bat`** (or run `.\run_game.bat` in PowerShell/CMD). It will automatically:
1. Install `opencv-python` and `mediapipe` if missing.
2. Start the MediaPipe face tracker (`face_tracker.py`).
3. Start the live dashboard server (`dashboard.py`) and open `http://127.0.0.1:8080`.
4. Launch the 3D game in Summer Engine.

## Controls
- **Webcam (2-second calibration at startup):**
  - Lean **Left / Right** → Switch lanes
  - Move head **Up** → Jump
  - Move head **Down** → Duck / Slide
  - Press **`C`** in-game → Recalibrate face lock
- **Keyboard Fallback:**
  - **`←` / `→`** or **`A` / `D`** → Switch lanes
  - **`↑` / `W` / `Space`** → Jump
  - **`↓` / `S`** → Duck / Slide
  - **`Space` / `Enter`** → Start / Restart
