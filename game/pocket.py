"""The Pocket in your browser: its screen, its buttons, and behind them the circuits of the game. This program knows no Go either.
It passes the buttons to them, shows the pictures they draw, and works out the network's numbers when they ask.
Only this Mac can reach it (127.0.0.1)."""
import json, os, pickle, struct, subprocess, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.dirname(HERE); sys.path.insert(0, os.path.join(TOP, "tools")); P = 361
NAMES = dict(up=0, down=1, left=2, right=3, a=4, b=5, x=6, y=7, l=8, r=9, select=14, start=15)

class Network:
    """KataGo's 19 x 19 network in the circuit's own whole numbers: the numbers it gives are the ones the circuit writes."""
    def __init__(self):
        import numpy, katago; self.np, self.k = numpy, katago; keep = os.path.join(TOP, "dist-game", "network19.pkl"); src = os.path.join(TOP, "tools", "katago.py")
        if not os.path.exists(keep) or os.path.getmtime(keep) < os.path.getmtime(src):
            print("Preparing the network, once (half a minute)", flush=True); k = katago; k.torch.manual_seed(1); net = k.network()
            made = k.build(net, k.ranges(net)); new = f"{keep}.{os.getpid()}"; pickle.dump(made, open(new, "wb")); os.replace(new, keep)     # its own file: two may prepare at once
        self.prog, _ = pickle.load(open(keep, "rb"))
    def look(self, planes, nums):                           # what the circuit reads from its answers: pass, 361 moves, 361 owners, win, loss, lead
        np = self.np; s = np.frombuffer(planes, np.uint8).reshape(1, 22, 19, 19).astype(np.float32); g = np.frombuffer(nums, "<i2").reshape(1, 19).astype(np.float32) / 4096
        T = np.asarray(self.k.machine(self.prog, s, g)[0]).reshape(-1, P); return np.concatenate([T[0][:1], T[6], T[12], T[18][:1], T[19][:1], T[22][:1]]).astype("<i2").tobytes()

class Circuit:
    """The circuits, a picture at a time. screens: so many screen circuits draw in turn, if somebody watches. Each needs a fifth of a second for a picture on this Mac, because it does every tick
    of the chip: seven of them show 30 pictures a second"""
    def __init__(self, screens=1): self.p = subprocess.Popen([os.environ.get("POCKET") or os.path.join(TOP, "dist-game", "pocket"), str(screens)], stdin=subprocess.PIPE, stdout=subprocess.PIPE); self.colours = None; self.open = self.still = 0; self.waits = False
    def picture(self, held=0, how=b"b"):                    # a sixtieth of a second with these buttons held: the board to look at, if there is one, and is there a new picture
        self.p.stdin.write(how + struct.pack("<H", held)); self.p.stdin.flush(); ask = None; new = False; read = self.p.stdout.read
        while True:
            c = read(1)
            if c == b"L": ask = (read(22 * P), read(38))
            elif c == b"F": self.drawn = struct.unpack("<i", read(4))[0]; self.colours = read(1728000); new = True
            elif c == b".": self.open, self.still, waits = struct.unpack("<3i", read(12)); self.waits = bool(waits); return ask, new
            else: raise EOFError("the circuit stopped")
    def answer(self, a): self.p.stdin.write(b"a" + a)
    def close(self): self.p.kill(); self.p.wait()

class Pocket(threading.Thread):
    def __init__(self): super().__init__(daemon=True); self.net = Network(); self.circuit = Circuit(max(3, (os.cpu_count() or 6) // 2)); self.held = self.tapped = self.turn = 0; self.new = threading.Condition(); self.trouble = None; self.start()
    def keys(self, held): self.tapped |= held; self.held = held                  # a short tap still counts for one picture
    def run(self):
        reply = []
        def look(ask): reply.append(self.net.look(*ask))
        try:
            while True:
                t = time.time(); h = self.held | self.tapped; self.tapped = 0
                if reply: self.circuit.answer(reply.pop())
                ask, new = self.circuit.picture(h, b"c")
                if ask: threading.Thread(target=look, args=(ask,), daemon=True).start()
                if new:
                    with self.new: self.turn += 1; self.new.notify_all()
                time.sleep(max(0, 1 / 60 - (time.time() - t)))
        except (EOFError, OSError) as e:
            with self.new: self.trouble = str(e); self.new.notify_all()

class Page(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def head(self, kind, n=None, code=200):
        self.send_response(code); self.send_header("Content-Type", kind); self.send_header("Cache-Control", "no-store")
        if n is not None: self.send_header("Content-Length", str(n))
        self.end_headers()
    def own(self): return self.headers.get("Host") in (f"127.0.0.1:{PORT}", f"localhost:{PORT}")
    def do_GET(self):
        if not self.own(): return self.head("text/plain", 0, 403)
        if self.path == "/": b = open(os.path.join(HERE, "pocket.html"), "rb").read(); self.head("text/html; charset=utf-8", len(b)); return self.wfile.write(b)
        if self.path != "/screen": return self.head("text/plain", 0, 404)
        self.head("application/octet-stream"); seen = 0       # nothing is sent before the first picture is drawn
        try:
            while not pocket.trouble:                       # every new picture, as it is drawn
                with pocket.new:
                    if pocket.turn == seen: pocket.new.wait(5)
                    if pocket.turn == seen: continue
                    seen = pocket.turn; b = pocket.circuit.colours
                self.wfile.write(b)
        except OSError: pass
    def do_POST(self):
        if not self.own() or self.path != "/keys" or self.headers.get("Content-Type") != "application/json": return self.head("text/plain", 0, 403)
        try: q = json.loads(self.rfile.read(min(int(self.headers.get("Content-Length", 0)), 300))); held = sum(1 << NAMES[k] for k in set(q))
        except (ValueError, KeyError, TypeError): return self.head("text/plain", 0, 400)
        pocket.keys(held); self.head("text/plain", 0)

if __name__ == "__main__":
    PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8782; show = lambda: "--open" in sys.argv and subprocess.run(["open", f"http://127.0.0.1:{PORT}"])
    try: server = ThreadingHTTPServer(("127.0.0.1", PORT), Page)
    except OSError: print(f"Something is already running at http://127.0.0.1:{PORT}, most likely this game. To use another door: PORT=8783 sh pocket.sh"); show(); sys.exit()
    server.daemon_threads = True; pocket = Pocket(); print(f"The Pocket is at http://127.0.0.1:{PORT}   (Ctrl C ends the game)", flush=True); show()
    try: server.serve_forever()
    except KeyboardInterrupt: pass
    finally: pocket.circuit.close()
