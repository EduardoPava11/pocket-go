"""Fork anywhere, with any stone: the page of design/forks on this Mac, with the network of the chip behind it, in the circuit's own whole numbers.
Run: sh design/forks.sh      Only this Mac can reach it (127.0.0.1). Your boards stay in the browser."""
import json, os, pickle, subprocess, sys, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [os.path.join(TOP, "tools"), os.path.join(TOP, "game")]; os.chdir(TOP)
import numpy as np, pocket
pocket.Network()                                            # makes the prepared network once, if it is not there yet
import katago as k, field; from board import goban
P = 361; PROG, SO = pickle.load(open(os.path.join(TOP, "dist-game", "network19.pkl"), "rb")); lock = threading.Lock(); QUARTER = np.arctanh(.5)

def look(moves, given):                                     # moves: points, 361 a pass; given: the stones Black got at the start, then White is first. Both looks: as it is, and as if the other side were to move
    b = k.given(given); first = 2 if given else 1; [b.play(first if t % 2 == 0 else 3 - first, None if m == P else (m % 19, m // 19)) for t, m in enumerate(moves)]; c = first if len(moves) % 2 == 0 else 3 - first
    with lock:
        f = [k.features(b, c), k.turned(b, c)]; (p, win, lead, _, own), _, _ = k.play(PROG, SO, np.stack([a for a, _ in f]).astype(np.float32), np.stack([g for _, g in f]).astype(np.float32))
    sign = 1 if c == 1 else -1; ok = k.legal(b, c)[:P]; like = np.where(ok, p[0][:P], -1e9); 
    level = lambda v: field.level(np.clip(np.rint(np.arctanh(np.clip(v, -.9999999, .9999999)) * 256 / QUARTER), -32768, 32767).astype(int))
    def land(own, c): o = level(own); return (o if c == 1 else field.turned(o)).tolist()
    return dict(chance=int(level(np.array([(2 * float(np.asarray(win)[0][0]) - 1) * sign]))[0]), lead=int(round(float(lead[0][0]) * 10)) * sign, other=int(round(float(lead[1][0]) * -10)) * sign, ideas=np.argsort(-like, kind="stable")[:5].tolist(), land=land(own[0], c), then=land(own[1], 3 - c),
                like=[[int(i), round(float(like[i]), 2)] for i in np.nonzero(ok)[0]], passes=round(float(p[0][P]), 2))

class Page(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, kind, b, code=200):
        self.send_response(code); self.send_header("Content-Type", kind); self.send_header("Cache-Control", "no-store"); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def own(self): return self.headers.get("Host") in (f"127.0.0.1:{PORT}", f"localhost:{PORT}")
    def do_GET(self):
        if not self.own() or self.path != "/": return self.send("text/plain", b"", 404)
        a, b = "const LIVE=false;", "const LIVE=true;"; t = open(os.path.join(HERE, "index.html"), encoding="utf-8").read(); assert t.count(a) == 1; self.send("text/html; charset=utf-8", t.replace(a, b).encode())
    def do_POST(self):
        if not self.own() or self.path != "/look" or self.headers.get("Content-Type") != "application/json": return self.send("text/plain", b"", 403)
        try:
            q = json.loads(self.rfile.read(min(int(self.headers.get("Content-Length", 0)), 20000))); moves = [int(m) for m in q["moves"]]; given = int(q.get("given", 0))
            if len(moves) > 511 or any(not 0 <= m <= P for m in moves) or given not in (0, 2, 3, 4, 5, 6, 7, 8, 9): raise ValueError
            a = look(moves, given)
        except (ValueError, KeyError, TypeError, AssertionError): return self.send("text/plain", b"", 400)
        self.send("application/json", json.dumps(a, separators=(",", ":")).encode())

if __name__ == "__main__":
    PORT = int(os.environ.get("PORT", 8784)); show = lambda: "--open" in sys.argv and subprocess.run(["open", f"http://127.0.0.1:{PORT}"])
    try: server = ThreadingHTTPServer(("127.0.0.1", PORT), Page)
    except OSError: print(f"Something is already running at http://127.0.0.1:{PORT}, most likely this page"); show(); sys.exit()
    server.daemon_threads = True; print(f"The page is at http://127.0.0.1:{PORT}   (Ctrl C ends it)", flush=True); show()
    try: server.serve_forever()
    except KeyboardInterrupt: pass
