"""A draft of the game's buttons and menu, to press and change. It is plain software, not the circuit: the page plays by the rules and draws the
screen, and this program answers one question, "what do you see on this board?", with KataGo's 19 x 19 network in the circuit's whole numbers.
Run: sh design/draft.sh      Only this Mac can reach it (127.0.0.1)."""
import atexit, ctypes, json, os, pickle, subprocess, sys, threading, time, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.dirname(os.path.dirname(HERE)); sys.path[:0] = [os.path.join(TOP, "tools"), os.path.join(TOP, "game")]; os.chdir(TOP)
import numpy as np, pocket
pocket.Network()                                            # makes the prepared network once, if it is not there yet
import katago as k; from board import goban
P = 361; PROG, SO = pickle.load(open(os.path.join(TOP, "dist-game", "network19.pkl"), "rb")); lock = threading.Lock()

def count(b, own):                                          # points owned, Black's less White's. A point with a stone on it always belongs to somebody: there the side the network leans to is enough
    sure = np.where(np.array(b.g).reshape(-1) == 0, .5, 0); return int((own > sure).sum()) - int((own < -sure).sum())
def look(moves, c, given=0):                                # moves: [colour, point] with -1 for a pass; c: who is to move; given: handicap stones
    b = k.given(given); [b.play(q, None if m < 0 else (m % 19, m // 19)) for q, m in moves]
    with lock:
        S, G = k.features(b, c); (p, w, lead, _, own), _, _ = k.play(PROG, SO, S[None].astype(np.float32), G[None].astype(np.float32)); allowed = k.legal(b, c)[:P]; lost = k.ladder(b.moves)[0]
    sign = 1 if c == 1 else -1; f = np.where(allowed, p[0][:P], -1e9); order = np.argsort(-f, kind="stable")[:int(allowed.sum())]; own = own[0] * sign
    return dict(order=order.tolist(), like=[round(float(f[i] - f[order[0]]), 2) for i in order], passes=bool(not len(order) or p[0][P] > f[order[0]]), land="".join("1" if v > .5 else "2" if v < -.5 else "0" for v in own), points=count(b, own),
                lead=round(float(lead[0][0]) * sign, 1), win=round(float(w[0][0] if c == 1 else w[0][1]), 3), caught=[i for i in range(P) if lost >> i & 1])

def example(path, n=130, slips=(30, 58, 92), fork=76):       # a game to look at before there is one of yours: Black slips three times, and at another board a second way is tried
    r = np.random.default_rng(5); nodes = [dict(p=-1, c=2, m=-1)]; line = []; at = 0
    def add(c, m, p): nodes.append(dict(p=p, c=c, m=int(m))); return len(nodes) - 1
    for t in range(n):
        c = 1 + t % 2; a = look(line, c); nodes[at].update(lead=a["lead"], win=a["win"]); m = a["order"][int(r.integers(50, 110))] if t in slips else a["order"][int(r.integers(0, 2))] if t < 20 else a["order"][0]
        if t == fork: way = (at, list(line), a["order"][1])
        line.append([c, m]); at = add(c, m, at)
    a = look(line, 1 + n % 2); nodes[at].update(lead=a["lead"], win=a["win"]); end = at; at, line, m = way
    for t in range(9):
        c = 1 + len(line) % 2; line.append([c, m]); at = add(c, m, at); a = look(line, 3 - c); nodes[at].update(lead=a["lead"], win=a["win"]); m = a["order"][0]
    json.dump(dict(name="EXAMPLE", you=1, level=5, nodes=nodes, cur=end, ended=True), open(path, "w"), separators=(",", ":"))

def screens():                                              # this Mac's screens: size in points, and width in millimetres, to show the handheld at its real size
    class Two(ctypes.Structure): _fields_ = [("w", ctypes.c_double), ("h", ctypes.c_double)]
    class Four(ctypes.Structure): _fields_ = [("x", ctypes.c_double), ("y", ctypes.c_double), ("w", ctypes.c_double), ("h", ctypes.c_double)]
    g = ctypes.CDLL("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics"); g.CGDisplayScreenSize.restype = Two; g.CGDisplayBounds.restype = Four
    g.CGDisplayScreenSize.argtypes = g.CGDisplayBounds.argtypes = [ctypes.c_uint32]; ids = (ctypes.c_uint32 * 8)(); n = ctypes.c_uint32(); g.CGGetActiveDisplayList(8, ids, ctypes.byref(n)); out = []
    for i in ids[:n.value]:
        a, b = g.CGDisplayScreenSize(i), g.CGDisplayBounds(i)
        if a.w > 0: out.append(dict(w=b.w, h=b.h, mm=a.w))
    return out

SECOND = os.environ.get("CIRCUIT_PORT", "8782"); CIRCUIT = "http://127.0.0.1:" + SECOND; starting = threading.Lock(); child = []
def circuit():                                              # the game from the Verilog (pocket.sh). Started once, when it is first asked for, unless it runs already
    def up():
        try: return urllib.request.urlopen(CIRCUIT, timeout=2).status == 200
        except OSError: return False
    with starting:
        if up(): return True
        if not child or child[-1].poll() is not None: child.append(subprocess.Popen(["sh", os.path.join(TOP, "pocket.sh"), "quiet"], env=dict(os.environ, PORT=SECOND))); atexit.register(child[-1].terminate)
        for _ in range(600):
            if up(): return True
            if child[-1].poll() is not None: return False
            time.sleep(.25)
        return False

class Page(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, kind, b, code=200):
        self.send_response(code); self.send_header("Content-Type", kind); self.send_header("Cache-Control", "no-store"); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def own(self): return self.headers.get("Host") in (f"127.0.0.1:{PORT}", f"localhost:{PORT}")
    def do_GET(self):
        if self.own() and self.path == "/screens": return self.send("application/json", json.dumps(screens()).encode())
        if self.own() and self.path == "/circuit/screen":
            if not circuit(): return self.send("text/plain", b"", 503)
            self.send_response(200); self.send_header("Content-Type", "application/octet-stream"); self.send_header("Cache-Control", "no-store"); self.end_headers()
            try:
                with urllib.request.urlopen(CIRCUIT + "/screen") as r:
                    while b := r.read1(65536): self.wfile.write(b)
            except OSError: pass
            return
        f = {"/": ("draft.html", "text/html; charset=utf-8"), "/example": ("example.json", "application/json")}.get(self.path)
        self.send(f[1], open(os.path.join(HERE, f[0]), "rb").read()) if self.own() and f else self.send("text/plain", b"", 404)
    def do_POST(self):
        if self.own() and self.path == "/circuit/keys" and self.headers.get("Content-Type") == "application/json":
            b = self.rfile.read(min(int(self.headers.get("Content-Length", 0)), 300))
            try: urllib.request.urlopen(urllib.request.Request(CIRCUIT + "/keys", b, {"Content-Type": "application/json"}), timeout=5); return self.send("text/plain", b"")
            except OSError: return self.send("text/plain", b"", 503)
        if not self.own() or self.path != "/look" or self.headers.get("Content-Type") != "application/json": return self.send("text/plain", b"", 403)
        try:
            q = json.loads(self.rfile.read(min(int(self.headers.get("Content-Length", 0)), 20000))); moves = [(int(c), int(m)) for c, m in q["moves"]]
            if len(moves) > 600 or any(c not in (1, 2) or not -1 <= m < P for c, m in moves) or q["next"] not in (1, 2) or q.get("given", 0) not in (0, 2, 3, 4, 5, 6, 7, 8, 9): raise ValueError
            a = look(moves, q["next"], q.get("given", 0))
        except (ValueError, KeyError, TypeError, AssertionError): return self.send("text/plain", b"", 400)
        self.send("application/json", json.dumps(a).encode())

if __name__ == "__main__":
    ex = os.path.join(HERE, "example.json")
    if not os.path.exists(ex): print("Playing the example game, once", flush=True); example(ex)
    PORT = int(os.environ.get("PORT", 8783)); show = lambda: "--open" in sys.argv and subprocess.run(["open", f"http://127.0.0.1:{PORT}"])
    try: server = ThreadingHTTPServer(("127.0.0.1", PORT), Page)
    except OSError: print(f"Something is already running at http://127.0.0.1:{PORT}, most likely this draft"); show(); sys.exit()
    server.daemon_threads = True; print(f"The draft is at http://127.0.0.1:{PORT}   (Ctrl C ends it)", flush=True); show()
    try: server.serve_forever()
    except KeyboardInterrupt: pass
    finally: [c.terminate() for c in child]
