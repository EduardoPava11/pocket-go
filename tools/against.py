"""The circuit's whole-number network and its inputs, held to KataGo itself (the engine on this Mac, one look, the board not turned).
  python3 tools/against.py [games]     our inputs leave KataGo's ladder pictures empty: what does that cost?"""
import sys, math, time
sys.path.insert(0, "tools"); t0 = time.time()
from katago import *
torch.manual_seed(1); net = network()
prog, sO = build(net, ranges(net))
test = played(range(12, 40), 7); S = np.stack([r[2] for r in test]); G = np.stack([r[3] for r in test]); L = np.stack([r[4] for r in test])
o = engine()
K0 = [ask(o, r[0].moves) for r in test]
pol = np.stack([np.append(np.array(r["policy"]).reshape(-1), r["policyPass"]) for r in K0]); legal_k = ~np.isnan(pol); legal_k[:, P] = True; print(f"legal points the same as KataGo's in {int((legal_k == L).all(1).sum())} of {len(test)} positions")
side = np.array([1 if r[1] == 2 else -1 for r in test]); win = np.array([r["whiteWin"] if r["whiteWin"] else 0 for r in K0]); win = np.where(side == 1, win, np.array([r["whiteLoss"] for r in K0])); kata = np.nan_to_num(pol, nan=-1).argmax(1)
full_ = full(net, S, G); ours = play(prog, sO, S, G)[0]; pick = lambda p: np.where(L, p, -1e9).argmax(1)
def lost(m):                                                # points lost a move, judged by KataGo itself after each of the two moves
    d = np.nonzero(m != kata)[0]; t = 0.0
    for i in d:
        a, b = (ask(o, test[i][0].moves + [(test[i][1], None if x == P else (x % N, x // N))])["whiteLead"] * side[i] for x in (kata[i], m[i])); t += a - b
    return t / len(m)
for title, a in (("KataGo's network", full_), ("the circuit, 8 bits", ours)):
    m = pick(a[0]); print(f"{title}: same move as KataGo {100*(m == kata).mean():.1f}%, win chance off {100*np.abs(a[1][:, 0] - win).mean():.2f} of 100 (worst {100*np.abs(a[1][:, 0] - win).max():.0f}), points lost a move {lost(m):.3f}")
o.close(); print(f"{len(test)} positions, {time.time()-t0:.0f} s")
