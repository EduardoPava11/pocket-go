"""The map of the game, turn by turn (src/Hill.hs): from the words of its 32 x 32 tiles to every pixel, in whole numbers. The circuit's pictures must equal this model's, pixel for pixel.
Usage: python3 tools/hill.py              maps no game ever gave, and the real ones of design/forks/hill.js, on the Verilog
       python3 tools/hill.py pictures F   writes the real ones, as the circuit paints them, into the folder F"""
import json, math, os, subprocess, sys, tempfile
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, "tools"))
from field import colours
from letters import SMALL
W, H = 800, 720
# 18 pixels up are one line of the ruler: a lead of 3, 7, 12, 18, 25, 33, 42, 52, 63 points
UNIT, LINES = 18, [0, 3, 7, 12, 18, 25, 33, 42, 52, 63]
def points(z): k = z / UNIT; i = min(8, int(k)); return LINES[i] + (LINES[i+1] - LINES[i]) * (k - i)
def height(tenths): a = min(63, abs(tenths) / 10); i = next(i for i in range(9) if a <= LINES[i+1]); k = i + (a - LINES[i]) / (LINES[i+1] - LINES[i]); return int(math.floor(k * UNIT + .5)) * (1 if tenths >= 0 else -1)
UP = [round(127 * math.tanh(points(z + .5) / 9)) for z in range(256)]; LEVEL = np.array([-1 - v for v in UP[::-1]] + UP)                    # whose a height is: -256 to 255
MARK = np.array([2 if z in (-1, 0) else 1 if z % UNIT == 0 else 0 for z in range(-256, 256)])                                         # the lines of the ruler on the walls; the strong one is an even game
FADE = np.array([0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 13, 14, 15] + [16] * 16)                                                   # a wall goes down into the ground
# half the width, in every row, of what lies on a tile: a stone, and from row 34 on the arrow before it. First its top, then all of it
def oval(r, k): t = (r - 10.5 - k) / 9.6; return round(19 * math.sqrt(1 - t * t)) if abs(t) < 1 else 0
SHAPE = np.array([(oval(r, 0), max(oval(r, k / 2) for k in range(11))) for r in range(32)] + [(0, 0)] * 2 + [(max(0, p - 2) if p < 18 else 0, p + 1) for p in range(20)] + [(0, 0)] * 10)
GROUND, DARK, MINE, TONES = 173, 60, np.array([0, 131, 240]), np.array([70, 14, 185, 241])
def word(high, solid=True, stone=0, veil=False, better=0, glass=0, here=False, near=False): return (int(solid) << 19 | int(near) << 18 | (high & 511) << 9 | stone << 7 | int(veil) << 6 | better) << 10 | glass << 2 | int(here) << 1
def parts(w): a = w >> 10; h = a >> 9 & 511; return a >> 19 & 1, a >> 18 & 1, h - 512 * (h > 255), a >> 7 & 3, a >> 6 & 1, a & 63, w >> 2 & 255, w >> 1 & 1
def blend(a, b, k): return a + ((b - a) * k[..., None] >> 4)
def picture(tiles, right, camera, white, bob=0, first=0):
    """tiles: 1,024 words of 30 bits, tile (c, d) at c * 32 + d // 2, for c and d both even or both odd. Its back corner lies at x = 32 c - right, y = 16 d - its height - camera, and it is turn first + (c + d) / 2"""
    y = np.arange(H)[:, None]; x = np.arange(32)[None, :]; out = np.zeros((H, 26 * 32, 3), int)
    for s in range(26):
        at, high, what, over, tenth = (np.zeros((H, 32), int) for _ in range(5)); stays = np.zeros((H, 32), bool)            # what: 0 the sky, 1 the top of a tile, 2 its wall. stays: nothing in front may hide it
        for d in range(64):
            half = (d ^ s) & 1 == 0; column = s if half else s + 1; w = int(tiles[column % 32 * 32 + (d >> 1)])               # the right half of a tile, or the left one of the next column
            if not w: continue
            solid, near, h, stone, veil, better, glass, here = parts(w); turn = (first + (column + d >> 1)) % 1000; free = (near == 1) | ~stays; m = 31 - x if half else x; k = 31 - m; r = y + camera + h - 16 * d; g = r if solid else r + glass
            top = lambda r: (r >= 0) & (m >= 31 - 2 * r); wall = lambda r: (r >= 16) & (m <= 2 * (r - 16)); drawn = np.zeros((H, 32), bool)    # from which pixel on the tile is there, and from which on it is its wall
            c = top(r) & (r < 160) & (solid == 1) & free; what = np.where(c, np.where(wall(r), 2, 1), what); at = np.where(c, d, at); high = np.where(c, h, high); tenth = np.where(c, turn % 10 == 0, tenth); over = np.where(c, 0, over)
            if glass and not solid:
                edge = top(g) & ~top(g - 1) | wall(g) & ~wall(g - 1) | wall(g) & ((m == 0) | (m == 31)) | wall(r + 1); drawn = top(g) & ~wall(r) & ~stays; over = np.where(drawn, np.where(edge, 3, np.where(wall(g), 1, 2)), over)
            arrow = g >= 32; i = np.where(arrow, g - bob, g); ok = (i >= 0) & (i < 64) & np.where(arrow, here == 1, stone > 0) & free; i = np.clip(i, 0, 63); a, b = ok & (k < SHAPE[i, 0]), ok & (k < SHAPE[i, 1]); pale = (stone == 2) != white
            over = np.where(a, np.where(arrow, 9, 9 + 2 * pale + 4 * veil), np.where(b, np.where(arrow, 11, 8 + 2 * pale + 4 * veil), over))
            if stone:                                                                                                       # its number: which turn it is, or how much better than the one that was played
                n = [int(v) for v in str(turn)] if solid else [10] + [int(v) for v in str(better)]; p = 4 * len(n) + (x if half else x - 32); ok = a & (g >= 3) & (g < 19) & (p >= 0) & (p < 8 * len(n)); p = np.clip(p, 0, 8 * len(n) - 1)
                ink = np.where(ok, SMALL[np.array(n)[p >> 3], np.clip(g - 3, 0, 15), p & 7], 0); over = np.where(ink > 0, 8 + 2 * (pale ^ (ink > 1)) + (ink > 2), over)
            drawn |= a | b; stays = np.where(c | drawn, (near == 1) & (a | b | c & ~wall(r)), stays)                              # glass may be hidden
        # and what the pixel shows, for Black; White sees the opposite. The ground has a line between two turns, and every tenth turn is darker
        half = (at ^ s) & 1 == 0; m = np.where(half, 31 - x, x); low = y + camera - 16 * at - 16 - (m >> 1); deep = low + high; z = np.clip(np.where(what == 2, ~low, high), -256, 255) + 256; v = what == 2
        o = LEVEL[z]; c = colours(o, (o >> 1) - (o >> 5)).astype(int); c = np.where((what == 0)[..., None], GROUND, c)
        c = blend(c, DARK, np.where(v, np.where(half, 4, 8) + 2 * MARK[z], np.where(what == 1, 5 * (~half & (deep == -m)) + 3 * tenth, 0))); c = blend(c, GROUND, np.where(v, FADE[np.clip(deep >> 3, 0, 31)], 0))
        c = blend(c, MINE, np.array([0, 5, 7, 12] + [0] * 12)[over]); c = blend(c, TONES[over & 3][..., None], np.array([0] * 8 + [16] * 4 + [8] * 4)[over])
        out[:, s * 32:s * 32 + 32] = c
    out = out[:, right:right + W]; return (255 - out if white else out).astype(np.uint8)
