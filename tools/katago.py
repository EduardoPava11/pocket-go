# KataGo's whole network as a program for our machine, in whole numbers only. The board is 19 x 19.
#   python3 tools/katago.py measure            does it still play like KataGo? (made-up games it plays against itself)
#   python3 tools/katago.py tape test/data19   writes the tape, the assembly listing, three real positions and every number to match
#
# The machine: pictures X (384), M and T (198 each) in 16 bits, a small memory V for whole-board values, and one input
# memory Q (396 channels, 9 bits). An instruction has a curve half and a run half, either may be missing.
#   curve: t = clamp((v * gain + offset) >> 16, 0, 1023), q = table[t]; with "pool" the sum and the largest q of each
#          channel over the board also go to V (sums from place 0, largest from place 66)
#   run:   s = the 3 x 3 or 1 x 1 layer of q; r = (s * ratio + half) >> 18; written to a picture, or added to it
import sys, os, copy, json, time
from board import *
import numpy as np, torch, torch.nn.functional as F
import kata_net, kata_file
def network(): return kata_file.load(MODEL, N)[0].to(dev).eval()
SH = 2                                    # the sums over a 19 x 19 board lose their last 2 bits, to fit 16
K, J, ROOM = 16, 18, 2.0                                   # ROOM: the 16 bit pictures hold twice the largest number seen
# the answers, in units the circuit uses as they are: moves and pass on one scale; who owns a point, 256 = a half;
# win, loss and no result in 64ths; the two scores in tenths of a point (the network counts in twenties)
MOVES, OWNER, VALUE = 1/512, np.arctanh(0.5)/256, np.array([1/64, 1/64, 1/64, 1/200, 1/200])
mish = lambda u: u * np.tanh(np.logaddexp(0, u))
dev = "mps" if torch.backends.mps.is_available() else "cpu"

# ---------------------------------------------------------------- positions: the network plays itself
import ladders
_read = {}
def ladder(moves):                                          # the ladders after these moves: lost stones, moves that start one on Black, on White
    k = tuple(moves)
    if k not in _read:
        b = goban.Board(); [b.play(c, p) for c, p in moves]; out, w = ladders.Reader().lost(*ladders.bits(b)); _read[k] = (out, *(ladders.sum_or(m for g, m, black, n in w if n == 2 and black == who) for who in (True, False)))
    return _read[k]
