"""The whole screen (src/Display.hs): from the words of its 21 x 19 places to every pixel, worked out anew from what those words mean. The circuit's pictures must equal this model's, pixel for pixel.
Usage: python3 tools/display.py            random places and lands, their opposites, and real boards and mazes from design/forks/cells.js, on the Verilog
       python3 tools/display.py pictures F writes the real ones, as the circuit paints them, into the folder F"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, "tools"))
from field import Field, colours, space, turned
W, H = 800, 720
SLIM = """.##.#..##..##..##..##..#.##. ..#..##...#...#...#...#..### .##.#..#...#..#..#..#...#### ###....#...#.##....#...####. #..##..##..#####...#...#...# #####...###....#...##..#.##.
.##.#...#...###.#..##..#.##. ####...#..#...#..#...#...#.. .##.#..##..#.##.#..##..#.##. .##.#..##..#.###...#...#.##.""".split()
LETTERS = dict(zip("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ", """.###.#...##..###.#.###..##...#.###. ..#...##....#....#....#....#...###. .###.#...#....#...#...#...#...##### #####...#...#.....#.....##...#.###. ...#...##..#.#.#..#.#####...#....#. ######....####.....#....##...#.###.
..##..#...#....####.#...##...#.###. #####....#...#...#...#....#....#... .###.#...##...#.###.#...##...#.###. .###.#...##...#.####....#...#..##.. .###.#...##...#######...##...##...# ####.#...##...#####.#...##...#####.
.###.#...##....#....#....#...#.###. ####.#...##...##...##...##...#####. ######....#....####.#....#....##### ######....#....####.#....#....#.... .###.#...##....#.####...##...#.#### #...##...##...#######...##...##...#
.###...#....#....#....#....#...###. ..###...#....#....#....#.#..#..##.. #...##..#.#.#..##...#.#..#..#.#...# #....#....#....#....#....#....##### #...###.###.#.##.#.##...##...##...# #...###..##.#.##..###...##...##...#
.###.#...##...##...##...##...#.###. ####.#...##...#####.#....#....#.... .###.#...##...##...##.#.##..#..##.# ####.#...##...#####.#.#..#..#.#...# .#####....#.....###.....#....#####. #####..#....#....#....#....#....#..
#...##...##...##...##...##...#.###. #...##...##...##...##...#.#.#...#.. #...##...##...##.#.##.#.##.#.#.#.#. #...##...#.#.#...#...#.#.#...##...# #...##...#.#.#...#....#....#....#.. #####....#...#...#...#...#....#####""".split()))
def text(what, dots):                                                       # a picture of dots as a table of its pixels
    return np.array([[c == "#" for c in w] for w in what])