def look(right, camera, white, bob=0, first=0): n = first % 1000; return (n // 100 << 8 | n // 10 % 10 << 4 | n % 10) << 18 | right << 13 | camera << 3 | int(white) << 2 | bob
def build(T, folder=os.environ.get("HILL_V") or os.path.join(HERE, "verilog/Hill.topEntity")):
    r = subprocess.run(["verilator", "--cc", "--exe", "--build", "-j", "4", "-Wno-fatal", "-O3", "--x-assign", "fast", "--x-initial", "fast", "-CFLAGS", "-O3 -march=native", "-MAKEFLAGS", "OPT_FAST=-O3", "--top-module", "hill", "--Mdir", os.path.join(T, "v"),
                        os.path.join(HERE, "test/hill.cpp"), *[os.path.join(folder, f) for f in os.listdir(folder) if f.endswith(".v")], "-o", "hill"], capture_output=True, text=True)
    assert r.returncode == 0, r.stderr[-3000:]; return os.path.join(T, "v", "hill")
def circuit(hills, name, program, cuts=1):                                  # hills: [(tiles, right, camera, white, bob, first)]. cuts: the picture is painted in so many pieces, each by itself
    open(name + ".hex", "w").write("\n".join(f"{v:x}" for t, *l in hills for v in (*(int(x) for x in t), look(*l))) + "\n")
    r = subprocess.run([program, name + ".hex", name + ".rgb", str(cuts)], capture_output=True, text=True); assert r.returncode == 0, r.stdout + r.stderr; return np.fromfile(name + ".rgb", np.uint8).reshape(-1, H, W, 3)
def real():                                                                 # the recorded games, as design/forks/hill.js lays them out
    q = json.loads(subprocess.run(["node", os.path.join(HERE, "tools/hills.mjs")], capture_output=True, text=True, check=True).stdout); return [h["name"] for h in q], [(np.array(h["tiles"]), h["across"], h["camera"], h["white"], i % 4, h["first"]) for i, h in enumerate(q)]
def wild(seed):                                                             # tiles no game ever gave
    r = np.random.default_rng(seed); out = []
    for _ in range(3):
        full = r.choice([.03, .2, .6, 1.]); far = r.choice([20, 120, 255]); t = np.zeros(1024, int); me = int(r.integers(1024))
        for i in range(1024):
            if r.random() > full and i != me: continue
            solid = r.random() < .7
            t[i] = word(int(r.integers(-far, far + 1)), solid, int(r.integers(0, 3)), r.random() < .3, int(r.integers(0, 64)), 0 if solid else min(int(r.integers(1, 256)), int(r.choice([30, 255]))), i == me, r.random() < .15)
        out.append((t, int(r.integers(0, 32)), int(r.integers(0, 600)), bool(r.integers(2)), int(r.integers(0, 4)), int(r.choice([-40, 0, 77, 480, r.integers(-60, 400)]))))
    return out
if __name__ == "__main__":
    from concurrent.futures import ThreadPoolExecutor
    T = tempfile.mkdtemp(); program = build(T); names, games = real()
    if sys.argv[1:2] == ["pictures"]:
        from PIL import Image
        os.makedirs(sys.argv[2], exist_ok=True); [Image.fromarray(p).save(os.path.join(sys.argv[2], n + ".png")) for n, p in zip(names, circuit(games, os.path.join(T, "all"), program))]; print(len(names), "pictures in", sys.argv[2]); sys.exit()
    def one(job): name, h, cuts = job; got = circuit(h, os.path.join(T, name), program, cuts); return len(h) == len(got), sum(int((g != picture(*q)).any(-1).sum()) for g, q in zip(got, h)), len(h)
    def say(what, jobs):
        with ThreadPoolExecutor(6) as pool: all_ = list(pool.map(one, jobs))
        good = all(a and not w for a, w, _ in all_); print(f"{sum(n for *_, n in all_)} {what}: {sum(w for _, w, _ in all_)} pixels differ from the model", "PASS" if good else "FAIL", flush=True); return good
    good = [say("maps of recorded games", [(n, [g], 1 + 5 * (i % 2)) for i, (n, g) in enumerate(zip(names, games))]), say("maps no game ever gave", [(f"wild{s}", wild(s), 1 + 5 * (s % 2)) for s in range(int(os.environ.get("SEEDS", 6)))])]
    sys.exit(not all(good))
