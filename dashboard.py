"""
OREX Amman Runner - Live Operator Dashboard & Leaderboard Server
Serves a real-time web dashboard at http://127.0.0.1:8080
Listens for live game telemetry over UDP on 127.0.0.1:4245
Shares persistent leaderboard.json with the Godot game.
"""

import json
import socket
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
LEADERBOARD_PATH = BASE_DIR / "leaderboard.json"
UDP_TELEMETRY_PORT = 4245
UDP_TRACKER_CMD_PORT = 4244
HTTP_PORT = 8080

STATE_LOCK = threading.Lock()
LIVE_STATE = {
    "player": "Player",
    "state": "TITLE",
    "score": 0,
    "organs": 0,
    "multiplier": 1,
    "speed": 0.0,
    "lane": 1,
    "tracker_connected": False,
    "tracker_lane": "CENTER",
    "last_update": 0.0,
}


def load_leaderboard():
    if LEADERBOARD_PATH.exists():
        try:
            data = json.loads(LEADERBOARD_PATH.read_text(encoding="utf-8"))
            if isinstance(data, list):
                return data
        except (OSError, json.JSONDecodeError):
            pass
    return []


def save_leaderboard(entries):
    try:
        LEADERBOARD_PATH.write_text(json.dumps(entries, indent=2, ensure_ascii=False), encoding="utf-8")
    except OSError:
        pass


def udp_telemetry_loop():
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("127.0.0.1", UDP_TELEMETRY_PORT))
    print(f"[Dashboard] Listening for game telemetry on UDP 127.0.0.1:{UDP_TELEMETRY_PORT}")
    while True:
        try:
            pkt, _ = sock.recvfrom(4096)
            data = json.loads(pkt.decode("utf-8"))
            if isinstance(data, dict):
                with STATE_LOCK:
                    LIVE_STATE.update(data)
                    LIVE_STATE["last_update"] = time.time()
        except Exception:
            pass


