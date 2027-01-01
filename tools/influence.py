"""The law of influence (src/Influence.hs), asked of whole games: which law tells best, from the stones alone, who owns an empty point when the game is over?
96 games of 240 moves, played by KataGo's network that imitates people of all strengths (test/data19/whole_games.npz; not games of people). Every tenth board is asked; who owns what in the
end is what KataGo's network says of the last board, asked for both sides. "Agreement" is the correlation, 1 would be always right.
  python3 tools/influence.py      (some seconds)"""
import os, sys, time
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools"]
import numpy as np
P = 361
def play(m):                                                # every board of a game, and what the network needs to look at the last one, for both sides
    import goban, katago
    b = goban.Board(); out = [np.zeros((19, 19), np.int8)]; m = [int(x) for x in m if x >= 0]
    for t, q in enumerate(m): b.play(1 + t % 2, None if q >= P else (q % 19, q // 19)); out.append(np.array(b.g, np.int8))
    return out[10::10], [katago.features(b, c) for c in (1, 2)]
def around(u, outside="edge"): p = np.pad(u, [(0, 0), (1, 1), (1, 1)], mode=outside); return p[:, :-2, 1:-1], p[:, 2:, 1:-1], p[:, 1:-1, :-2], p[:, 1:-1, 2:]
def main():
    import multiprocessing as mp, katago, field
    t0 = time.time(); moves = np.load(TOP + "/test/data19/whole_games.npz")["moves"]
    with mp.get_context("spawn").Pool(8) as pool: games = pool.map(play, list(moves), chunksize=3)
    net = katago.network(); own = katago.full(net, np.stack([f[0] for _, fs in games for f in fs]), np.stack([f[1] for _, fs in games for f in fs]), 32)[4].reshape(len(games), 2, 19, 19); own = (own[:, 0] - own[:, 1]) / 2
    b = np.concatenate([np.stack(o) for o, _ in games]); y = np.concatenate([np.repeat(w[None], len(o), 0) for (o, _), w in zip(games, own)]); move = np.concatenate([10 * (1 + np.arange(len(o))) for o, _ in games]); half = np.concatenate([np.full(len(o), i % 2) for i, (o, _) in enumerate(games)])
    s = np.where(b == 1, 1., np.where(b == 2, -1., 0.)); empty = b == 0; phases = [empty & k[:, None, None] for k in (move <= 50, (move > 50) & (move <= 120), move > 120)]
    print(f"{len(games)} games, {len(b)} boards; {(np.abs(own) > .5).mean():.0%} of the points clearly belong to somebody in the end\n\nagreement with the owner in the end        moves 10-50   60-120  130-    all three")
    def show(name, u): c = [np.corrcoef(u[m], y[m])[0, 1] for m in phases]; print(f"{name:42} {c[0]:.3f}      {c[1]:.3f}   {c[2]:.3f}   {np.mean(c):.3f}", flush=True)
    u = s
    for n in range(1, 401):
        u = np.where(s != 0, s, sum(around(u)) / 4)
        if n == field.STEPS: kept = u
        if n in (1, 4, 9, 16, 25, 36, 49, 64, 81, 100, 144, 400): show(f"a walk along the lines, {n} steps", u)
    far = {c: np.where(b == c, 0, 99.) for c in (1, 2)}      # how many steps to the nearest stone, past no stone of the other side
    for _ in range(60):
        for c in (1, 2): far[c] = np.where(b == c, 0, np.where(b == 3 - c, 99., np.minimum(far[c], np.minimum.reduce(around(far[c])) + 1)))
    show("whose is the nearest stone?", np.sign(far[2] - far[1])); z = 50. * s
    for _ in range(4): z = z + sum(np.sign(v) for v in around(z, "constant"))
    show("the rule of 1969 (Zobrist)", z)
    u = kept; miss = lambda f, m: ((f[m] - y[m]) ** 2).mean(); power = lambda p: np.sign(u) * np.abs(u) ** p; halves = [empty & (half == k)[:, None, None] for k in (0, 1)]
    print("\nwhat is an influence worth? The mean squared miss, if it is taken for the owner:", ", ".join(f"{n} {miss(f, empty):.3f}" for n, f in (("nothing said", 0 * u), ("as it is", u), ("its square", power(2)), ("its cube", power(3)))))
    print("the power that fits best, in each half of the games:", *(f"{min((miss(power(p), m), p) for p in np.arange(1, 3.01, .1))[1]:.1f}" for m in halves), "; how much of the square:", *(f"{(power(2)[m] * y[m]).sum() / (power(2)[m] ** 2).sum():.2f}" for m in halves), "(the circuit takes 15 sixteenths)")
    whole = np.stack([field.influence(k) for k in b[::40]]).reshape(-1, 19, 19) / field.ONE; print(f"\nthe circuit's whole numbers against exact ones, on {len(whole)} boards: never more than {np.abs(whole - u[::40]).max():.4f} apart; {time.time() - t0:.0f} s")
if __name__ == "__main__": main()
