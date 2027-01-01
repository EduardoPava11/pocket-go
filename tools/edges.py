"""The game circuit at its edges, through its buttons:
  python3 tools/edges.py late      A is pressed at 24 moments around the computer's answer, while the rules are busy, and the pad moves on at once: the stone must stand where A was pressed, or nowhere. The cursor was moved before the answer, so it does not follow the computer's stone
  python3 tools/edges.py levels    levels 1, 5 and 9 chosen in the menu, 240 games each: the computer's first stone falls as often on each of five points as the formula says, never on a taken point, the menu's GO still plays the favourite, and the menu shows the level
  python3 tools/edges.py full      a game of 511 moves, all the list can hold: it must end there, be counted, and still walk back and forward"""
import os, sys, random, time
if sys.argv[1:2] == ["late"]: os.environ["TICKS"] = "500"     # frames so short that the rules need many of them
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]; os.chdir(TOP)
import numpy as np; from pocket import *; from multiprocessing import Pool; from display import BODY, dots
K = {n: 1 << b for n, b in NAMES.items()}
def likes(q):                                               # an answer that likes one point only, or a pass
    f = np.full(725, -500, np.int16); f[362:] = 0; f[0 if q is None else 1 + q] = 500; return f.tobytes()
def off(box): box.p.stdin.close(); box.p.wait()
def late(d):                                                # Black in the middle; the pad waits on 183; the computer answers on 60; A, d frames later; then the pad moves on
    box = Circuit(); boards = {}
    def fr(h=0, wait=False):
        a, _ = box.frame(h)
        if a:
            q = np.frombuffer(a[0], np.uint8).reshape(22, 361).copy(); boards[int(q[1].sum() + q[2].sum())] = q
            if not wait: box.answer(likes(60))
    Circuit.level(fr, 9)
    for _ in range(80): fr()
    fr(K["a"])
    for _ in range(4000):
        if 1 in boards: break
        fr(0, True)
    for _ in range(3): fr(K["right"]); fr()
    box.answer(likes(60))
    for _ in range(d): fr()
    fr(K["a"]); [fr(h) for h in (K["right"], 0, K["right"], 0)]
    for _ in range(900):
        fr()
        if 3 in boards: break
    off(box); return d, sorted(np.nonzero(boards[3][2])[0].tolist()) if 3 in boards else None
SPOTS = {183: 0, 60: -256, 72: -512, 288: -1536}; TAKEN = 180      # how much the network "likes" four points, in 512ths. Best of all it likes the one where Black already stands
def leveled(job):                                           # one level, some games: New as Black, a stone in the middle, where does the computer play?
    n, games, wait = job; box = Circuit(); f = np.full(725, -32000, np.int16); f[362:] = 0; f[1 + TAKEN] = 900; got = []; boards = {}
    for q, v in SPOTS.items(): f[1 + q] = v
    def fr(h=0, draw=False):
        a, _ = box.frame(h, draw)
        if a: q = np.frombuffer(a[0], np.uint8).reshape(22, 361); boards[int(q[1].sum() + q[2].sum())] = q.copy(); box.answer(f.tobytes())
    Circuit.level(fr, n); [fr() for _ in range(wait)]       # another wait, other chances
    fr(K["start"]); fr(0, True); q = dots(box.picture); g = __import__("re").findall(r'"([.#|]{41})"', open("src/Shapes.hs").read())
    t = "|".join("".join("#" if q[393 + 3*j + 1, 774 + 3*i + 1] == BODY else "." for i in range(5)) for j in range(7)); seen = g.index(t) if t in g else None; fr(K["b"]); fr()
    for _ in range(games):
        for k in ("start", "down", "down", "a"): fr(K[k]); fr()
        boards.clear(); go = _ % 2                           # every second game Black's stone comes from the menu's GO: that is always the favourite, on every level
        if go: fr(K["start"]); fr(); fr(K["down"]); fr()
        fr(K["a"])
        for _ in range(60):
            fr()
            if 2 in boards: break
        if 2 in boards and np.nonzero(boards[2][1])[0].tolist() != [TAKEN]: got.append("GO")
        got += np.nonzero(boards[2][2])[0].tolist() if 2 in boards else [None]
    off(box); return n, seen, got
