"""The axioms of the design language (NOTES.md), asked of the pictures that the screen's Verilog paints of recorded games. Nothing here looks into the circuit: it only reads pixels. Axiom
  2 One thing, one sign: another owner of a point changes only the land around it; another price of a turn only the sides; another place for your corners only these.
  3 Same game, same picture: whatever was on the screen before. Another game, another picture: from the pixels alone it reads back every stone, what every turn has cost whom, what is still to come, and the lead.
  4 What the game does, the picture does: one turn more changes that turn's own line and no other one. And if the players change colours every pixel turns into its opposite: that is asked of the whole circuit in tools/display.py.
Usage: python3 tools/axioms.py     (DISPLAY_V: the folder of another Verilog)"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, "tools"))
import display as D
from letters import DIGITS
def still(q): return {**q, "then": q["own"]}                                # land that two looks do not agree on moves; here it may not
def paints(boards, name, program):                                          # the circuit's pictures of these boards, one after the other on one screen
    words = []
    for q in boards: words += D.orders(D.script(still(q)))[:-1]
    return D.circuit(words + [0], os.path.join(T, name), program).astype(int)
def stones(p):                                                              # a stone has its own colour at four places round its middle, whatever is written on it
    out = []
    for i in range(361):
        x, y = 58 + 38 * (i % 19), 18 + 38 * (i // 19); c = [tuple(p[min(719, max(0, y + b)), x + a]) for a, b in ((-15, 0), (15, 0), (-10, 10), (10, -10))]; out.append(1 if c.count((14,) * 3) >= 3 else 2 if c.count((241,) * 3) >= 3 else 0)
    return out
def strip(p, side):                                                         # the lines of a strip: so many points, and is the line still to come. None: it begins above the screen or ends under the number
    x, edge = ((3, 37), (796, 762))[side]; own = p[300, edge, 0]; rows = [0 if v == own else 1 if v == 255 - own else 2 for v in p[:682, x, 0]] + [0]; out = []; at = 0
    while at < 682:
        end = at
        while rows[end] == rows[at] and end < 682: end += 1
        if rows[at]: out.append((None if at == 0 or end == 682 else (end - at + 1) / 2, rows[at] == 2))
        at = end
    return own == 14, out
def number(p, side):                                                        # the number at its foot, compared with the shapes of the digits
    x0 = (18, 781)[side]; own = p[300, (37, 762)[side], 0]; here = p[686:718, :, 0] != own
    for n in range(2, 100):
        want = np.zeros((32, 800), int); ds = [n // 10, n % 10] if n > 9 else [n]
        for k, d in enumerate(ds): want[:, x0 - (11 if n > 9 else 5) + 12 * k:][:, :10] = DIGITS[d]
        if (here[:, x0 - 15:x0 + 15] == (want[:, x0 - 15:x0 + 15] > 0)).all(): return n
    return 0 if not here[:, x0 - 15:x0 + 15].any() else None
def costs(f):                                                               # what the game itself says, from nothing but its leads: for both players, line by line
    out = {1: [], 2: []}; was = 0
    for k, l in enumerate(f["leads"]):
        now = (1 if l > 0 else -1) * ((abs(l) + 4) // 10); d = now - was; was = now
        if d: out[1 if d < 0 else 2].append((abs(d), k > f["at"], k))
    return out
def one(job):
    i, (a, b, other, land, price, hand) = job; f, g = a["facts"], b["facts"]; A, O, A2, B, L, P, H = paints([a, other, a, b, land, price, hand], str(i), program); wrong = []
    if (A != A2).any(): wrong.append("3: the picture depends on what was there before")
    for p, h in ((A, f), (B, g)):
        if stones(p) != h["stones"]: wrong.append("3: the stones")
        c = costs(h); deep = {who: sum(n for n, come, _ in c[who] if not come) for who in (1, 2)}
        for side in (0, 1):
            black, got = strip(p, side); who = 1 if black else 2; want = [(float(n), come) for n, come, _ in c[who]]
            if (who == h["you"]) != (side == 0): wrong.append("3: whose strip")
            whole = [v for v in got if v[0] is not None]; first = [v for v in range(len(want) - len(whole) + 1) if want[v:v + len(whole)] == whole]
            if not first or max(deep.values()) <= 341 and got and got[0][0] is not None and first[0] != 0: wrong.append(f"3: the lines of a strip {got[:6]} {want[:6]}")
        lead = deep[2] - deep[1]; n = [number(p, s) for s in (0, 1)]; side = int((lead > 0) != (h["you"] == 1))
        if n != ([min(99, abs(lead)) if s == side and abs(lead) > 1 else 0 for s in (0, 1)]): wrong.append(f"3: the lead {lead} {n}")
    # the next turn of the same try: in the strips only its own line may change
    moved = np.nonzero((A[:682, [3, 796]] != B[:682, [3, 796]]).any(-1)); own = [(n, who) for who in (1, 2) for n, _, k in costs(g)[who] if k == g["at"]]; slid = max(sum(n for n, come, _ in costs(g)[w] if not come) for w in (1, 2)) > 341
    if not slid and len(moved[0]) != sum(2 * n - 1 for n, _ in own) and not (len(moved[0]) < sum(2 * n - 1 for n, _ in own) and moved[0].size and moved[0].max() == 681): wrong.append(f"4: {len(moved[0])} rows change, {own}")
    if not slid and own and len(set(moved[1])) > 1: wrong.append("4: both strips change")
    d = lambda q: np.nonzero((A != q).any(-1)); y, x = d(L); v = a["changed"]; cx, cy = 58 + 38 * (v % 19), 18 + 38 * (v // 19)
    if not len(x) or x.min() < 39 or x.max() > 760 or abs(x - cx).max() > 76 or abs(y - cy).max() > 76 or not all(len(set(t)) > 1 for t in A[y, x]): wrong.append("2: the land")
    y, x = d(P)
    if len(x) and ((x > 38) & (x < 761)).any(): wrong.append("2: the price of a turn")
    y, x = d(H); h = [a["you"], hand["you"]]
    if not all(any((yy + 1) // 38 == r and (xx - 39) // 38 + 1 == c for r, c in h) for yy, xx in zip(y, x)): wrong.append("2: the corners")
    return wrong, slid
if __name__ == "__main__":
    T = tempfile.mkdtemp(); program = D.build(T); r = subprocess.run(["node", os.path.join(HERE, "tools/pages.mjs"), "axioms"], capture_output=True, text=True); assert r.returncode == 0, r.stderr
    jobs = json.loads(r.stdout)
    with ThreadPoolExecutor(int(os.environ.get("JOBS", 6))) as pool: res = list(pool.map(one, enumerate(jobs)))
    bad = [w for w, _ in res if w]; print(f"{len(jobs)} boards of recorded games, {sum(s for _, s in res)} of them so long that the strips have moved up: {len(bad)} break an axiom", "PASS" if not bad else "FAIL"); [print(" ", *w[:4], sep="\n  ") for w in bad[:5]]; sys.exit(bool(bad))
