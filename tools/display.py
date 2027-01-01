"""The whole screen (src/Display.hs): from the words of its 21 x 19 places to every pixel, worked out anew from what those words mean. The circuit's pictures must equal this model's, pixel for pixel.
Usage: python3 tools/display.py            random places and lands, their opposites, and real boards and mazes from design/forks/cells.js, on the Verilog
       python3 tools/display.py pictures F writes the real ones, as the circuit paints them, into the folder F"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, "tools"))
from field import Field, colours, space, turned
W, H = 800, 720
from letters import DIGITS, LETTERS
# where every pixel lies: which place, how far from its middle; and the two columns of the wall on both sides of the square, which belong to the square's own places
X = np.arange(W); COL = np.where(X < 37, 0, np.where(X < 39, 1, np.where(X < 761, 1 + (X - 39) // 38, np.where(X < 763, 19, 20)))); I = np.where(COL == 0, X - 18, np.where(COL == 20, X - 781, X - 58 - 38 * (COL - 1)))
Y = np.arange(H); ROW = (Y + 1) // 38; J = (Y + 1) % 38 - 19; WALL = ((X >= 37) & (X < 39)) | ((X >= 761) & (X < 763))
I, J = np.broadcast_to(I, (H, W)), np.broadcast_to(J[:, None], (H, W)); WALL = np.broadcast_to(WALL, (H, W)); AT = ROW[:, None] * 21 + COL; FAR = I * I + J * J
def parts(p):                                                               # what the bits of a place mean
    what, veil, tens, ones, room = p >> 16 & 3, p >> 14 & 3, p >> 10 & 15, p >> 6 & 15, p >> 5 & 1 == 1; ways = [p >> k & 1 == 1 for k in (3, 2, 1, 0)]; return p >> 18 & 3, what, veil, tens, ones, room, ways
def lines_of(p):                                                            # on the board a line goes on to its neighbours and a star is a small square; in a room only your thread is drawn, three pixels strong
    _, what, _, tens, ones, room, ways = parts(p); left, right, up, down = (np.where(room, (what == 0) & (tens >> k & 1 == 1), w) for k, w in zip((3, 2, 1, 0), ways)); thin = np.where(room, 1, 0)
    return (left & (I <= 0) | right & (I >= 0)) & (abs(J) <= thin) | (up & (J <= 0) | down & (J >= 0)) & (abs(I) <= thin) | ~room & (what == 0) & (tens == 0) & (ones == 1) & (FAR <= 17)
def ink(table, which, u, v, here):                                          # how much of a pixel the pen covers, in thirds
    ok = here & (u >= 0) & (u < table.shape[2]) & (v >= 0) & (v < 32) & (which < len(table)); return np.where(ok, table[np.where(ok, which, 0), np.where(ok, v, 0), np.where(ok, u, 0)], 0)
SIDE = (COL % 20 == 0) | WALL[0]; RIGHT = X >= 400                          # the two strips beside the board, each with two pixels of its edge
def tells(rows): return (rows[np.arange(H)[:, None] + H * RIGHT] > 0) & SIDE    # where they tell the game instead of the places. rows: 2 x 720, yours first: 0 nothing, 1 the player's own, 2 a line, 3 a line still to come (src/Sides.hs)
def sides(out, rows, white, breath, ink, soft):
    """A strip is a player: its own colour, cut by lines in the other one's. ink: the number in it, in thirds; soft: that is still to come"""
    what = rows[np.arange(H)[:, None] + H * RIGHT]; what = np.where(WALL, np.where(breath & RIGHT, 3, 1), what); part = np.where(what == 2, 8, np.where(what == 3, 3, 0))    # so many eighths are the other player's
    grey = np.where(part == 8, 241, (14 * (8 - part) + 241 * part + np.where(part > 0, 3, 0)) >> 3); pen = np.where(WALL, 0, ink); grey = np.where(pen > 0, np.where(soft, np.array([0, 42, 71, 99])[pen], np.array([0, 90, 165, 241])[pen]), grey)
    where = tells(rows); out[where] = np.where(white ^ RIGHT, 255 - grey, grey)[where][:, None]
