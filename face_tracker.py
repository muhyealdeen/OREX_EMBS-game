"""
OREX Amman Runner - Real-Time Webcam Face Tracker (MediaPipe + OpenCV)
Streams:
1. Control state JSON over UDP to 127.0.0.1:4242
2. Annotated 240x180 JPEG PiP frames over UDP to 127.0.0.1:4243 (rendered inside the game)
3. Listens on UDP 127.0.0.1:4244 for "RECALIBRATE" commands from the game

Features:
- First-Face Sticky Lock: locks onto the first/closest face it sees and tracks ONLY that person,
  ignoring bystanders standing next to the player.
- 2-second startup calibration to capture neutral Y baseline.
- Mirrored X coordinate, EMA smoothing (alpha = 0.42), and lane hysteresis.
"""

import argparse
import json
import math
import socket
import sys
import time
import urllib.request
from pathlib import Path

import cv2
import mediapipe as mp

UDP_IP = "127.0.0.1"
UDP_CONTROL_PORT = 4242
UDP_VIDEO_PORT = 4243
UDP_CMD_PORT = 4244

# Calibration & smoothing constants
CALIBRATION_SECONDS = 2.0
EMA_ALPHA = 0.62

# Sticky lock parameters (normalized coordinates)
LOCK_MAX_JUMP_DIST = 0.24
LOCK_LOST_TIMEOUT = 1.8

# Lane thresholds (mirrored X in [0.0, 1.0]) with hysteresis (higher sensitivity)
LEFT_ENTER = 0.44
LEFT_EXIT = 0.465
RIGHT_ENTER = 0.56
RIGHT_EXIT = 0.535

# Vertical gesture thresholds relative to calibrated Y baseline (~10%+ larger normal walking zone)
JUMP_THRESHOLD = 0.072
DUCK_THRESHOLD = 0.068
VERTICAL_COOLDOWN = 0.22

PIP_WIDTH = 240
PIP_HEIGHT = 180
JPEG_QUALITY = 65

MODEL_URL = "https://storage.googleapis.com/mediapipe-models/face_detector/blaze_face_short_range/float16/1/blaze_face_short_range.tflite"
MODEL_PATH = Path(__file__).resolve().parent / "blaze_face_short_range.tflite"


def ensure_tasks_model() -> str:
    """Download the BlazeFace short-range TFLite model if using MediaPipe Tasks API."""
    if not MODEL_PATH.exists():
        print(f"[Tracker] Downloading MediaPipe face detector model to {MODEL_PATH}...")
        urllib.request.urlretrieve(MODEL_URL, MODEL_PATH)
    return str(MODEL_PATH)


class FaceDetectorWrapper:
    """Supports both mediapipe.solutions.face_detection and mediapipe.tasks.vision.FaceDetector."""

    def __init__(self) -> None:
        self.use_tasks = False
        self.detector = None

        if hasattr(mp, "solutions") and hasattr(mp.solutions, "face_detection"):
            self.detector = mp.solutions.face_detection.FaceDetection(
                model_selection=0,
                min_detection_confidence=0.55,
            )
            print("[Tracker] Using MediaPipe Solutions FaceDetection.")
        else:
            from mediapipe.tasks import python as mp_python
            from mediapipe.tasks.python import vision as mp_vision

            model_file = ensure_tasks_model()
            base_options = mp_python.BaseOptions(model_asset_path=model_file)
            options = mp_vision.FaceDetectorOptions(
                base_options=base_options,
                min_detection_confidence=0.55,
            )
            self.detector = mp_vision.FaceDetector.create_from_options(options)
            self.use_tasks = True
            print("[Tracker] Using MediaPipe Tasks FaceDetector.")

    def detect_all_faces(self, frame_rgb):
        """Return list of (center_x, center_y, (bx, by, bw, bh), area) in normalized coords."""
        h, w, _ = frame_rgb.shape
        faces = []

        if not self.use_tasks:
            results = self.detector.process(frame_rgb)
            if not results.detections:
                return faces
            for det in results.detections:
                box = det.location_data.relative_bounding_box
                bw = max(0.0, box.width)
                bh = max(0.0, box.height)
                area = bw * bh
                cx = box.xmin + bw * 0.5
                cy = box.ymin + bh * 0.5
                faces.append((cx, cy, (box.xmin, box.ymin, bw, bh), area))
        else:
            mp_image = mp.Image(image_format=mp.ImageFormat.SRGB, data=frame_rgb)
            results = self.detector.detect(mp_image)
            if not results.detections:
                return faces
            for det in results.detections:
                box = det.bounding_box
                bw = box.width / float(w)
                bh = box.height / float(h)
                bx = box.origin_x / float(w)
                by = box.origin_y / float(h)
                area = bw * bh
                cx = bx + bw * 0.5
                cy = by + bh * 0.5
                faces.append((cx, cy, (bx, by, bw, bh), area))

        return faces

    def close(self) -> None:
        if self.detector is not None and hasattr(self.detector, "close"):
            self.detector.close()


