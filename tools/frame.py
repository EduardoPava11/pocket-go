"""Reads the pictures that the whole core drew in Analogue's frame (pocket/simulate.sh), and holds them to what they must be.
  python3 tools/frame.py folder NETWORK      the first picture must say NETWORK FILE WRONG      (MEMORY: MEMORY FAULT)
  python3 tools/frame.py folder              every picture that was kept, every pixel of it. Two steps, and so nothing is left out between the buttons and the pixels:
    1. the bench has written down, tick by tick, what the game told the screen inside the chip (told.txt). Out of that the models of the screen (tools/display.py, tools/hill.py) work out every picture anew, with the whole past of the colours
    2. the same buttons and as many answers of KataGo's network are given to the model of the game (tools/framed.mjs, design/forks/pocket.js): what it says must stand on the screen, word for word"""
import json, os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, "tools")); folder = os.path.abspath(sys.argv[1]); W, H = 800, 720
look = lambda n: np.frombuffer(open(f"{folder}/frame.raw.{n}", "rb").read(), np.uint8).reshape(H, W, 3)
if sys.argv[2:]:
    q = look(1); what = sys.argv[2]; size = {"NETWORK": 18, "MEMORY": 12}[what]; ys, xs = np.nonzero((q == 0x0E).all(-1)); wide = (xs.max() - xs.min() + 1) / 4 if len(xs) else 0
    ok = {tuple(c) for c in np.unique(q.reshape(-1, 3), axis=0)} == {(0x0E,) * 3, (0x7F,) * 3} and abs(wide - (6 * size - 1)) <= 2 and ys.max() - ys.min() + 1 == 28
    print(f"the screen says {what}: one line, {wide:.0f} dots wide where {6 * size - 1} are wanted", "PASS" if ok else "FAIL"); sys.exit(not ok)
import display, hill
# when it happens, in ticks after the first pixel of a picture has come out of the screen: the circuit is six ticks ahead of that, and a pixel takes two. The stones are read for their influence while line 1 begins, a point a tick;
# the colours move when line 720 begins; and a painted page is turned at the end of that line
SHINES, MOVES, TURNS = 2 * 840 - 6, 2 * 840 * 720 - 6, 2 * (840 * 720 + 839) - 6
class Screen:
    def __init__(s): s.f = display.Field(); s.pages = [dict(c=np.zeros(399, int), rows=np.zeros(2 * H, int), tiles=np.zeros(1024, int)) for _ in (0, 1)]; s.shown = 0; s.waits = None; s.told = s.scene = 0; s.n = 0; s.ear = np.zeros((2, 512), int); s.stones = None; s.last = np.zeros(399, int); s.close = 0
    def paint(s, w):                                       # the fields of Screens.Paint, the first one on top
        p = s.pages[1 - s.shown]
        if w >> 124 & 1: a = w >> 114 & 1023; i = (a >> 5) * 21 + (a & 31); p["c"][i] = s.last[i] = w >> 94 & 0xFFFFF; s.stones = s.stones or i == 397
        if w >> 93 & 1: i = w >> 84 & 511; s.ear[:, i] = [(v ^ 128) - 128 for v in (w >> 76 & 255, w >> 68 & 255)]
        if w >> 67 & 1: a = w >> 57 & 1023; s.f.hear(s.ear[0, :361].copy(), s.ear[1, :361].copy(), (a >> 5, a & 31))      # the land comes in pairs: a 362nd number belongs to nobody
        if w >> 56 & 1: s.waits = bool(w >> 55 & 1) or s.waits is True
        if w >> 54 & 1: a = w >> 43 & 2047; p["rows"][(a >> 10) * H + (a & 1023)] = w >> 41 & 3
        if w >> 40 & 1: p["tiles"][w >> 30 & 1023] = w & 0x3FFFFFFF
    def shine(s):
        if s.stones: s.f.board(*display.spots(s.last))
    def turn(s):
        if s.waits is not None: s.shown ^= s.waits; s.scene = s.told; s.waits = None
    def view(s):                                           # what is told beside the page: the corners 22 bits, is the map seen, and how
        t = s.scene; c, v = t >> 31, t & 0x3FFFFFFF; return dict(you=(c >> 17 & 31, c >> 12 & 31), when=(c >> 7 & 31, c >> 2 & 31), white=bool(c >> 1 & 1), thinks=bool(c & 1), map=bool(t >> 30 & 1), view=v)
    def picture(s):
        p, v = s.pages[s.shown], s.view(); q = v["view"]
        if v["map"]: d = [q >> 18 + 4 * k & 15 for k in (2, 1, 0)]; return hill.picture(p["tiles"], q >> 13 & 31, q >> 3 & 1023, bool(q >> 2 & 1), q & 3, d[0] * 100 + d[1] * 10 + d[2])
        return display.picture(p["c"], display.colours(*s.f.land()), v["you"], v["when"], v["white"], v["thinks"] and s.n + 1 >> 4 & 1, p["rows"])
