"""KataGo's four ladder pictures, the way KataGo reads ladders: a group of one or two free points is chased, stone by stone.
Written from what the pictures must say and held to KataGo itself:   python3 tools/ladders.py [games]"""
import sys, copy
sys.path.insert(0, "tools"); from board import *
sys.setrecursionlimit(5000); M = (1 << P) - 1; R = sum((2**(N-1) - 1) << N*i for i in range(N)); Lf = R << 1; DEEP = P * 3 // 2; TRIES = 25000      # KataGo's limits: how deep, and how many moves tried
beside = lambda s: ((s & R) << 1 | (s & Lf) >> 1 | s << N | s >> N) & M
def grow(s, within):
    s &= within
    while True:
        t = s | beside(s) & within
        if t == s: return s
        s = t
low = lambda s: s & -s
def each(s):
    while s: yield low(s); s &= s - 1
count = lambda s: s.bit_count()
def put(me, foe, p):                                        # me plays p: (me, foe, ko) or None if not allowed (the ko is asked elsewhere)
    free = M & ~(me | foe | p); taken = 0
    for q in each(beside(p) & foe):
        if not q & taken:
            g = grow(q, foe)
            if not beside(g) & free: taken |= g
    me2, foe2 = me | p, foe & ~taken; own = grow(p, me2)
    if not beside(own) & ~(me2 | foe2) & M: return None
    return me2, foe2, (taken if count(taken) == 1 and own == p and count(beside(p) & ~(me2 | foe2) & M) == 1 else 0)
def two_kos(run, hunt, g, air):                             # both free points of g are kos the hunter can take, and nothing gives the runner more air
    free = M & ~(run | hunt)
    for m in each(air):
        if beside(m) & ~run: return False                  # only the runner's stones around it
        weak = 0
        for q in each(beside(m)):
            h = grow(q, run)
            if count(beside(h) & free) == 1: weak |= h     # what the hunter would take there
        if count(weak) != 1: return False                  # exactly one stone, or it is no ko
        if count(beside(grow(m, run | m)) & free & ~m) > 2: return False
    return all(count(beside(grow(q, hunt)) & free) != 1 for q in each(beside(g) & hunt))
class Reader:
    def __init__(self): self.nodes = self.deep = 0
    def caught(self, run, hunt, ko, stone, runner_first, depth=0):        # is the runner's group lost, with best play in ataris only?
        if depth == 0: self.nodes = 0
        self.deep = max(self.deep, depth); g = grow(stone, run); free = M & ~(run | hunt); air = beside(g) & free; n = count(air)
        if depth >= DEEP: return True
        if runner_first:
            if n >= 2 or ko and depth: return False
            moves = [air]; seen = 0                         # its last free point, then taking a chasing group that is itself in atari
            for q in each(beside(g) & hunt):
                if q & seen: continue
                h = grow(q, hunt); seen |= h; a = beside(h) & free
                if count(a) == 1 and a != air: moves.append(a)
            for m in moves:
                z = put(run, hunt, m)
                if z is None: continue
                self.nodes += 1
                if self.nodes > TRIES: return False
                if not self.caught(z[0], z[1], z[2], stone, False, depth + 1): return False
            return True
        if n <= 1: return True
        if n >= 3: return False
        if two_kos(run, hunt, g, air): return True
        for m in each(air):
            if m == ko: continue
            z = put(hunt, run, m)
            if z is None: continue
            self.nodes += 1
            if self.nodes > TRIES: return False
            if self.caught(z[1], z[0], z[2], stone, True, depth + 1): return True
        return False
    def lost(self, black, white, ko, to_play=None):         # every stone whose group is lost in a ladder; and the moves that start one, by group
        out = 0; works = []
        for run, hunt in ((black, white), (white, black)):
            rest = run
            while rest:
                g = grow(low(rest), run); rest &= ~g; air = beside(g) & M & ~(run | hunt); n = count(air); s = low(g)
                if n == 1 and self.caught(run, hunt, ko, s, True): out |= g; works.append((g, 0, run is black, 1))
                elif n == 2:
                    good = 0
                    for m in each(air):
                        if m == ko: continue
                        z = put(hunt, run, m); self.nodes = 0
                        if z and self.caught(z[1], z[0], z[2], s, True, 0): good |= m
                    if good: out |= g; works.append((g, good, run is black, 2))
        return out, works
def bits(b):
    f = lambda c: sum(1 << (y*N+x) for y in range(N) for x in range(N) if b.g[y][x] == c); return f(1), f(2), (1 << (b.ko[1]*N + b.ko[0]) if b.ko else 0)
def add(planes, past, to_play, reader):                     # past: the board now, one move ago, two moves ago
    import numpy as np
    pic = lambda s: np.array([s >> i & 1 for i in range(P)], np.float32).reshape(N, N)
    for k in range(3):
        out, works = reader.lost(*past[min(k, len(past)-1)]); planes[14 + k] = pic(out)
        if k == 0: planes[17] = pic(sum_or(m for g, m, black, n in works if n == 2 and black == (to_play == 2)))
    return planes
def sum_or(it):
    o = 0
    for x in it: o |= x
    return o
if __name__ == "__main__":
    import time; t0 = time.time(); from katago import *
    torch.manual_seed(1); net = network()
    if len(sys.argv) > 2 and sys.argv[1] == "wild":         # games of random moves: many captures, kos, and groups in trouble
        r = np.random.default_rng(3); test = []
        for _ in range(int(sys.argv[2])):
            b = goban.Board(); c = 1
            for t in range(P + 9):
                L = legal(b, c); f = np.nonzero(L[:P])[0]
                if len(f) == 0: break
                if t > 8 and t % 25 == 0: test.append((copy.deepcopy(b), c, *features(b, c), L))
                a = int(r.choice(f)); b.play(c, (a % N, a // N)); c = 3 - c
    else: test = played(range(12, 40), 11)
    S = np.stack([r[2] for r in test]); S0 = S.copy(); S0[:, 14:18] = 0; G = np.stack([r[3] for r in test]); L = np.stack([r[4] for r in test]); o = engine(); K0 = [ask(o, r[0].moves) for r in test]
    pol = np.stack([np.append(np.array(r["policy"]).reshape(-1), r["policyPass"]) for r in K0]); ok = ~np.isnan(pol); ok[:, P] = True; kp = np.nan_to_num(pol); kw = np.array([r["whiteWin"] if t[1] == 2 else r["whiteLoss"] for r, t in zip(K0, test)])
    print(f"{len(test)} positions on {N} x {N}; allowed moves the same as KataGo's in {int((ok == L).all(1).sum())}")
    for title, X in (("ladders left out", S0), ("ladders read", S)):
        a = full(net, X, G); p = np.where(L, a[0], -1e9); p = np.exp(p - p.max(1, keepdims=True)); p /= p.sum(1, keepdims=True); gap = np.abs(p - kp).max(1)
        print(f"{title}: policy off by at most {gap.max():.4f}, more than 0.001 in {int((gap > 1e-3).sum())} of {len(test)}; win chance off by at most {np.abs(a[1][:, 0] - kw).max():.4f}")
    bad = np.nonzero(gap > 1e-3)[0]; print("ladder stones in", int((S[:, 14].sum((1, 2)) > 0).sum()), "positions; first wrong ones", bad[:8].tolist(), f"; {time.time()-t0:.0f} s"); o.close()