SLIM = text(SLIM, 4).reshape(10, 7, 4); GLYPH = np.zeros((64, 7, 5), bool); GLYPH[:36] = text(LETTERS.values(), 5).reshape(36, 7, 5)
# where every pixel lies: which place, how far from its middle; and the two columns of the wall on both sides of the square, which belong to the square's own places
X = np.arange(W); COL = np.where(X < 37, 0, np.where(X < 39, 1, np.where(X < 761, 1 + (X - 39) // 38, np.where(X < 763, 19, 20)))); I = np.where(COL == 0, X - 18, np.where(COL == 20, X - 781, X - 58 - 38 * (COL - 1)))
Y = np.arange(H); ROW = (Y + 1) // 38; J = (Y + 1) % 38 - 19; WALL = ((X >= 37) & (X < 39)) | ((X >= 761) & (X < 763))
I, J = np.broadcast_to(I, (H, W)), np.broadcast_to(J[:, None], (H, W)); WALL = np.broadcast_to(WALL, (H, W)); AT = ROW[:, None] * 21 + COL; FAR = I * I + J * J
def digit(d, u, v): ok = (u >= 0) & (u < 12) & (v >= 0) & (v < 21) & (d < 10); return ok & SLIM[np.where(ok, d, 0), np.where(ok, v, 0) // 3, np.where(ok, u, 0) // 3]
def lines_of(p):
    what = p >> 16 & 3; tens = p >> 10 & 15; ones = p >> 6 & 15; across, along, left, right, up, down = (p >> k & 1 == 1 for k in (5, 4, 3, 2, 1, 0))
    return (left & (I <= 0) | right & (I >= 0)) & (abs(J) <= across) | (up & (J <= 0) | down & (J >= 0)) & (abs(I) <= along) | (what == 0) & (tens == 0) & ((ones == 1) & (FAR <= 17) | (ones == 2) & (FAR <= 2))
def picture(places, field, you, when, white, breath=False):
    """places: 399 words. you, when: (row, column) of the four corners. white: you are White. The pixels, 720 x 800 x 3."""
    p = np.asarray(places)[AT]; ground = p >> 18 & 3; what = p >> 16 & 3; veil = p >> 14 & 3; tens = p >> 10 & 15; ones = p >> 6 & 15; left = p >> 3 & 1 == 1; right = p >> 2 & 1 == 1; line = lines_of(p)
    if breath: veil = np.where((veil == 1) & (AT % 21 == 20), 2, veil)
    base = np.where((ground == 0)[..., None], field, np.array([0, 82, 127, 173])[ground][..., None]).astype(int)
    under = np.where(line[..., None], base >> 1, base); out = under.copy()
    own = lambda w: np.where(w, 241, 14)                                    # the body of a stone, black or white
    def lay(where, grey): out[where] = np.broadcast_to(np.asarray(grey), (H, W))[where][:, None]
    def through(where, w, faint):                                           # the land under a stone of colour w that is still to come
        a = np.where(faint, 5, 3)[..., None]; g = own(w)[..., None]; mix = (under * a + g * (8 - a) + np.where(np.asarray(w), 3, 4)[..., None]) >> 3; out[where] = np.broadcast_to(mix, out.shape)[where]
    small = tens == 10; k = np.minimum(ones, 4); size = lambda rows: np.where(small, np.array(rows)[k], rows[0]); stone = (what == 1) | (what == 2); w = what == 2
    body = stone & (FAR <= size([331, 231, 148, 84, 38])); full = body & (veil == 0); see = body & (veil > 0)
    s = np.where(w, 3, -3); lay(full, own(w)); lay(full & (FAR <= 196) & ((I + s) ** 2 + (J + s) ** 2 > 240), np.where(w, 171, 84)); lay(full & (FAR > 282), np.where(w, 128, 127))
    through(see, w, veil == 2); lay(see & (FAR > size([256, 169, 100, 49, 16])), own(w))
    two = tens > 0; number = np.where(two, digit(tens, I + 13, J + 10) | digit(ones, I - 2, J + 10), (ones > 0) & digit(ones, I + 6, J + 10)) & (tens < 10); lay(body & number, own(~w)); lay(body & (tens == 11) & (FAR > 42) & (FAR <= 90), own(~w))
    u, v = I + 10, J + 14; ok = (what == 3) & (u >= 0) & (u < 20) & (v >= 0) & (v < 28); spelt = ok & GLYPH[(tens % 4) * 16 + ones, np.where(ok, v, 0) // 4, np.where(ok, u, 0) // 4]
    me = np.full((H, W), white); lay(spelt & (veil == 0), own(me)); through(spelt & (veil > 0), me, veil == 2)
    a, b = abs(I), abs(J); here = ((AT == you[0] * 21 + you[1]) & (you[0] < 19) | (AT == when[0] * 21 + when[1]) & (when[0] < 19)) & ~WALL
    lay(here & (np.maximum(a, b) <= 18) & (np.maximum(a, b) >= 14) & (np.minimum(a, b) >= 9), own(~me)); lay(here & (np.maximum(a, b) <= 17) & (np.maximum(a, b) >= 15) & (np.minimum(a, b) >= 10), own(me))
    shut = WALL & ~np.where(I < 0, left, right); out[WALL] = np.where(line[..., None], field >> 1, field)[WALL]; out[shut] = 63
    return out.astype(np.uint8)

def spots(places):                                                          # what the land hears: the stones that are there, and the lines to the right (2) and down (1)
    p = np.asarray(places).reshape(19, 21)[:, 1:20].reshape(361); what = p >> 16 & 3; return np.where((p >> 14 & 3 == 0) & (what != 3), what, 0), (p >> 2 & 1) << 1 | p & 1
def play(script):
    """script: ("paint", places), ("hear", levels, levels if the other side were next, (row, column)), ("scene", you, when, white, thinking), ("run", pictures), ("show",). The words for the bench, and the pictures the circuit must draw.
    Everything comes at the beginning of a picture. A painted page, and where the corners are, is shown from the next one on."""
    f = Field(); words = []; must = []; page = next_ = np.zeros(399, int); scene = soon = ((31, 31), (31, 31), False, False); n = 0
    def over():
        nonlocal page, scene, n; f.beat(); page = next_; scene = soon; n += 1
    for step in script:
        if step[0] == "paint": next_ = np.asarray(step[1]); words += [1, *map(int, next_)]; f.board(*spots(next_))
        elif step[0] == "hear": _, own, then, start = step; words += [2, *start, *((int(a) & 255) << 8 | int(b) & 255 for a, b in zip(own, then))]; f.hear(own, then, start)
        elif step[0] == "scene": _, you, when, white, thinks = step; soon = step[1:]; words += [3, *you, *when, int(white), int(thinks)]
        elif step[0] == "run": words += [4, step[1]]; [over() for _ in range(step[1])]
        else: words += [5]; must.append(picture(page, colours(*f.land()), *scene[:3], scene[3] and n + 1 >> 4 & 1)); over()
    return words + [0], must
def anyones(script):                                                        # what has no exact opposite: nobody's grey, on the ground between the players and in the wall; and a stone that is there, for the light on a black one lies where a white one has none; and a line, for it is always darker than the land
    page = next_ = np.zeros(399, int); out = []
    for s in script:
        if s[0] == "paint": next_ = np.asarray(s[1])
        elif s[0] == "show": out.append(WALL | ((page[AT] >> 18 & 3) == 2) | (page[AT] >> 14 & 3 == 0) & np.isin(page[AT] >> 16 & 3, (1, 2)) | lines_of(page[AT])); page = next_
        elif s[0] == "run": page = next_
    return np.array(out)
def build(T, folder=os.environ.get("DISPLAY_V") or "verilog/Display.topEntity"):
    r = subprocess.run(["verilator", "--cc", "--exe", "--build", "-j", "4", "-Wno-fatal", "-O3", "--x-assign", "fast", "--x-initial", "fast", "-CFLAGS", "-O3 -march=native", "-MAKEFLAGS", "OPT_FAST=-O3", "--top-module", "display", "--Mdir", os.path.join(T, "v"), os.path.join(HERE, "test/display.cpp"),
                        *[os.path.join(HERE, folder, f) for f in os.listdir(os.path.join(HERE, folder)) if f.endswith(".v")], "-o", "display"], capture_output=True, text=True)
    assert r.returncode == 0, r.stderr[-3000:]; return os.path.join(T, "v", "display")
def circuit(words, name, program):
    open(name + ".hex", "w").write("\n".join(f"{w:x}" for w in words) + "\n"); r = subprocess.run([program, name + ".hex", name + ".rgb"], capture_output=True, text=True); assert r.returncode == 0, r.stdout + r.stderr
    return np.fromfile(name + ".rgb", np.uint8).reshape(-1, H, W, 3)
def wild(seed, swapped=False):
    """Places, lands and corners no game ever gave. Swapped: every stone, ground and number, and who you are, turned into its opposite."""
    r = np.random.default_rng(seed); other = np.array([0, 2, 1, 3]); far = np.array([0, 3, 2, 1])
    def places():
        n = 399; full = r.choice([.02, .3, .7, 1.]); what = np.where(r.random(n) < full, r.integers(1, 4, n), 0); strip = np.isin(np.arange(n) % 21, (0, 20)); ground = np.where(strip | (r.random(n) < .05), r.integers(0, 4, n), 0)
        if swapped: what, ground = other[what], far[ground]
        tens = np.where(r.random(n) < .5, 0, r.integers(0, 12, n)); p = r.choice([.2, .6, 1.]); lines = sum((r.random(n) < p).astype(int) << k for k in range(4)); return ground << 18 | what << 16 | r.integers(0, 3, n) << 14 | tens << 10 | r.integers(0, 10, n) << 6 | (r.random(n) < .2).astype(int) << 5 | (r.random(n) < .2).astype(int) << 4 | lines
    def levels(): v = np.clip(np.round(r.normal(0, r.choice([10, 60, 200]), 361)), -128, 127).astype(int); return turned(v) if swapped else v
    def scene(): return ("scene", (int(r.integers(0, 19)), int(r.integers(1, 20))), (int(r.choice([31, 3, 18])), 0), bool(r.integers(2)) != swapped, bool(r.integers(2)))
    s = [("paint", places()), ("hear", *[levels()] * 2, (0, 0)), scene(), ("run", 170)]        # first the land comes to rest: what it was at the start has no opposite
    for k in range(3):
        stone = (31, 31) if k == 1 else tuple(int(v) for v in r.integers(0, 19, 2))
        s += [("paint", places()), scene(), ("show",), ("run", int(r.integers(1, 12))), ("show",), ("hear", levels(), levels(), stone), ("run", int(r.integers(1, 30))), ("show",), ("hear", *[levels()] * 2, stone), ("run", int(r.integers(20, 90))), ("show",)]
    return s
def real():                                                                 # what cells.js says for boards and mazes of the recorded games
    r = subprocess.run(["node", os.path.join(HERE, "tools/pages.mjs")], capture_output=True, text=True); assert r.returncode == 0, r.stderr; return json.loads(r.stdout)
def script(q): return [("paint", q["places"]), ("scene", tuple(q["you"]), tuple(q["when"]), q["white"], False)] + [("hear", q["own"], q["then"], (q["you"][0], max(0, q["you"][1] - 1)) if q["you"][0] < 19 else (9, 9)), ("run", 190), ("show",)]
if __name__ == "__main__":
    T = tempfile.mkdtemp(); program = build(T)
    if sys.argv[1:2] == ["pictures"]:
        from PIL import Image
        def one(q): w, must = play(script(q)); got = circuit(w, os.path.join(T, q["name"]), program); d = int((got[0] != must[0]).any(-1).sum()); Image.fromarray(got[0]).save(os.path.join(sys.argv[2], q["name"] + ".png")); return q["name"], d
        with ThreadPoolExecutor(4) as pool: print(*[f"{n}: {d} pixels differ from the model" for n, d in pool.map(one, real())], sep="\n"); sys.exit()
    def one(seed):
        words, must = play(wild(seed)); got = circuit(words, os.path.join(T, str(seed)), program); other = circuit(play(wild(seed, True))[0], os.path.join(T, f"{seed}s"), program)
        return len(must), sum(int((g != m).any(-1).sum()) for g, m in zip(got, must)), len(got) == len(must) == len(other), int(((other != 255 - got).any(-1) & ~anyones(wild(seed))).sum())
    def two(q): w, must = play(script(q)); got = circuit(w, os.path.join(T, q["name"]), program); return int((got[0] != must[0]).any(-1).sum())
    with ThreadPoolExecutor(4) as pool: all_ = list(pool.map(one, range(int(os.environ.get("SEEDS", 4))))); pages = [] if os.environ.get("WILD") else list(pool.map(two, real()))
    n = sum(a for a, *_ in all_); wrong = sum(b for _, b, *_ in all_); law = sum(d for *_, d in all_); many, of, greys, opposite = space(); good = all(c for _, _, c, _ in all_) and wrong == law == sum(pages) == 0 and many == of and greys == 0 and opposite
    print(f"{of} pairs of an owner and an influence have {many} colours, {greys} of them grey; {n} wild pictures of the whole screen: {wrong} pixels differ from the model, and with the players swapped {law} are not the exact opposite; {len(pages)} real boards and mazes: {sum(pages)}", "PASS" if good else "FAIL"); sys.exit(not good)
