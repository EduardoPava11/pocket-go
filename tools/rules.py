"""Writes the test of the Go rules (src/Umpire.hs) on 19 x 19: made-up games of mostly silly moves (many captures, kos and refusals) and KataGo's own games.
  python3 tools/rules.py test/data19     one line a step: what to do, what must come out"""
import sys, copy, hashlib
sys.path.insert(0, "tools"); from katago import *
out = sys.argv[1]; r = np.random.default_rng(5); steps = []; count = dict(moves=0, refused=0, taken=0, kos=0, passes=0)
bits = lambda f: sum(1 << i for i in range(P) if f(i % N, i // N)); LINES = True
def view(b, c, last2):                                      # stones, legal points, ko, who is next, two passes
    L = legal(b, c); return (bits(lambda x, y: b.g[y][x] == 1), bits(lambda x, y: b.g[y][x] == 2), bits(lambda x, y: L[y*N+x]), bits(lambda x, y: b.ko == (x, y)), int(c == 2), int(last2))
def line(what, spot, refused, b, c): 
    two = len(b.moves) > 1 and b.moves[-1][1] is None and b.moves[-2][1] is None
    s, g = features(b, c); planes = sum(int(v) << i for i, v in enumerate(s.reshape(-1).astype(int))); nums = 0
    for i, v in enumerate(g): nums |= (int(np.rint(v * 4096)) & 65535) << (16 * i)
    f = view(b, c, two); v = 0
    if LINES:                                               # what, pass, line, column, refused, black, white, allowed, ko, who is next, numbers, pictures
        for x, n in ((what, 2), (spot == P, 1), (0 if spot == P else spot // N, 5), (0 if spot == P else spot % N, 5), (refused, 1), *zip(f[:5], (P, P, P, P, 1)), (nums, 304), (planes, 22*P)): v = (v << n) | int(x)
        steps.append(f"{v:0{(319 + 26*P + 3)//4}x}"); return
    for x, n in ((what, 2), (spot, 7), (refused, 1), *zip(f, (81, 81, 81, 81, 1, 1)), (nums, 304), (planes, 1782)): v = (v << n) | x
    steps.append(f"{v:0{(2422+3)//4}x}")
def game(choose, cap, n=0):                                 # n: stones given to Black
    b = given(n); c = 2 if n else 1; line(1, n * N, 0, b, c)
    for t in range(cap):
        L = legal(b, c); bad = np.nonzero(~L)[0]
        if len(bad) and r.random() < .3: line(2, int(r.choice(bad)), 1, b, c); count["refused"] += 1
        a = choose(b, c, L); had = sum(v != 0 for q in b.g for v in q); b.play(c, None if a == P else (a % N, a // N)); c = 3 - c; now = sum(v != 0 for q in b.g for v in q)
        count["moves"] += 1; count["passes"] += a == P; count["taken"] += max(0, had + (a != P) - now); count["kos"] += b.ko is not None; line(2, a, 0, b, c)
        if len(b.moves) > 1 and b.moves[-1][1] is None and b.moves[-2][1] is None: break
def silly(b, c, L):
    f = np.nonzero(L[:P])[0]
    if len(f) == 0 or r.random() < .01: return P
    if r.random() < .15:                                     # half the time it takes something, if it can: that makes kos
        n = lambda q: sum(v != 0 for w in q.g for v in w); took = []
        for a in f: q = goban.Board(); q.g = [w[:] for w in b.g]; q.play(c, (a % N, a // N)); took.append(n(q) <= n(b))
        if any(took): return int(r.choice(f[np.array(took)]))
    return int(r.choice(f))
if LINES:                                                   # games with stones given to Black (given.hex); "given" as the second word makes only this file
    for n in range(2, 10): game(silly, 45, n)
    open(out + "/given.hex", "w").write("\n".join(steps) + "\n"); print(len(steps), "steps with stones given to Black:", count); steps.clear(); r = np.random.default_rng(5)
    if sys.argv[2:3] == ["given"]: sys.exit()
for _ in range(int(sys.argv[2]) if len(sys.argv) > 2 else 12): game(silly, 420)
for mv in [[p for _, p in records()[k]] for k in (20, 31)]:
    it = iter(mv); game(lambda b, c, L: (lambda p: P if p is None else p[1]*N + p[0])(next(it)), len(mv))
open(out + ("/umpire.hex" if LINES else "/rules.hex"), "w").write("\n".join(steps) + "\n"); print(len(steps), "steps:", count)
# the test of rules and network together (both.hex): the boards of the tape's looks, and the rules playing on between them. After 120, 121 and 201 moves
if LINES:
    # two kos at once are rare: these random games were searched out because KataGo's rule for them changes a ladder picture there (kos.hex)
    import ladders; steps = []; real = ladders.two_kos; matters = 0
    for seed in (27001, 9004, 6003):
        r = np.random.default_rng(seed); b = goban.Board(); c = 1; line(1, 0, 0, b, 1)
        for t in range(P + 9):
            f = np.nonzero(legal(b, c)[:P])[0]
            if len(f) == 0: break
            a = int(f[int(r.integers(len(f)))]); b.play(c, (a % N, a // N)); c = 3 - c; line(2, a, 0, b, c); now = ladders.Reader().lost(*ladders.bits(b))[0]
            ladders.two_kos = lambda *a: False; matters += now != ladders.Reader().lost(*ladders.bits(b))[0]; ladders.two_kos = real
    open(out + "/kos.hex", "w").write("\n".join(steps) + "\n"); print(len(steps), "steps with two kos at once, where that rule changes the ladder picture in", matters)
    # KataGo gives up after 25,000 tried moves, which hardly ever happens. The same game with a limit of 5 tests the giving up (few.hex)
    steps = []; gave = 0; ladders.TRIES = 5; b = goban.Board(); c = 1; line(1, 0, 0, b, 1); r = np.random.default_rng(7)
    for t in range(P + 9):
        f = np.nonzero(legal(b, c)[:P])[0]
        if len(f) == 0: break
        a = int(f[int(r.integers(len(f)))]); b.play(c, (a % N, a // N)); c = 3 - c; line(2, a, 0, b, c); few = ladders.Reader().lost(*ladders.bits(b))[0]
        ladders.TRIES = 25000; gave += few != ladders.Reader().lost(*ladders.bits(b))[0]; ladders.TRIES = 5
    ladders.TRIES = 25000; open(out + "/few.hex", "w").write("\n".join(steps) + "\n"); print(len(steps), "steps with a limit of 5 tries, which changes the ladder picture in", gave)
    told = json.load(open(out + "/boards.json")); steps = []; b = goban.Board(); c = 1; mv = [None if p is None else tuple(p) for p in [p for _, p in records()[20]]]
    def on(n):
        global c
        while len(b.moves) < n: p = mv[len(b.moves)]; b.play(c, p); c = 3 - c; line(2, P if p is None else p[1]*N + p[0], 0, b, c)
    line(1, 0, 0, b, 1)
    for n in (120, 121, 201):
        if n < len(b.moves): b = goban.Board(); c = 1; line(1, 0, 0, b, 1)
        on(n); k = next(x for x in told if x["moves"] == n)["machine"]["moves"]; line(3, int(np.argmax(k)), 0, b, c)          # and the move the network must pick
    on(len(mv)); K = 319 + 26*P + 3; open(out + "/both.hex", "w").write("\n".join(s[:(14 + 4*P + 1 + 3) // 4 + 1] for s in steps) + "\n"); print(len(steps), "steps for both together")