HTML_PAGE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>OREX Amman Runner - Live Dashboard & Leaderboard</title>
<style>
  :root {
    --bg: #0b101b;
    --card: #131b2c;
    --border: #1e2d4a;
    --accent: #128af0;
    --accent2: #22d3ee;
    --text: #f1f5f9;
    --muted: #94a3b8;
    --good: #34d399;
    --warn: #fbbf24;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    font-family: 'Segoe UI', system-ui, -apple-system, sans-serif;
    background: var(--bg);
    color: var(--text);
    padding: 24px;
    max-width: 1080px;
    margin: 0 auto;
  }
  header {
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 24px;
    padding-bottom: 16px;
    border-bottom: 1px solid var(--border);
  }
  h1 { font-size: 24px; letter-spacing: 0.5px; }
  .badge {
    padding: 6px 12px;
    border-radius: 999px;
    font-size: 13px;
    font-weight: 600;
    background: rgba(18, 138, 240, 0.16);
    color: var(--accent2);
    border: 1px solid rgba(18, 138, 240, 0.4);
  }
  .grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(190px, 1fr));
    gap: 14px;
    margin-bottom: 24px;
  }
  .card {
    background: var(--card);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 16px;
  }
  .label { font-size: 12px; color: var(--muted); text-transform: uppercase; letter-spacing: 0.8px; }
  .value { font-size: 28px; font-weight: 700; margin-top: 6px; color: var(--text); }
  .value.accent { color: var(--accent2); }
  .value.good { color: var(--good); }
  .controls {
    display: flex;
    gap: 12px;
    margin-bottom: 24px;
    flex-wrap: wrap;
  }
  button {
    background: var(--accent);
    color: white;
    border: none;
    padding: 10px 18px;
    border-radius: 8px;
    font-size: 14px;
    font-weight: 600;
    cursor: pointer;
    transition: opacity 0.15s;
  }
  button:hover { opacity: 0.88; }
  button.secondary {
    background: #1e293b;
    border: 1px solid var(--border);
    color: var(--muted);
  }
  .board-card {
    background: var(--card);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 20px;
  }
  .board-card h2 { font-size: 18px; margin-bottom: 14px; }
  table { width: 100%; border-collapse: collapse; }
  th, td { text-align: left; padding: 10px 12px; border-bottom: 1px solid var(--border); }
  th { font-size: 12px; color: var(--muted); text-transform: uppercase; }
  tr:last-child td { border-bottom: none; }
  .rank-1 { color: #fbbf24; font-weight: 700; }
  .rank-2 { color: #cbd5e1; font-weight: 700; }
  .rank-3 { color: #d97706; font-weight: 700; }
  .empty { color: var(--muted); padding: 16px 0; text-align: center; }
</style>
</head>
<body>
  <header>
    <div>
      <h1>OREX Amman Runner — Live Dashboard</h1>
      <div style="color: var(--muted); font-size: 13px; margin-top: 4px;">Real-time Telemetry &amp; Player Leaderboard</div>
    </div>
    <span class="badge" id="connBadge">WAITING FOR GAME...</span>
  </header>

  <div class="grid">
    <div class="card"><div class="label">Current Player</div><div class="value accent" id="player">-</div></div>
    <div class="card"><div class="label">Game State</div><div class="value" id="gstate">-</div></div>
    <div class="card"><div class="label">Live Score</div><div class="value good" id="score">0</div></div>
    <div class="card"><div class="label">Organs Collected</div><div class="value" id="organs">0</div></div>
    <div class="card"><div class="label">Speed / Lane</div><div class="value" id="speedLane">-</div></div>
  </div>

  <div class="controls">
    <button onclick="recalibrate()">Recalibrate Webcam Lock</button>
    <button class="secondary" onclick="clearBoard()">Reset Leaderboard</button>
  </div>

  <div class="board-card">
    <h2>Leaderboard</h2>
    <table>
      <thead>
        <tr><th>Rank</th><th>Player</th><th>Score</th><th>Organs</th><th>Date</th></tr>
      </thead>
      <tbody id="lbBody">
        <tr><td colspan="5" class="empty">No runs recorded yet.</td></tr>
      </tbody>
    </table>
  </div>

<script>
  const LANE_NAMES = ['LEFT', 'CENTER', 'RIGHT'];
  async function refresh() {
    try {
      const res = await fetch('/api/state');
      const data = await res.json();
      const s = data.live;
      const alive = (Date.now() / 1000 - s.last_update) < 3.0;
      const badge = document.getElementById('connBadge');
      badge.textContent = alive ? (s.tracker_connected ? 'GAME + WEBCAM LIVE' : 'GAME LIVE (KEYBOARD)') : 'GAME OFFLINE';
      badge.style.color = alive ? '#34d399' : '#94a3b8';

      document.getElementById('player').textContent = s.player || 'Player';
      document.getElementById('gstate').textContent = s.state || '-';
      document.getElementById('score').textContent = `${s.score || 0} (x${s.multiplier || 1})`;
      document.getElementById('organs').textContent = s.organs || 0;
      document.getElementById('speedLane').textContent = `${(s.speed || 0).toFixed(1)} | ${LANE_NAMES[s.lane] || 'CENTER'}`;

      const tbody = document.getElementById('lbBody');
      const lb = data.leaderboard || [];
      if (lb.length === 0) {
        tbody.innerHTML = '<tr><td colspan="5" class="empty">No runs recorded yet.</td></tr>';
      } else {
        tbody.innerHTML = lb.map((row, i) => `
          <tr>
            <td class="${i < 3 ? 'rank-' + (i + 1) : ''}">#${i + 1}</td>
            <td>${escapeHtml(row.name || 'Player')}</td>
            <td><strong>${row.score}</strong></td>
            <td>${row.organs}</td>
            <td style="color: var(--muted); font-size: 13px;">${escapeHtml(row.date || '')}</td>
          </tr>
        `).join('');
      }
    } catch (e) {}
  }

  function escapeHtml(str) {
    return String(str).replace(/[&<>"']/g, m => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[m]));
  }

  async function recalibrate() {
    await fetch('/api/recalibrate', { method: 'POST' });
  }

  async function clearBoard() {
    if (confirm('Clear all leaderboard entries?')) {
      await fetch('/api/reset_leaderboard', { method: 'POST' });
      refresh();
    }
  }

  setInterval(refresh, 300);
  refresh();
</script>
</body>
</html>
"""


class DashboardHandler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

    def _send_json(self, obj, code=200):
        body = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/api/state":
            with STATE_LOCK:
                live_copy = dict(LIVE_STATE)
            self._send_json({"live": live_copy, "leaderboard": load_leaderboard()})
        else:
            body = HTML_PAGE.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    def do_POST(self):
        if self.path == "/api/recalibrate":
            s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            s.sendto(b"RECALIBRATE", ("127.0.0.1", UDP_TRACKER_CMD_PORT))
            s.close()
            self._send_json({"ok": True})
        elif self.path == "/api/reset_leaderboard":
            save_leaderboard([])
            self._send_json({"ok": True})
        else:
            self._send_json({"error": "not found"}, 404)


def main():
    t = threading.Thread(target=udp_telemetry_loop, daemon=True)
    t.start()
    server = ThreadingHTTPServer(("127.0.0.1", HTTP_PORT), DashboardHandler)
    print(f"[Dashboard] Serving at http://127.0.0.1:{HTTP_PORT}")
    server.serve_forever()


if __name__ == "__main__":
    main()
