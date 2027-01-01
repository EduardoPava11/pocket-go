"""The joined screen (src/Screens.hs): the board and the map of the game take turns on it, on the same two pages, and between two pictures one goes and the other one comes. Every pixel must be what the model of the one or
of the other says (tools/display.py, tools/hill.py), also while the next page is being painted, as on the chip, where the beam never waits.
Usage: python3 tools/screens.py            boards and maps of the recorded games in turn, and such as no game ever gave      SCREENS_V=folder: the Verilog from there"""
import os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, "tools"))
import display, hill
W, H = 800, 720
def play(script):
    """script: ("paint", places, rows of the strips), ("lay", tiles), ("hear", levels, levels if the other side were next, (row, column)), ("scene", you, when, white, thinking, None or how the map is looked at), ("run", pictures), ("show",).
    The words for the bench, and the pictures the circuit must draw. What is painted or told is seen from the next picture on."""
    f = display.Field(); words = []; must = []; pages = [dict(places=np.zeros(399, int), rows=np.zeros(2 * H, int), tiles=np.zeros(1024, int)) for _ in (0, 1)]; shown = 0; turns = False; scene = soon = ((31, 31), (31, 31), False, False, None); n = 0
    def over():
        nonlocal shown, turns, scene, n; f.beat(); shown ^= turns; turns = False; scene = soon; n += 1
    for step in script:
        what, *of = step
        if what == "paint": words += [1, *map(int, of[0]), *map(int, of[1])]; pages[1 - shown].update(places=np.asarray(of[0]), rows=np.asarray(of[1])); turns = True; f.board(*display.spots(of[0]))
        elif what == "lay": words += [6, *map(int, of[0])]; pages[1 - shown].update(tiles=np.asarray(of[0])); turns = True
        elif what == "hear": words += [2, *of[2], *((int(a) & 255) << 8 | int(b) & 255 for a, b in zip(*of[:2]))]; f.hear(*of)
        elif what == "scene": words += [3, *of[0], *of[1], int(of[2]), int(of[3]), int(of[4] is not None), hill.look(*of[4]) if of[4] else 0x2aaaaaaa]; soon = tuple(of)
        elif what == "run": words += [4, of[0]]; [over() for _ in range(of[0])]
        else:
            p = pages[shown]; words += [5]; must.append(hill.picture(p["tiles"], *scene[4]) if scene[4] else display.picture(p["places"], display.colours(*f.land()), *scene[:3], scene[3] and n + 1 >> 4 & 1, p["rows"])); over()
    return words + [0], must
def build(T, folder=os.environ.get("SCREENS_V") or os.path.join(HERE, "verilog/Screens.topEntity")):
    r = subprocess.run(["verilator", "--cc", "--exe", "--build", "-j", "4", "-Wno-fatal", "-O3", "--x-assign", "fast", "--x-initial", "fast", "-CFLAGS", "-O3 -march=native", "-MAKEFLAGS", "OPT_FAST=-O3", "--top-module", "screens", "--Mdir", os.path.join(T, "v"),
                        os.path.join(HERE, "test/screens.cpp"), *[os.path.join(folder, f) for f in os.listdir(folder) if f.endswith(".v")], "-o", "screens"], capture_output=True, text=True)
    assert r.returncode == 0, r.stderr[-3000:]; return os.path.join(T, "v", "screens")
def circuit(words, name, program):
    open(name + ".hex", "w").write("\n".join(f"{w:x}" for w in words) + "\n"); r = subprocess.run([program, name + ".hex", name + ".rgb"], capture_output=True, text=True); assert r.returncode == 0, r.stdout + r.stderr
    return np.fromfile(name + ".rgb", np.uint8).reshape(-1, H, W, 3)
def inTurn(board, tiles, sight, seat, k):
    """a board, a map over it, the map looked at from elsewhere, and the board again; each is shown while the next one is painted, and after it"""
    to = lambda s, v: (s[0], s[1] + 9 * k, s[2], (s[3] + 1) % 4, s[4]) if v else s; scene = ("scene", *seat[:3], k % 2 == 1)
    return [("paint", *board[:2]), ("hear", board[2], board[3], (k, 2 * k)), (*scene, None), ("show",), ("run", 3 + 5 * k), ("show",), ("lay", tiles), (*scene, sight), ("show",), ("show",), (*scene, to(sight, True)), ("show",), ("show",), ("lay", tiles), (*scene, sight), ("show",), ("show",),
            ("paint", *board[:2]), (*scene, None), ("show",), ("show",)]
if __name__ == "__main__":
    T = tempfile.mkdtemp(); program = build(T); pages = display.real(); names, maps = hill.real(); jobs = []
    for k, q in enumerate(pages): t, *sight = maps[(5 * k + 1) % len(maps)]; jobs.append((q["name"] + "_and_" + names[(5 * k + 1) % len(maps)], inTurn((q["places"], q.get("rows", [0] * 2 * H), q["own"], q["then"]), t, tuple(sight), (tuple(q["you"]), tuple(q["when"]), q["white"]), k)))
    for s in range(int(os.environ.get("SEEDS", 2))):
        wild = display.wild(40 + s); p = [x for x in wild if x[0] == "paint"]; h = [x for x in wild if x[0] == "hear"]; c = [x for x in wild if x[0] == "scene"]
        for k, (t, *sight) in enumerate(hill.wild(40 + s)): jobs.append((f"wild{s}{k}", inTurn((p[k][1], p[k][2], h[k][1], h[k][2]), t, tuple(sight), c[k][1:4], k)))
    def one(job): name, script = job; w, must = play(script); got = circuit(w, os.path.join(T, name.replace("/", "_")), program); return name, len(must), len(got) == len(must), sum(int((g != m).any(-1).sum()) for g, m in zip(got, must))
    if sys.argv[1:2] == ["pictures"]:
        from PIL import Image
        os.makedirs(sys.argv[2], exist_ok=True)
        for name, script in jobs[:len(pages)]: got = circuit(play(script)[0], os.path.join(T, name), program); [Image.fromarray(got[i]).save(os.path.join(sys.argv[2], f"{name}_{i}.png")) for i in (1, 3)]
        sys.exit()
    with ThreadPoolExecutor(int(os.environ.get("JOBS", 7))) as pool: all_ = list(pool.map(one, jobs))
    for name, n, ok, wrong in all_:
        if not ok or wrong: print(f"{name}: {wrong} pixels in {n} pictures")
    good = all(ok and not wrong for _, _, ok, wrong in all_); print(f"{sum(n for _, n, *_ in all_)} pictures of the joined screen, boards and maps in turn: {sum(w for *_, w in all_)} pixels differ from the two models", "PASS" if good else "FAIL"); sys.exit(not good)