def levels():
    import math; bad = []; chance = {1: 48, 5: 25, 9: 0}; each = {n: [] for n in chance}
    with Pool(9) as p: out = p.map(leveled, [(n, 80, 3 + 7 * k) for n in chance for k in range(3)], 1)
    for n, seen, got in out: each[n] += got; seen == n or bad.append(f"level {n}: the menu shows {seen}")
    for n, got in each.items():
        w = {q: math.exp(v / 32 / chance[n]) if n != 9 else float(v == 0) for q, v in SPOTS.items()}; s = sum(w.values()); N = len(got)
        if set(got) - set(SPOTS): bad.append(f"level {n}: stones on {set(got) - set(SPOTS)}")
        parts = []
        for q in SPOTS:
            e = w[q] / s; h = got.count(q) / N; parts.append(f"{100 * h:.0f} ({100 * e:.0f})")
            if abs(h - e) > 4 * math.sqrt(max(e * (1 - e), 0) / N) + 1e-9: bad.append(f"level {n}, point {q}: {h:.3f} of the time, wanted {e:.3f}")
        print(f"level {n}: in 100 games the stone falls {', '.join(parts)} times on the four points (formula in brackets), {N} games")
    return bad
def full():
    from katago import goban, legal; r = random.Random(3); box = Circuit(); b = goban.Board(); at = [9, 9]; n = passes = 0; bad = []; t0 = time.time(); nxt = None; P = 361
    def fr(h=0, draw=False):
        a, _ = box.frame(h, draw)
        if a: box.answer(likes(nxt if nxt is not None else 0))
    def tap(k): fr(K[k]); fr()
    def go(x, y):
        while at[0] != x: k = 1 if at[0] < x else -1; tap("right" if k > 0 else "left"); at[0] += k
        while at[1] != y: k = 1 if at[1] < y else -1; tap("down" if k > 0 else "up"); at[1] += k
    Circuit.level(fr, 9)
    for _ in range(4): fr()
    while n < 511 and not bad:
        L = np.nonzero(legal(b, 1)[:P])[0].tolist(); q = min(r.sample(L, min(12, len(L))), key=lambda q: abs(q % 19 - at[0]) + abs(q // 19 - at[1])) if L else None      # no point allowed: pass, with the menu
        p = None if q is None else (q % 19, q // 19); b.play(1, p); passes += p is None; M = np.nonzero(legal(b, 2)[:P])[0].tolist(); nxt = r.choice(M) if M else None
        if p is None and nxt is None: bad.append("two passes: another start is needed"); break
        if p is None: tap("start"); tap("a")
        else: go(*p); tap("a")
        n += 1
        if n < 511:
            b.play(2, None if nxt is None else (nxt % 19, nxt // 19)); n += 1; passes += nxt is None; at = at if nxt is None else [nxt % 19, nxt // 19]      # the cursor goes to the computer's stone
            for _ in range(12):
                if box.total == n: break
                fr()
        if (box.board, box.total) != (n, n): bad.append(f"at move {box.board} of {box.total}, wanted {n}")
    for _ in range(24): fr()
    fr(0, True)
    def same(what, want):
        if (box.board, box.total) != want: bad.append(f"{what}: at move {box.board} of {box.total}, wanted {want}")
    q = dots(box.picture); px = lambda i: int(q[26 + 37 * (i // 19) - 9, 26 + 37 * (i % 19) + 9])
    wrong = [i for i in range(P) if {BODY: 1, BODY + 1: 2}.get(px(i), 0) != b.g[i // 19][i % 19]]
    if wrong: bad.append(f"the last picture: {len(wrong)} points wrong")
    if len(np.intersect1d(q[105:300, 720:792], (BODY, BODY + 1))) != 1: bad.append("the end is not shown beside the board, in the winner's colour")
    free = [i for i in range(P) if b.g[i // 19][i % 19] == 0 and legal(b, 2)[i]]
    if free:
        go(free[0] % 19, free[0] // 19); tap("a"); [fr() for _ in range(20)]; same("a stone after the end", (511, 511))
    for _ in range(5): tap("l")
    same("five back", (506, 511)); [tap("r") for _ in range(5)]; same("and forward", (511, 511)); off(box)
    print(f"511 moves through the buttons, {passes} of them passes, {sum(v != 0 for q in b.g for v in q)} stones on the last board, {time.time() - t0:.0f} s"); return bad
if __name__ == "__main__":
    if sys.argv[1] in ("full", "levels"): bad = {"full": full, "levels": levels}[sys.argv[1]]()
    else:
        with Pool(8) as p: out = p.map(late, range(24), 1)
        bad = [f"A {d} frames after the answer: Black stands on {m}, A was pressed on 183" for d, m in out if m is not None and 183 not in m]; n = sum(m is not None for _, m in out); print(f"24 late presses: {n} stones, {n - len(bad)} of them where A was pressed")
        if n < 12: bad.append("too few of the presses counted")
    [print("WRONG:", b) for b in bad[:8]]; print("FAIL" if bad else "PASS"); sys.exit(bool(bad))