def picture(places, field, you, when, white, breath=False, rows=np.zeros(2 * H, int)):
    """places: 399 words. you, when: (row, column) of the four corners. white: you are White. rows: what the strips tell. The pixels, 720 x 800 x 3."""
    p = np.asarray(places)[AT]; ground, what, veil, tens, ones, room, (left, right, up, down) = parts(p); line = lines_of(p)
    if breath: veil = np.where((veil == 1) & (AT % 21 == 20), 2, veil)
    base = np.where((ground == 0)[..., None], field, np.array([0, 82, 127, 173])[ground][..., None]).astype(int)
    under = np.where(line[..., None], base >> 1, base); out = under.copy()
    own = lambda w: np.where(w, 241, 14)                                    # the body of a stone, black or white
    def lay(where, grey): out[where] = np.broadcast_to(np.asarray(grey), (H, W))[where][:, None]
    def through(where, w, faint):                                           # the land under something of colour w that is still to come
        a = np.where(faint, 5, 3)[..., None]; g = own(w)[..., None]; mix = (under * a + g * (8 - a) + np.where(np.asarray(w), 3, 4)[..., None]) >> 3; out[where] = np.broadcast_to(mix, out.shape)[where]
    # a room: three pixels of wall where no line goes on, and in its corners; rock where no line goes at all. The rock has the computer's colour, the walls have yours
    inner = room & (what != 3); a, b, c, d = I < -16, I > 15, J < -16, J > 15; lay(inner & (a & ~left | b & ~right | c & ~up | d & ~down | (a | b) & (c | d)), 195 if white else 60); lay(inner & ~(left | right | up | down), 82 if white else 173)
    small = tens == 10; k = np.minimum(ones, 4); size = lambda rows: np.where(small, np.array(rows)[k], rows[0]); stone = (what == 1) | (what == 2); w = what == 2
    body = stone & (FAR <= size([331, 231, 148, 84, 38])); full = body & (veil == 0); see = body & (veil > 0)
    s = np.where(w, 3, -3); lay(full, own(w)); lay(full & (FAR <= 196) & ((I + s) ** 2 + (J + s) ** 2 > 240), np.where(w, 171, 84)); lay(full & (FAR > 282), np.where(w, 128, 127))
    through(see, w, veil == 2); lay(see & (FAR > size([256, 169, 100, 49, 16])), own(w))
    two = tens > 0; n = np.where(two, np.maximum(ink(DIGITS, tens, I + 11, J + 16, I < 0), ink(DIGITS, ones, I - 1, J + 16, I > 0)), ink(DIGITS, ones, I + 5, J + 16, ones > 0)); n = np.where(tens < 10, n, 0); pen, n = n, np.where(body, n, 0)
    lay(n > 0, np.where(w, np.array([0, 165, 90, 14])[n], np.array([0, 90, 165, 241])[n])); lay(body & (tens == 11) & (FAR > 42) & (FAR <= 90), own(~w))
    n = np.where((what == 3) & ~WALL, ink(LETTERS, (tens % 2) * 16 + ones, I + 10, J + 16, True), 0) - (veil > 0); me = np.full((H, W), white); lay(n == 3, own(me)); through((n == 2) & (veil == 0), me, False); through(n == 1, me, True)
    through((n == 2) & (veil > 0), me, veil == 2)
    a, b = abs(I), abs(J); here = ((AT == you[0] * 21 + you[1]) & (you[0] < 19) | (AT == when[0] * 21 + when[1]) & (when[0] < 19)) & ~WALL
    lay(here & (np.maximum(a, b) <= 18) & (np.maximum(a, b) >= 14) & (np.minimum(a, b) >= 9), own(~me)); lay(here & (np.maximum(a, b) <= 17) & (np.maximum(a, b) >= 15) & (np.minimum(a, b) >= 10), own(me))
    frame = WALL & ~room; out[frame] = np.where(line[..., None], field >> 1, field)[frame]; out[frame & ~np.where(I < 0, left, right)] = 63
    sides(out, np.asarray(rows), white, breath, pen, veil > 0)
    return out.astype(np.uint8)

def spots(places):                                                          # what the land hears: the stones that are there, and the lines to the right (2) and down (1)
    p = np.asarray(places).reshape(19, 21)[:, 1:20].reshape(361); what = p >> 16 & 3; return np.where((p >> 14 & 3 == 0) & (what != 3), what, 0), (p >> 2 & 1) << 1 | p & 1
def orders(script):
    """script: ("paint", places, rows of the strips), ("hear", levels, levels if the other side were next, (row, column)), ("scene", you, when, white, thinking), ("run", pictures), ("show",). The same in words, for the bench."""
    out = []
    for step in script:
        if step[0] == "paint": out += [1, *map(int, step[1]), *map(int, step[2])]
        elif step[0] == "hear": out += [2, *step[3], *((int(a) & 255) << 8 | int(b) & 255 for a, b in zip(step[1], step[2]))]
        elif step[0] == "scene": out += [3, *step[1], *step[2], int(step[3]), int(step[4])]
        else: out += [4, step[1]] if step[0] == "run" else [5]
    return out + [0]