def given(n):                                               # the board with n stones given to Black, where KataGo's own fixed_handicap puts them. White moves first
    a, m, z = 3, N // 2, N - 4; b = goban.Board(); b.given = n if n > 1 else 0
    corners = [(z, a), (a, z), (a, a), (z, z)]; sides = [(a, m), (z, m), (m, a), (m, z)]
    for p in ([] if n < 2 else corners[:n] if n < 5 else corners + sides[:(n - 4) // 2 * 2] + [(m, m)] * (n % 2)): b.play(1, p)
    return b
def features(b, c):                                         # the network's input, with KataGo's ladder pictures
    n = getattr(b, "given", 0); q = goban.Board(); q.g, q.ko, q.moves = b.g, b.ko, b.moves[n:]              # given stones are not moves, but they count as played: compared with KataGo's own numbers
    s, g = goban.features(q, c, .5 + n if n else 6.5); pic = lambda v: np.array([v >> i & 1 for i in range(P)], np.float32).reshape(N, N)
    for k in range(3): s[14 + k] = pic(ladder(b.moves[:max(len(b.moves) - k, n)])[0])
    s[17] = pic(ladder(b.moves)[1 if c == 2 else 2]); return s, g
def turned(b, c):                                           # the same board as if the other side were to move: the stones change places, no moves before it, no ko, the points White starts with turned round
    s, g = features(b, c); s, g = s.copy(), g.copy(); s[[1, 2]] = s[[2, 1]]; s[6] = 0; s[9:14] = 0; g[:5] = 0; g[14] = 0; g[5] = -g[5]
    v = ladder(b.moves)[1 if c == 1 else 2]; s[17] = np.array([v >> i & 1 for i in range(P)], np.float32).reshape(N, N); return s, g
def legal(b, c):
    out = np.zeros(P + 1, bool); out[P] = True
    for y in range(N):
        for x in range(N):
            if b.g[y][x] or b.ko == (x, y): continue
            t = goban.Board(); t.g = [r[:] for r in b.g]; t.ko = b.ko
            try: t.play(c, (x, y)); out[y*N+x] = True
            except AssertionError: pass
    return out
@torch.no_grad()
def full(net, S, G, bs=64):
    o = [net(torch.tensor(S[i:i+bs], device=dev), torch.tensor(G[i:i+bs], device=dev)) for i in range(0, len(S), bs)]
    return [torch.cat([q[k] for q in o]).float().cpu().numpy() for k in range(5)]
def games(net, count, seed, cap=70):
    r = np.random.default_rng(seed); bs = [goban.Board() for _ in range(count)]; live = list(range(count)); recs = []
    for t in range(cap):
        if not live: break
        c = 1 + t % 2; f = [features(bs[i], c) for i in live]; L = [legal(bs[i], c) for i in live]
        p = full(net, np.stack([a for a, _ in f]), np.stack([b for _, b in f]))[0]; nxt = []
        for k, i in enumerate(live):
            recs.append((copy.deepcopy(bs[i]), c, f[k][0], f[k][1], L[k]))
            q = np.where(L[k], p[k], -1e9); temp = 1.6 if t < 8 else 0.7; q = np.exp((q-q.max())/temp); q /= q.sum()
            a = r.choice(P + 1, p=q); bs[i].play(c, None if a == P else (a % N, a // N))
            if not (a == P and len(bs[i].moves) > 1 and bs[i].moves[-2][1] is None): nxt.append(i)
        live = nxt
    return recs
def records():                                              # 40 games KataGo's 19 x 19 network played against itself, until two passes in a row
    import re; at = lambda m: None if m in ("", "tt") else (ord(m[0]) - 97, ord(m[1]) - 97); out = []
    for l in open(DATA + "/games.sgf"):
        g = [(1 if c == "B" else 2, at(m)) for c, m in re.findall(r";([BW])\[([a-s]{0,2}|tt)\]", l)]
        out.append(g[:next((k + 1 for k in range(1, len(g)) if g[k][1] is None and g[k-1][1] is None), len(g))])
    return out
def _one(a):                                                # every so many moves of one game: the board, its pictures, what is allowed
    mv, every = a; b = goban.Board(); out = []
    for t, (c, p) in enumerate(mv):
        if t % every == every - 1 and t: out.append((copy.deepcopy(b), c, *features(b, c), legal(b, c)))
        b.play(c, p)
    return out
def played(which, every):
    from multiprocessing import get_context; g = records()
    with get_context("fork").Pool(10) as pool: return [r for q in pool.map(_one, [(g[i], every) for i in which], 1) for r in q]

def uneven(which, every=11):                                # boards from the uneven games of tools/uneven.py: stones given to Black, a weak side, leads of hundreds of points
    from multiprocessing import get_context; from uneven import ready; g = json.load(open(DATA + "/uneven.json"))
    with get_context("fork").Pool(10) as pool: return [(None, x[3], *x[:3]) for x in pool.map(ready, [(g[i]["given"], g[i]["moves"][:t]) for i in which for t in range(0, len(g[i]["moves"]), every)], 4)]
# ---------------------------------------------------------------- what the numbers look like, seen on the calibration games
def look(net, S, G):
    seen = {}; hooks = []
    def big(name, x): seen[name] = max(seen.get(name, 0.0), float(x.abs().max()))
    def chans(name, x): v = x.abs().flatten(2).amax(2).amax(0).cpu().numpy(); seen[name] = np.maximum(seen.get(name, 0), v)
    def act(name, norm, x):
        u = norm(x); m = kata_net.mish(u); d = seen.setdefault(name, dict(lo=0.0, hi=1.0, s=[]))
        d["lo"] = min(d["lo"], float(u.min())); d["hi"] = max(d["hi"], float(u.max())); d["s"].append(m.flatten()[torch.randint(0, m.numel(), (20000,), device=m.device)].cpu().numpy())
        mean, mx = m.mean((2, 3)), m.amax((2, 3)); chans(name + ".mean", mean[:, :, None]); chans(name + ".max", mx[:, :, None])
    def on(m, f): hooks.append(m.register_forward_hook(lambda *z: (f(*z), None)[1]))      # only look, never change
    for i, b in enumerate(net.blocks):
        on(b, lambda m, a, o, i=i: (big("X", a[0]), big("X", o), act(f"{i}.p", b_[i].normactconvp.norm, a[0])))
        on(b.normactconvp, lambda m, a, o, i=i: big(f"{i}.M", o)); on(b.normactconvq, lambda m, a, o, i=i: act(f"{i}.q", m.norm, a[0]))
        for j, r in enumerate(b.blockstack):
            on(r, lambda m, a, o, i=i: big(f"{i}.M", o)); on(r.normactconv1, lambda m, a, o, i=i, j=j: (big(f"{i}.{j}.T", o), act(f"{i}.{j}.1", m.norm, a[0])))
            on(r.normactconv2, lambda m, a, o, i=i, j=j: act(f"{i}.{j}.2", m.norm, a[0]))
            cp = r.normactconv1.convpool
            if cp is not None: on(cp.conv1r, lambda m, a, o, i=i, j=j: big(f"{i}.{j}.T", o)); on(cp.conv1g, lambda m, a, o, i=i, j=j, cp=cp: (big(f"{i}.{j}.G", o), act(f"{i}.{j}.g", cp.normg, o)))
    b_ = net.blocks; P, V = net.policy_head, net.value_head
    on(net.conv_spatial, lambda m, a, o: big("X", o)); on(net.norm_trunkfinal, lambda m, a, o: act("final", m.forward, a[0]))
    on(P.conv1p, lambda m, a, o: big("P", o)); on(P.bias2, lambda m, a, o: (big("P", a[0]), act("p2", m.forward, a[0]))); on(P.conv1g, lambda m, a, o: (big("P", o), act("pg", P.biasg, o)))
    on(V.conv1, lambda m, a, o: (big("P", o), act("v1", V.bias1, o))); on(V.linear2, lambda m, a, o: (big("L2", o), act("v2", lambda x: x, o[:, :, None, None])))
    on(V.linear_valuehead, lambda m, a, o: big("value.2", o)); on(V.linear_miscvaluehead, lambda m, a, o: big("value.2", o[:, [0, 2]])); on(V.conv_ownership, lambda m, a, o: big("owner", o))
    on(P.conv2p, lambda m, a, o: big("policy", o)); on(P.linear_pass, lambda m, a, o: big("pass", o)); full(net, S, G); [h.remove() for h in hooks]
    return seen

def ranges(net):                                            # how much room every number needs
    st = lambda R: (np.stack([r[2] for r in R]), np.stack([r[3] for r in R]))
    # even games alone are not enough: with nine stones given, blocks 8 and 11 and the last step run out of room, and the count was 70 points wrong. So:
    # the pictures, 16 bits, get room for everything seen; the curves, 9 bits, for leads up to 60 points; the last curve gets a second one on top, up to 120
    even = look(net, *st(played(range(12), 9))); U = uneven(range(20)); lead = np.abs(full(net, *st(U))[2])[:, 0]; near, far, every = (look(net, *st([u for u, l in zip(U, lead) if l < m])) for m in (60, 120, 1e9)); out = {}
    for k, v in even.items():
        if isinstance(v, dict): out[k] = dict(lo=min(v["lo"], near[k]["lo"]), hi=max(v["hi"], near[k]["hi"]), s=v["s"] + near[k]["s"])
        else: out[k] = max(v, every[k]) if np.ndim(v) == 0 else np.maximum(v, near[k])
    out["v2.far"] = far["v2"]["hi"]; return out

# ---------------------------------------------------------------- the program
def short_weights(w):                                       # 8 bits, one scale for each output, the one with the least squared error
    f = w.reshape(len(w), -1); mx = np.maximum(np.abs(f).max(1, keepdims=True), 1e-12); best = err = None
    for c in np.linspace(0.6, 1.0, 35):
        st = mx * c / 127; q = np.clip(np.rint(f / st), -127, 127); e = ((q*st - f)**2).sum(1, keepdims=True)
        if best is None: best, err, sc = q, e, st
        else: k = e < err; best, err, sc = np.where(k, q, best), np.where(k, e, err), np.where(k, st, sc)
    return best.reshape(w.shape).astype(np.int64), sc[:, 0]
def build(net, seen):
    d = lambda t: t.detach().cpu().double().numpy(); prog = []
    sX = ROOM * seen["X"] / 32767
    def curve(name, src, start, s, g, be, pool=False):      # the norm and Mish in one table
        a = seen[name]; x = np.concatenate(a["s"]); top = min(((float(((np.clip(np.rint(x / (h/255)), -256, 255) * h/255 - x)**2).mean()), h) for h in a["hi"] * np.linspace(0.1, 1, 46)))[1]
        st = top / 255; u = np.linspace(0, top + 1, 4001); hi = float(np.interp(top, mish(u), u)); lo = max(a["lo"], -8.0); su = (hi - lo) / 1023
        tab = np.clip(np.rint(mish(lo + su * np.arange(1024)) / st), -256, 255).astype(np.int64)
        g = np.broadcast_to(np.asarray(g, float), be.shape); c = dict(name=name, src=src, start=start, cin=len(be), pool=pool, tab=tab, st=st, ends=hi,
          gain=np.rint(s * g / su * 2**K).astype(np.int64), off=np.rint((be - lo) / su * 2**K + 2**(K-1)).astype(np.int64)); assert np.abs(c["gain"]).max() < 2**19 and np.abs(c["off"]).max() < 2**27; return c
    def whole(name, tops, s):                               # whole-board values: every channel gets its own scale, no curve
        gain = np.minimum(np.rint(250 * 2**K / np.maximum(tops / s * 1.25, 1)), 2**19-1).astype(np.int64)
        return dict(name=name, src="V", start=0, cin=len(tops), pool=False, st=1.0, unit=s * 2**K / gain, gain=gain, off=np.full(len(tops), 512 * 2**K + 2**(K-1)), tab=np.clip(np.arange(1024) - 512, -256, 255))
    def run(name, w, st, dst, start, so, adds=False):
        w = w if w.ndim == 4 else w[:, :, None, None]; k, sw = short_weights(w)
        if so is None: so = max(ROOM * seen[name] / 32767, float((st * sw).max()) * 1.001)      # an answer: its own scale, never finer than one step of the sum
        ratio = np.maximum(np.rint(st * sw / so * 2**J), 1).astype(np.int64); assert ratio.max() < 2**18, (name, ratio.max())
        return dict(name=name, k=k, ratio=ratio, dst=dst, start=start, adds=adds, so=so)
    both = lambda m: d(m.conv.weight) if m.conv1x1 is None else fold(d(m.conv.weight), d(m.conv1x1.weight))
    def fold(w, o): w = w.copy(); w[:, :, 1, 1] += o[:, :, 0, 0]; return w
    def norm(n): g = d(n.gamma).ravel() if n.gamma is not None else 1.0; return g * (n.scale or 1.0), d(n.beta).ravel()
    def add(c, *runs):
        for i, r in enumerate(runs): prog.append((c if i == 0 else None, r))
    pooled = lambda w, c, off=N-14.0: np.concatenate([w[:, :c] + off/10 * w[:, c:2*c], np.zeros((len(w), 66 - c)), w[:, 2*c:]], 1)
    tops = lambda name, c: np.concatenate([seen[name + ".mean"], np.zeros(66 - c), seen[name + ".max"]])
    def from_pool(name, w, c, st, mx=True):                 # sums are q x the points, the largest is q itself
        t = tops(name, c) if mx else seen[name + ".mean"]; per = np.concatenate([np.full(min(66, len(t)), 2**SH/P), np.ones(max(len(t) - 66, 0))])
        v = whole(name + ".whole", t / per, st); return v, w * (v["unit"] * per)[None]
    # the first look at the board: 22 planes of 0 and 1 in M, 19 numbers in V
    c0 = dict(name="planes", src="M", start=0, cin=22, pool=False, st=1/128, gain=np.full(22, 2**K), off=np.full(22, 512 * 2**K), tab=np.where(np.arange(1024) > 512, 128, 0))
    add(c0, run("first", d(net.conv_spatial.weight), 1/128, "X", 0, sX))
    v = whole("numbers", np.full(19, 1.0), 2.0**-12); add(v, run("first.numbers", d(net.linear_global.weight) * v["unit"][None], 1.0, "X", 0, sX, True))
    for i, b in enumerate(net.blocks):
        sM = ROOM * seen[f"{i}.M"] / 32767; c = curve(f"{i}.p", "X", 0, sX, *norm(b.normactconvp.norm)); add(c, run(f"{i}.p", both(b.normactconvp), c["st"], "M", 0, sM))
        for j, r in enumerate(b.blockstack):
            sT = ROOM * seen[f"{i}.{j}.T"] / 32767; c = curve(f"{i}.{j}.1", "M", 0, sM, *norm(r.normactconv1.norm)); cp = r.normactconv1.convpool
            if cp is None: add(c, run(f"{i}.{j}.1", both(r.normactconv1), c["st"], "T", 0, sT))
            else:
                sG = ROOM * seen[f"{i}.{j}.G"] / 32767; add(c, run(f"{i}.{j}.1", d(cp.conv1r.weight), c["st"], "T", 0, sT), run(f"{i}.{j}.g", d(cp.conv1g.weight), c["st"], "T", 132, sG))
                g = curve(f"{i}.{j}.g", "T", 132, sG, *norm(cp.normg), pool=True); prog.append((g, None))
                v, w = from_pool(f"{i}.{j}.g", pooled(d(cp.linear_g.weight), 64), 64, g["st"]); add(v, run(f"{i}.{j}.whole", w, 1.0, "T", 0, sT, True))
            c = curve(f"{i}.{j}.2", "T", 0, sT, *norm(r.normactconv2.norm)); add(c, run(f"{i}.{j}.2", both(r.normactconv2), c["st"], "M", 0, sM, True))
        c = curve(f"{i}.q", "M", 0, sM, *norm(b.normactconvq.norm)); add(c, run(f"{i}.q", both(b.normactconvq), c["st"], "X", 0, sX, True))
    # the answers. KataGo leans its policy a fifth toward its sixth channel, so one channel is enough
    H, V = net.policy_head, net.value_head; sP = ROOM * seen["P"] / 32767; lean = lambda w: (w[:1] * 0.8 + w[5:6] * 0.2)
    n = net.norm_trunkfinal; c = curve("final", "X", 0, sX, n.scale, d(n.beta).ravel()); add(c, run("heads", np.concatenate([d(H.conv1p.weight), d(H.conv1g.weight), d(V.conv1.weight)]), c["st"], "M", 0, sP))
    g = curve("pg", "M", 48, sP, 1.0, d(H.biasg.beta).ravel(), pool=True); prog.append((g, None))
    v, w = from_pool("pg", np.concatenate([pooled(d(H.linear_g.weight), 48), pooled(lean(d(H.linear_pass.weight)), 48)]), 48, g["st"])
    add(v, run("policy.whole", w[:48], 1.0, "M", 0, sP, True), run("pass", w[48:], 1.0, "T", 0, MOVES))
    c = curve("p2", "M", 0, sP, 1.0, d(H.bias2.beta).ravel()); add(c, run("policy", lean(d(H.conv2p.weight)), c["st"], "T", 6, MOVES))
    c = curve("v1", "M", 96, sP, 1.0, d(V.bias1.beta).ravel(), pool=True); add(c, run("owner", d(V.conv_ownership.weight), c["st"], "T", 12, OWNER))
    w = d(V.linear2.weight); w = w[:, :48] + (N-14)/10 * w[:, 48:96] + ((N-14)**2/100 - 0.1) * w[:, 96:]; sL = ROOM * seen["L2"] / 32767
    v, w = from_pool("v1", w, 48, c["st"], mx=False); sL = max(sL, float(short_weights(w[:, :, None, None])[1].max()) * 1.001); add(v, run("value.1", w, 1.0, "M", 0, sL))
    c = curve("v2", "M", 0, sL, 1.0, d(V.linear2.bias)*0); r = run("value.2", np.concatenate([d(V.linear_valuehead.weight), d(V.linear_miscvaluehead.weight)[[0, 2]]]), c["st"], "T", 18, VALUE)
    # linear2's own bias belongs before the curve: put it in the offsets
    su = 2**K * sL / c["gain"][0]; c["off"] = c["off"] + np.rint(d(V.linear2.bias) / su * 2**K).astype(np.int64)
    # what lies beyond the end of that curve goes through a second one, coarser, and is added: great leads count, and small ones stay sharp
    more = None
    if seen.get("v2.far", 0) > c["ends"]:
        a, z = c["ends"], seen["v2.far"]; s2 = (z - a) / 1023; st2 = float(mish(z) - mish(a)) / 255; gain = np.rint(np.full(len(c["gain"]), sL / s2 * 2**K)).astype(np.int64)
        c2 = dict(name="v2.far", src="M", start=0, cin=len(gain), pool=False, st=st2, gain=gain, off=np.rint((d(V.linear2.bias) - a) / s2 * 2**K + 2**(K-1)).astype(np.int64), tab=np.clip(np.rint((mish(a + s2 * np.arange(1024)) - mish(a)) / st2), 0, 255).astype(np.int64))
        more = (c2, run("value.far", np.concatenate([d(V.linear_valuehead.weight), d(V.linear_miscvaluehead.weight)[[0, 2]]]), st2, "T", 18, VALUE, True))
    # the last bias rides on two channels that always say 255 and 1
    bias = np.concatenate([d(V.linear_valuehead.bias), d(V.linear_miscvaluehead.bias)[[0, 2]]]); _, sw = short_weights(np.concatenate([d(V.linear_valuehead.weight), d(V.linear_miscvaluehead.weight)[[0, 2]]])[:, :, None, None])
    b = np.rint(bias / (sw * c["st"])).astype(np.int64); hi = np.rint(b / 255).astype(np.int64); lo = b - 255 * hi; assert np.abs(hi).max() < 128 and np.abs(lo).max() < 128
    r["k"] = np.concatenate([r["k"], hi[:, None, None, None], lo[:, None, None, None]], 1); at = [int(np.nonzero(c["tab"] == q)[0][0]) for q in (255, 1)]
    c["gain"] = np.append(c["gain"], [0, 0]); c["off"] = np.append(c["off"], [a * 2**K for a in at]); c["cin"] += 2; add(c, r)
    if more: add(*more)
    sO = {r["name"]: r["so"] for _, r in prog if r is not None}; return prog, sO

# ---------------------------------------------------------------- the machine, in numbers
@torch.no_grad()
def machine(prog, S, G, on=dev, keep=None):
    n = len(S); I = torch.int64; pic = dict(X=torch.zeros(n, 384, P, dtype=I, device=on), M=torch.zeros(n, 198, P, dtype=I, device=on), T=torch.zeros(n, 198, P, dtype=I, device=on)); V = torch.zeros(n, 132, dtype=I, device=on)
    pic["M"][:, :22] = torch.tensor(S.reshape(n, 22, P)).round().to(I).to(on); V[:, :19] = torch.tensor(np.rint(G * 4096).astype(np.int64)).to(on); hot = 0; clipped = 0
    for c, r in prog:
        if c is not None:
            v = V[:, :c["cin"], None].expand(n, c["cin"], P) if c["src"] == "V" else pic[c["src"]][:, c["start"]:c["start"]+c["cin"]]
            t = ((v * torch.tensor(c["gain"], device=on)[None, :, None] + torch.tensor(c["off"], device=on)[None, :, None]) >> K).clamp(0, 1023); q = torch.tensor(c["tab"], device=on)[t]
            if c["pool"]: V[:, :c["cin"]] = q.sum(2) >> SH; V[:, 66:66+c["cin"]] = q.amax(2)
        if r is not None:
            k = r["k"]; s = F.conv2d(q.float().view(n, -1, N, N), torch.tensor(k, dtype=torch.float32, device=on), padding=k.shape[2]//2).round().to(I).view(n, -1, P); hot = max(hot, int(s.abs().max()))
            a = (s * torch.tensor(r["ratio"], device=on)[None, :, None] + 2**(J-1)) >> J; e = r["start"] + len(k)
            if r["adds"]: a = a + pic[r["dst"]][:, r["start"]:e]
            b = a.clamp(-32768, 32767); clipped += int((a != b).sum()); pic[r["dst"]][:, r["start"]:e] = b
            if keep is not None: keep.append(b[0].cpu().numpy())
    assert hot < 2**24, hot                                 # below this, 32 bit floats add whole numbers exactly
    return pic["T"].cpu().numpy(), hot, clipped
def answers(T, sO):
    p = np.concatenate([T[:, 6] * sO["policy"], T[:, :1, 0] * sO["pass"]], 1); v = T[:, 18:23, 0] * sO["value.2"]; w = np.exp(v[:, :3] - v[:, :3].max(1, keepdims=True)); w /= w.sum(1, keepdims=True)
    return [p, w, v[:, 4:5] * 20, v[:, 3:4] * 20, np.tanh(T[:, 12] * sO["owner"])]
def play(prog, sO, S, G, bs=48):
    o = []; hot = clip = 0
    for i in range(0, len(S), bs): T, h, c = machine(prog, S[i:i+bs], G[i:i+bs]); o.append(answers(T, sO)); hot = max(hot, h); clip += c
    return [np.concatenate([a[k] for a in o]) for k in range(5)], hot, clip

if __name__ == "__main__":
    t0 = time.time(); torch.manual_seed(1); net = network(); prog, sO = build(net, ranges(net)); print(f"{len(prog)} instructions, {time.time()-t0:.0f} s")
    import hashlib; h = hashlib.sha256()
    for c, r in prog: [h.update(np.asarray(x[k]).astype(np.int64).tobytes()) for x, ks in ((c, ("gain", "off", "tab")), (r, ("k", "ratio"))) if x is not None for k in ks]
    print("the tape's fingerprint:", h.hexdigest()[:16])
    if sys.argv[1] == "measure":
        test = played(range(12, 40), 7); S = np.stack([r[2] for r in test]); G = np.stack([r[3] for r in test]); L = np.stack([r[4] for r in test])
        a = full(net, S, G); b, hot, clip = play(prog, sO, S, G); pick = lambda p: np.where(L, p, -1e9).argmax(1); m, n = pick(a[0]), pick(b[0])
        def after(idx, mv):
            f = []
            for i, x in zip(idx, mv): q = copy.deepcopy(test[i][0]); q.play(test[i][1], None if x == P else (x % N, x // N)); f.append(features(q, 3 - test[i][1]))
            return -full(net, np.stack([x for x, _ in f]), np.stack([y for _, y in f]))[2][:, 0]
        d = np.nonzero(m != n)[0]; loss = (after(d, m[d]) - after(d, n[d])).sum() / len(S) if len(d) else 0.0
        print(f"{len(S)} test positions: same move {100*(m == n).mean():.1f}%, win chance off {100*np.abs(a[1][:,0]-b[1][:,0]).mean():.2f} points of 100, lead off {np.abs(a[2]-b[2]).mean():.2f}, owner off {np.abs(a[4]-b[4]).mean():.3f}, points lost a move {loss:.3f}")
        print(f"largest sum {hot} of 67,108,863; {clip} numbers hit the 16 bit limit; {time.time()-t0:.0f} s")
        if True:                                            # and the uneven games it was not measured on
            t = uneven(range(20, 40), 7); S, G, L = (np.stack([r[k] for r in t]) for k in (2, 3, 4)); a = full(net, S, G); b, hot, clip = play(prog, sO, S, G); e = np.abs(a[2] - b[2])[:, 0]; w = np.abs(a[2])[:, 0]
            print(f"{len(S)} uneven positions: same move {100*(pick(a[0]) == pick(b[0])).mean():.1f}%; lead off, by how far apart the players are: " + ", ".join(f"{lo} to {hi} points: {e[(w >= lo) & (w < hi)].mean():.1f} (worst {e[(w >= lo) & (w < hi)].max():.0f}, {int(((w >= lo) & (w < hi)).sum())} boards)" for lo, hi in ((0, 10), (10, 30), (30, 60), (60, 120), (120, 400)) if ((w >= lo) & (w < hi)).any()) + f"; {clip} numbers hit the limit")
    if sys.argv[1] == "tape":
        out = sys.argv[2]; mv = records()[20]; boards = []
        for n in (120, 121, 201):                   # three boards from one game
            b = goban.Board(); [b.play(*m) for m in mv[:n]]; boards.append((b, 1 + n % 2, *features(b, 1 + n % 2)))
        PIC = dict(X=0, M=1, T=2, V=3); ROW = 15; words = []; asm = [f"; KataGo's {N} x {N} network, {len(prog)} instructions. curve: read pictures through a curve; run3, run1: a 3 x 3 or 1 x 1 layer", ""]; ticks = 0
        def pack(*f):                                       # (value, bits), first one on top
            v = n = 0
            for x, b_ in f: assert 0 <= int(x) < 2**b_, (x, b_); v = (v << b_) | int(x); n += b_
            assert n <= 48; return v << (48 - n)
        blob = bytearray(); put = lambda v: blob.extend(int(v).to_bytes(6, "big"))
        for c, r in prog:
            src = PIC[c["src"]] if c else 0; cin = c["cin"] if c else 0; wide = r is not None and r["k"].shape[2] == 1
            kin = r["k"].shape[1] if r else 0; passes = -(-kin // (198 if wide else 22)) if r else 0; outs = len(r["k"]) if r else 0
            put(pack((c is not None, 1), (r is not None, 1), (0, 1), (bool(c and c["pool"]), 1), (wide, 1), (bool(r and r["adds"]), 1), (src, 2), (PIC[r["dst"]] if r else 0, 2),
                     (r["start"] // 6 * P if r else 0, ROW), (passes, 4)))
            put(pack((cin, 9), (outs, 9), (passes * outs, 11), (c["start"] // 6 if c else 0, 6), (r["start"] // 6 if r else 0, 6)))      # the first channel it reads and writes, in sixes
            if c:
                assert c["start"] % 6 == 0
                for a, o in zip(c["gain"], c["off"]): put(((int(a) & 0xfffff) << 28) | (int(o) & 0xfffffff))
                for q in c["tab"].reshape(256, 4): put(sum((int(x) & 511) << (9 * (3 - j)) for j, x in enumerate(q)))
            if r:
                assert r["start"] % 6 == 0
                for a in r["ratio"]: put(a)
                k = r["k"]
                if wide: kk = np.concatenate([k[:, :, 0, 0], np.zeros((outs, passes * 198 - kin), np.int64)], 1).reshape(outs, passes, 9, 22).transpose(0, 1, 3, 2)
                else:    kk = np.concatenate([k, np.zeros((outs, passes * 22 - kin, 3, 3), np.int64)], 1)
                blob.extend(kk.reshape(-1).astype(np.int8).tobytes())
            line = f"curve {c['src']}+{c['start']:<3} {cin:>3}" + (" pool" if c["pool"] else "     ") if c else " " * 20
            asm.append(f"{line:<20}   " + (f"{'run1' if wide else 'run3'} {kin:>3} > {outs:<3} {'add' if r['adds'] else 'put'} {r['dst']}+{r['start']:<3}" if r else " " * 24) + f"   ; {(r or c)['name']}")
        put(pack((0, 1), (0, 1), (1, 1))); asm.append("halt"); blob.extend(bytes(-len(blob) % 48))
        open(out + "/net_tape.bin", "wb").write(blob); open("katago19.asm", "w").write("\n".join(asm) + "\n")
        w = bytearray(); pk = []; drawn = []; at = lambda k: name(None if k == P else (k % N, k // N))
        for b, who_plays, s, g in boards:
            S, G = s[None], g[None]; keep = []; T, hot, clip = machine(prog, S, G, on="cpu", keep=keep); assert (T == machine(prog, S, G)[0]).all(); it = iter(keep)
            for c, r in prog:
                if r is None: continue
                v = next(it).astype(np.int64); n = len(v); o = np.arange(n)[:, None]; pt = np.arange(P)[None]
                u = (PIC[r["dst"]] << (19 + ROW)) | ((o % 6) << (16 + ROW)) | ((r["start"] // 6 * P + o // 6 * P + pt) << 16) | (v & 65535); w.extend(u.reshape(-1).astype(">u8").view(np.uint8).reshape(-1, 8)[:, 3:].tobytes())
            pk += [(1, c % 6, c // 6 * P + i, int(s[c].reshape(-1)[i])) for c in range(22) for i in range(P)] + [(3, c % 6, c // 6, int(np.rint(g[c] * 4096))) for c in range(19)]
            a, m = full(net, S, G), answers(T, sO); L = legal(b, who_plays)
            drawn.append(dict(moves=len(b.moves), next=who_plays, mine=s[1].reshape(-1).astype(int).tolist(), theirs=s[2].reshape(-1).astype(int).tolist()))
            for who, z in (("KataGo", a), ("machine", m)):
                pr = np.where(L, z[0][0], -1e9); pr = np.exp(pr - pr.max()); pr /= pr.sum(); top = np.argsort(-pr)[:3]
                drawn[-1][who] = dict(moves=[round(float(x), 5) for x in pr], wins=float(z[1][0,0]), leads=float(z[2][0,0]))
                print(f"{who:8} {len(b.moves):2} moves played, {'black' if who_plays == 1 else 'white'} next: " + ", ".join(f"{at(k)} {100*pr[k]:.1f}%" for k in top) + f"; wins {100*z[1][0,0]:.1f}%, leads by {z[2][0,0]:.2f}")
        open(out + "/net_writes.bin", "wb").write(w); open(out + "/net_pokes.hex", "w").write("\n".join(f"{(a << (19 + ROW)) | (b_ << (16 + ROW)) | (r << 16) | (v & 65535):x}" for a, b_, r, v in pk) + "\n")
        json.dump(drawn, open(out + "/boards.json", "w"))
        print(f"tape {len(blob)/1e6:.2f} MB, {len(blob)//6} words; {len(w)//5//len(boards)} numbers to match on each board")