def send_udp_state(sock: socket.socket, lane: str, action: str, calibrated: bool, cx: float, cy: float) -> None:
    payload = {
        "lane": lane,
        "action": action,
        "calibrated": calibrated,
        "x": round(cx, 3),
        "y": round(cy, 3),
    }
    try:
        sock.sendto(json.dumps(payload).encode("utf-8"), (UDP_IP, UDP_CONTROL_PORT))
    except OSError:
        pass


def send_udp_video(sock: socket.socket, frame_bgr) -> None:
    pip = cv2.resize(frame_bgr, (PIP_WIDTH, PIP_HEIGHT), interpolation=cv2.INTER_AREA)
    ok, buf = cv2.imencode(".jpg", pip, [int(cv2.IMWRITE_JPEG_QUALITY), JPEG_QUALITY])
    if ok:
        data = buf.tobytes()
        if len(data) < 64000:
            try:
                sock.sendto(data, (UDP_IP, UDP_VIDEO_PORT))
            except OSError:
                pass


def main() -> int:
    parser = argparse.ArgumentParser(description="OREX Amman Runner Face Tracker")
    parser.add_argument("--window", action="store_true", help="Also show standalone OpenCV window")
    args = parser.parse_args()

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    cmd_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    cmd_sock.setblocking(False)
    try:
        cmd_sock.bind((UDP_IP, UDP_CMD_PORT))
    except OSError:
        pass

    cap = cv2.VideoCapture(0, cv2.CAP_DSHOW)
    if not cap.isOpened():
        cap = cv2.VideoCapture(0)
    if not cap.isOpened():
        print("[Tracker] ERROR: Could not open webcam (VideoCapture(0)). Keyboard controls remain active.")
        return 1

    cap.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
    cap.set(cv2.CAP_PROP_FPS, 30)
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)

    detector = FaceDetectorWrapper()

    ema_x = 0.5
    ema_y = 0.5
    ema_initialized = False

    # Sticky First-Face Lock state
    locked = False
    lock_x = 0.5
    lock_y = 0.5
    last_lock_seen = 0.0

    calib_start = time.monotonic()
    calib_y_samples = []
    calibrated = False
    baseline_y = 0.5

    current_lane = "CENTER"
    last_vertical_time = 0.0
    last_video_send = 0.0

    win_name = "OREX Amman Runner - Face Tracker (Q to quit, R to recalibrate)"
    if args.window:
        cv2.namedWindow(win_name, cv2.WINDOW_NORMAL)
        cv2.resizeWindow(win_name, 320, 240)

    print(f"[Tracker] Streaming control->{UDP_IP}:{UDP_CONTROL_PORT}, video->{UDP_IP}:{UDP_VIDEO_PORT}")

    try:
        while True:
            # Check for RECALIBRATE command from the game
            try:
                cmd_data, _ = cmd_sock.recvfrom(256)
                if cmd_data.decode("utf-8", errors="ignore").strip().upper() == "RECALIBRATE":
                    locked = False
                    calibrated = False
                    ema_initialized = False
                    calib_start = time.monotonic()
                    calib_y_samples.clear()
                    print("[Tracker] Recalibrating (requested by game)...")
            except BlockingIOError:
                pass
            except OSError:
                pass

            ok, frame = cap.read()
            if not ok:
                time.sleep(0.01)
                continue

            frame_mirrored = cv2.flip(frame, 1)
            frame_rgb = cv2.cvtColor(frame_mirrored, cv2.COLOR_BGR2RGB)
            h, w, _ = frame_mirrored.shape
            now = time.monotonic()

            faces = detector.detect_all_faces(frame_rgb)
            chosen_face = None

            if faces:
                if not locked:
                    # Lock onto the FIRST / closest face (largest bounding box area)
                    chosen_face = max(faces, key=lambda f: f[3])
                    locked = True
                    lock_x, lock_y = chosen_face[0], chosen_face[1]
                    last_lock_seen = now
                else:
                    # Track ONLY the face closest to our locked face's last position
                    best_dist = LOCK_MAX_JUMP_DIST
                    for f in faces:
                        dist = math.hypot(f[0] - lock_x, f[1] - lock_y)
                        if dist < best_dist:
                            best_dist = dist
                            chosen_face = f
                    if chosen_face is not None:
                        lock_x, lock_y = chosen_face[0], chosen_face[1]
                        last_lock_seen = now
                    elif (now - last_lock_seen) > LOCK_LOST_TIMEOUT:
                        # Locked player walked away; re-acquire next closest face
                        locked = False
            elif locked and (now - last_lock_seen) > LOCK_LOST_TIMEOUT:
                locked = False

            action = "NONE"

            # Draw faint gray boxes on ignored bystanders so user sees only they are locked
            for f in faces:
                if f is not chosen_face:
                    bx, by, bw, bh = f[2]
                    cv2.rectangle(
                        frame_mirrored,
                        (int(max(0, bx * w)), int(max(0, by * h))),
                        (int(min(w - 1, (bx + bw) * w)), int(min(h - 1, (by + bh) * h))),
                        (120, 120, 120),
                        1,
                    )

            if chosen_face is not None:
                raw_x, raw_y, (bx, by, bw, bh), _ = chosen_face

                if not ema_initialized:
                    ema_x = raw_x
                    ema_y = raw_y
                    ema_initialized = True
                else:
                    ema_x = EMA_ALPHA * raw_x + (1.0 - EMA_ALPHA) * ema_x
                    ema_y = EMA_ALPHA * raw_y + (1.0 - EMA_ALPHA) * ema_y

                if not calibrated:
                    calib_y_samples.append(ema_y)
                else:
                    # Lane state machine with hysteresis
                    if current_lane == "CENTER":
                        if ema_x < LEFT_ENTER:
                            current_lane = "LEFT"
                        elif ema_x > RIGHT_ENTER:
                            current_lane = "RIGHT"
                    elif current_lane == "LEFT":
                        if ema_x > RIGHT_ENTER:
                            current_lane = "RIGHT"
                        elif ema_x > LEFT_EXIT:
                            current_lane = "CENTER"
                    elif current_lane == "RIGHT":
                        if ema_x < LEFT_ENTER:
                            current_lane = "LEFT"
                        elif ema_x < RIGHT_EXIT:
                            current_lane = "CENTER"

                    # Vertical gesture detection
                    if now - last_vertical_time >= VERTICAL_COOLDOWN:
                        if ema_y < baseline_y - JUMP_THRESHOLD:
                            action = "JUMP"
                            last_vertical_time = now
                        elif ema_y > baseline_y + DUCK_THRESHOLD:
                            action = "DUCK"
                            last_vertical_time = now

                # Draw bright green bounding box on the single locked player face
                x1 = int(max(0, bx * w))
                y1 = int(max(0, by * h))
                x2 = int(min(w - 1, (bx + bw) * w))
                y2 = int(min(h - 1, (by + bh) * h))
                cv2.rectangle(frame_mirrored, (x1, y1), (x2, y2), (0, 235, 95), 3)
                cv2.circle(frame_mirrored, (int(ema_x * w), int(ema_y * h)), 6, (0, 255, 255), -1)

            # Finish 2-second calibration
            elapsed = now - calib_start
            if not calibrated and elapsed >= CALIBRATION_SECONDS:
                baseline_y = (sum(calib_y_samples) / len(calib_y_samples)) if calib_y_samples else 0.5
                calibrated = True
                print(f"[Tracker] Calibration complete! Baseline Y = {baseline_y:.3f}")

            # Draw lane divider lines
            lx = int(LEFT_ENTER * w)
            rx = int(RIGHT_ENTER * w)
            cv2.line(frame_mirrored, (lx, 0), (lx, h), (255, 200, 0), 2)
            cv2.line(frame_mirrored, (rx, 0), (rx, h), (255, 200, 0), 2)

            if calibrated:
                jy_px = int((baseline_y - JUMP_THRESHOLD) * h)
                dy_px = int((baseline_y + DUCK_THRESHOLD) * h)
                cv2.line(frame_mirrored, (0, jy_px), (w, jy_px), (0, 255, 180), 1)
                cv2.line(frame_mirrored, (0, dy_px), (w, dy_px), (0, 140, 255), 1)

            send_udp_state(sock, current_lane, action, calibrated, ema_x, ema_y)

            # Stream annotated PiP video to the game at ~24 FPS
            if now - last_video_send >= 0.04:
                send_udp_video(sock, frame_mirrored)
                last_video_send = now

            if args.window:
                cv2.imshow(win_name, frame_mirrored)
                key = cv2.waitKey(1) & 0xFF
                if key == ord("q") or key == 27:
                    break
                elif key == ord("r"):
                    locked = False
                    calibrated = False
                    ema_initialized = False
                    calib_start = time.monotonic()
                    calib_y_samples.clear()
            else:
                time.sleep(0.002)
    finally:
        detector.close()
        cap.release()
        if args.window:
            cv2.destroyAllWindows()
        sock.close()
        cmd_sock.close()

    return 0


if __name__ == "__main__":
    sys.exit(main())