def play(script):
    """The words of a script, and the pictures the circuit must draw. Everything comes at the beginning of a picture. A painted page, and where the corners are, is shown from the next one on."""
    f = Field(); must = []; page = next_ = (np.zeros(399, int), np.zeros(2 * H, int)); scene = soon = ((31, 31), (31, 31), False, False); n = 0
    def over():
        nonlocal page, scene, n; f.beat(); page = next_; scene = soon; n += 1
    for step in script:
        if step[0] == "paint": next_ = tuple(map(np.asarray, step[1:])); f.board(*spots(next_[0]))
        elif step[0] == "hear": f.hear(*step[1:])
        elif step[0] == "scene": soon = step[1:]
        elif step[0] == "run": [over() for _ in range(step[1])]
        else: must.append(picture(page[0], colours(*f.land()), *scene[:3], scene[3] and n + 1 >> 4 & 1, page[1])); over()
    return orders(script), must
def anyones(script):                                                        # what has no exact opposite: nobody's grey, on the ground between the players and in the wall; and a stone that is there, for the light on a black one lies where a white one has none; and a line, for it is always darker than the land
    page = next_ = (np.zeros(399, int), np.zeros(2 * H, int)); out = []
    for s in script:
        if s[0] == "paint": next_ = tuple(map(np.asarray, s[1:]))
        elif s[0] == "show": p = page[0][AT]; out.append((WALL | (p >> 18 & 3 == 2) | (p >> 14 & 3 == 0) & np.isin(p >> 16 & 3, (1, 2)) | lines_of(p)) & ~tells(page[1])); page = next_     # but the strips have one, everywhere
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
    page = [None]
    def places():
        n = 399; full = r.choice([.02, .3, .7, 1.]); what = np.where(r.random(n) < full, r.integers(1, 4, n), 0); strip = np.isin(np.arange(n) % 21, (0, 20)); ground = np.where(strip | (r.random(n) < .05), r.integers(0, 4, n), 0)
        if swapped: what, ground = other[what], far[ground]
        room = (r.random(n) < r.choice([0., .5, 1.])).astype(int); tens = np.where(r.random(n) < .5, 0, r.choice([*range(12), 10, 10, 11, 11], n)); p = r.choice([.2, .6, 1.]); lines = sum((r.random(n) < p).astype(int) << k for k in range(4))
        page[0] = ground << 18 | what << 16 | r.integers(0, 3, n) << 14 | tens << 10 | r.integers(0, 10, n) << 6 | room << 5 | r.integers(0, 2, n) << 4 | lines; return page[0]
    def levels(): v = np.clip(np.round(r.normal(0, r.choice([10, 60, 200]), 361)), -128, 127).astype(int); return turned(v) if swapped else v
    def here():                                                             # every second time on a stone that is there
        stones = [i for i in np.nonzero(np.isin(page[0] >> 16 & 3, (1, 2)) & (page[0] >> 14 & 3 == 0))[0] if 0 < i % 21 < 20]; i = stones[r.integers(len(stones))] if stones and r.random() < .5 else r.integers(0, 19) * 21 + r.integers(1, 20); return int(i) // 21, int(i) % 21
    def scene(): return ("scene", here(), (int(r.choice([31, 3, 18])), 0), bool(r.integers(2)) != swapped, bool(r.integers(2)))
    def rows():                                                             # of the strips: a quarter of them tells nothing, and some only in part; lines of every height
        a = np.repeat(r.integers(0, 4, 2 * H), r.choice([1, 2, 5, 40]))[:2 * H]; return np.zeros(2 * H, int) if r.integers(4) == 0 else a if r.integers(3) == 0 else np.maximum(a, 1)
    def page_(): return ("paint", places(), rows())
    s = [page_(), ("hear", *[levels()] * 2, (0, 0)), scene(), ("run", 170)]        # first the land comes to rest: what it was at the start has no opposite
    for k in range(3):
        stone = (31, 31) if k == 1 else tuple(int(v) for v in r.integers(0, 19, 2))
        s += [page_(), scene(), ("show",), ("run", int(r.integers(1, 12))), ("show",), scene(), ("show",), ("hear", levels(), levels(), stone), ("run", int(r.integers(1, 30))), ("show",), ("hear", *[levels()] * 2, stone), ("run", int(r.integers(20, 90))), ("show",)]
    return s
def real():                                                                 # what cells.js says for boards and mazes of the recorded games
    r = subprocess.run(["node", os.path.join(HERE, "tools/pages.mjs")], capture_output=True, text=True); assert r.returncode == 0, r.stderr; return json.loads(r.stdout)
def script(q): return [("paint", q["places"], q.get("rows", [0] * 2 * H)), ("scene", tuple(q["you"]), tuple(q["when"]), q["white"], q.get("thinking", False))] + [("hear", q["own"], q["then"], (q["you"][0], max(0, q["you"][1] - 1)) if q["you"][0] < 19 else (9, 9)), ("run", 190), ("show",)]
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
