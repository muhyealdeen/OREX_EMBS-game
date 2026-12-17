---
name: mediapipe-face-tracking
description: Enforces low-latency, jitter-free webcam face tracking using MediaPipe Tasks Vision. Use whenever building, debugging, or tuning webcam input, closest-face selection, or lane/jump/duck gesture mapping.
---

# MediaPipe Closest-Face Tracking Rules

1. **Closest-Face Lock Only:**
   - Iterate through all detected faces in the frame and select ONLY the face with the largest bounding box area (`width * height`). Ignore all other faces.
2. **Decoupled Inference Loop:**
   - Run MediaPipe detection in its own `requestAnimationFrame` or throttled loop (~30 FPS) so it never blocks the 60 FPS Three.js render loop.
3. **Smoothing & Deadzones:**
   - Mirror the normalized X coordinate (`1 - centerX`) so moving right moves the character right.
   - Apply Exponential Moving Average (EMA) smoothing (`alpha = 0.25–0.35`) to X and Y coordinates.
   - Use hysteresis/deadzones between Left, Center, and Right lane thresholds so the player does not jitter between lanes.
4. **Vertical Calibration:**
   - Capture a neutral baseline `centerY` during a 2-second start countdown. Trigger Jump when `centerY` rises above `baseline - jumpThreshold`, and Duck when it drops below `baseline + duckThreshold`.
5. **Debug PiP & Fallback:**
   - Always render a small top-right Picture-in-Picture webcam canvas showing the green bounding box on the tracked face and lane divider lines.
   - Keep keyboard arrow keys active at all times as a fallback if webcam permission is denied or unavailable.