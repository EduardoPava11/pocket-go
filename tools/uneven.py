"""Uneven games on 19 x 19: stones given to Black, and one side much weaker than the other, as a beginner meets them. They show how large the network's
numbers get, so that the 8 bit network has room for them:   python3 tools/uneven.py     writes test/data19/uneven.json (half to measure on, half to test with)"""
import os, sys, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from multiprocessing import get_context
from katago import *
def ready(a):
    n, mv = a; b = given(n); c = 2 if n else 1
    for m in mv: b.play(c, None if m < 0 else (m % N, m // N)); c = 3 - c
    s, g = features(b, c); return s, g, legal(b, c), c
if __name__ == "__main__":
    r = np.random.default_rng(29); games = [dict(given=n, weak=w, chance=float(k), moves=[]) for n, w, k in zip([0, 0, 2, 3, 4, 5, 6, 7, 8, 9] * 4, [1, 2, 2, 1, 2, 2, 1, 2, 2, 1, 2, 1, 1, 2, 1, 1, 2, 1, 1, 2] * 2, [3, 3, 1.95, 1.58, 3, 1.7, 2.4, 3, 1.95, 1.58] * 4)]
    with get_context("fork").Pool(10) as pool:
        net = network(); left = list(games)
        for t in range(250):
            X = pool.map(ready, [(g["given"], g["moves"]) for g in left], 1); f = full(net, np.stack([x[0] for x in X]).astype(np.float32), np.stack([x[1] for x in X]).astype(np.float32))[0]
            for k, g in enumerate(left):
                like = np.where(X[k][2], f[k], -1e9); luck = g["chance"] if X[k][3] == g["weak"] else .3; m = int((like + luck * r.gumbel(size=P + 1) * X[k][2]).argmax()) if like.argmax() != P else P; g["moves"].append(-1 if m == P else m)
            left = [g for g in left if g["moves"][-2:] != [-1, -1]]
            if not left: break
    json.dump(games, open(DATA + "/uneven.json", "w"), separators=(",", ":")); print(len(games), "games,", sum(len(g["moves"]) for g in games), "moves")
