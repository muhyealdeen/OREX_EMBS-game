---
name: windows-game-packaging
description: Ensures all scripts, paths, and launch commands work natively on Windows 10/11 (PowerShell/CMD) and Electron/Vite without Linux-only commands.
---

# Windows Packaging & Debugging Rules

1. **Windows-Native Commands Only:**
   - Never use Linux-only shell commands (`rm -rf`, `export VAR=`, `chmod +x`) in `package.json` scripts or terminal checks. Use cross-platform Node scripts or PowerShell-safe equivalents.
2. **One-Click Windows Launcher:**
   - Include a `run_game.bat` in the project root that installs dependencies if `node_modules` is missing, starts the dev server or Electron app, and opens the game cleanly.
3. **Webcam Permissions on Windows:**
   - Serve the app over `http://localhost` (or via Electron with `setPermissionRequestHandler` auto-approving `media`) so Chromium/Windows grants webcam access without HTTPS errors.
4. **Verification:**
   - Before finishing, run the build/start command, verify zero console or bundling errors, and confirm the game renders at 60 FPS.