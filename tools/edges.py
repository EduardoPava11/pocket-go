"""The game circuit at its edges, through its buttons:
  python3 tools/edges.py late      A is pressed at 24 moments around the computer's answer, while the rules are busy, and the pad moves on at once: the stone must stand where A was pressed, or nowhere
  python3 tools/edges.py full      a game of 511 moves, all the list can hold: it must end there, be counted, and still walk back and forward"""
import os, sys, random, time
if sys.argv[1:2] == ["late"]: os.environ["TICKS"] = "500"     # frames so short that the rules need many of them
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]; os.chdir(TOP)
import numpy as np; from pocket import *; from multiprocessing import Pool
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
def full():
    from katago import goban, legal; r = random.Random(3); box = Circuit(); b = goban.Board(); at = [9, 9]; n = passes = 0; bad = []; t0 = time.time(); nxt = None; P = 361
    def fr(h=0, draw=False):
        a, _ = box.frame(h, draw)
        if a: box.answer(likes(nxt if nxt is not None else 0))
    def tap(k): fr(K[k]); fr()
    def go(x, y):
        while at[0] != x: k = 1 if at[0] < x else -1; tap("right" if k > 0 else "left"); at[0] += k
        while at[1] != y: k = 1 if at[1] < y else -1; tap("down" if k > 0 else "up"); at[1] += k
    for _ in range(4): fr()
    while n < 511 and not bad:
        L = np.nonzero(legal(b, 1)[:P])[0].tolist(); q = min(r.sample(L, min(12, len(L))), key=lambda q: abs(q % 19 - at[0]) + abs(q // 19 - at[1])) if L else None      # no point allowed: pass, with the menu
        p = None if q is None else (q % 19, q // 19); b.play(1, p); passes += p is None; M = np.nonzero(legal(b, 2)[:P])[0].tolist(); nxt = r.choice(M) if M else None
        if p is None and nxt is None: bad.append("two passes: another start is needed"); break
        if p is None: tap("start"); tap("a")
        else: go(*p); tap("a")
        n += 1
        if n < 511:
            b.play(2, None if nxt is None else (nxt % 19, nxt // 19)); n += 1; passes += nxt is None
            for _ in range(12):
                if box.total == n: break
                fr()
        if (box.board, box.total) != (n, n): bad.append(f"at move {box.board} of {box.total}, wanted {n}")
    for _ in range(24): fr()
    fr(0, True)
    def same(what, want):
        if (box.board, box.total) != want: bad.append(f"{what}: at move {box.board} of {box.total}, wanted {want}")
    w = np.frombuffer(box.picture, np.uint8); q = np.stack([w & 3, w >> 2 & 3, w >> 4 & 3, w >> 6], 1).reshape(720, 800); px = lambda i: int(q[26 + 37 * (i // 19) - 9, 26 + 37 * (i % 19) + 9])
    wrong = [i for i in range(P) if {3: 1, 0: 2}.get(px(i), 0) != b.g[i // 19][i % 19]]
    if wrong: bad.append(f"the last picture: {len(wrong)} points wrong")
    if not (q[62:300, 720:792] == 3).any(): bad.append("the end is not shown beside the board")
    free = [i for i in range(P) if b.g[i // 19][i % 19] == 0 and legal(b, 2)[i]]
    if free:
        go(free[0] % 19, free[0] // 19); tap("a"); [fr() for _ in range(20)]; same("a stone after the end", (511, 511))
    for _ in range(5): tap("l")
    same("five back", (506, 511)); [tap("r") for _ in range(5)]; same("and forward", (511, 511)); off(box)
    print(f"511 moves through the buttons, {passes} of them passes, {sum(v != 0 for q in b.g for v in q)} stones on the last board, {time.time() - t0:.0f} s"); return bad
if __name__ == "__main__":
    if sys.argv[1] == "full": bad = full()
    else:
        with Pool(8) as p: out = p.map(late, range(24), 1)
        bad = [f"A {d} frames after the answer: Black stands on {m}, A was pressed on 183" for d, m in out if m is not None and 183 not in m]; n = sum(m is not None for _, m in out); print(f"24 late presses: {n} stones, {n - len(bad)} of them where A was pressed")
        if n < 12: bad.append("too few of the presses counted")
    [print("WRONG:", b) for b in bad[:8]]; print("FAIL" if bad else "PASS"); sys.exit(bool(bad))