def pictures(lines):
    """Goes through the book of the bench, and yields every picture that was kept: its number, the picture it must be, and the words on the screen; and beside them what the player and the network have done since"""
    s = Screen(); done = []; due = []; began = False; must = None
    def until(t):                                          # what the screen does by itself up to this tick
        nonlocal due
        while due and due[0][0] <= t: due.pop(0)[1]()
    for l in lines:
        k, *v = l.split()
        if k == "R": old = s; s = Screen(); s.pages, s.shown, s.last, s.stones = old.pages, 0, old.last, False; due = []; done.append(("new", 0)); began = False      # the memories keep what they hold, the rest begins anew
        elif k == "P":
            until(10 ** 9); s.n += began; began = True; n = s.n; must = None; due = [(SHINES + 200, s.shine), (MOVES + 1, s.f.beat), (TURNS + 1, s.turn)]; now = (s.pages[s.shown], s.scene, s.f.u.copy())
        elif k in "TS":
            t, w = int(v[0]), int(v[1], 16); until(t)
            if k == "S": s.told = w; s.close += abs(t - TURNS) < 3
            else:
                if w >> 124 & 1: s.close += SHINES - 2 < t < SHINES + 404      # a stone that comes while the stones are read: nobody knows which board shines then
                if w >> 67 & 1: s.close += MOVES - 2 < t < MOVES + 5800
                s.paint(w)
        elif k == "B": done.append(("keys", int(v[0], 16)))
        elif k == "A": done.append(("look", int(v[0], 16)))
        elif k == "K":                                     # it was kept after its last pixel: so it is the one that is on its way. Its page cannot have been painted since, and the colours have not moved yet
            keep = s.shown, s.scene, s.f.u; page, scene, u = now; s.shown, s.scene, s.f.u = next(i for i in (0, 1) if s.pages[i] is page), scene, u; yield int(v[0]), s.n, s.picture(), {**{a: [int(x) for x in b] for a, b in page.items()}, **s.view()}, done, s; done = []; s.shown, s.scene, s.f.u = keep
if __name__ == "__main__":
    good = True; words = []
    for number, n, must, page, done, s in pictures(open(f"{folder}/told.txt")):
        d = int((look(number) != must).any(-1).sum()); good &= d == 0; words.append(dict(number=number, page=page, done=done)); print(f"picture {number}, the {n + 1}th of its game, {'the map' if page['map'] else 'the board or the menu'}: {d} of {W * H} pixels differ" + (f"; {s.close} times something came in the very tick of a change" if s.close else ""))
    chosen = {int(p): int(w, 16) for k, p, w in (l.split() for l in open(f"{folder}/told.txt") if l[0] == "C")}; json.dump(dict(kept=words, chosen=chosen), open(f"{folder}/words.json", "w")); r = subprocess.run(["node", os.path.join(HERE, "tools/framed.mjs"), f"{folder}/words.json"], capture_output=True, text=True); print((r.stdout + r.stderr).strip()); good &= r.returncode == 0 and len(words) > 0
    print("PASS" if good else "FAIL"); sys.exit(not good)
