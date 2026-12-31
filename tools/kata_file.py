"""Reads KataGo's own network file (.bin.gz) into the model in tools/kata_net.py."""
import gzip, sys, numpy as np, torch
sys.path.insert(0, "tools"); from board import *; import kata_net
def pieces(path):                                           # name -> list of number blocks, in the file's order
    d = gzip.open(path).read(); i = 0; words = []; out = {}; left = 0
    while i < len(d):
        while d[i:i+1].isspace(): i += 1
        if i >= len(d): break
        if d[i:i+5] == b"@BIN@":
            if left == 0:                                   # what comes is told by the numbers after the last name
                k = max(j for j, w in enumerate(words) if w.startswith("model.")); who = words[k]; a = [float(w) for w in words[k+1:]]
                if len(a) == 6: shape, left = (int(a[0]), int(a[1]), int(a[2]), int(a[3])), 1
                elif len(a) == 4: shape, left = (int(a[0]),), 2 + int(a[2]) + int(a[3])          # a norm: mean, spread, gain if any, bias if any
                elif len(a) == 2: shape, left = (int(a[0]), int(a[1])), 1
                elif len(a) == 1: shape, left = (int(a[0]),), 1
                else: raise ValueError((who, a))
            n = int(np.prod(shape)); out.setdefault(who, []).append(np.frombuffer(d, "<f4", n, i + 5).reshape(shape)); i += 5 + 4 * n; left -= 1; words = [] if left == 0 else words
        else:
            j = i
            while not d[j:j+1].isspace(): j += 1
            words.append(d[i:j].decode()); i = j
    return out
# the shape of KataGo's b18c384nbt networks: 18 blocks, five of which also look at the whole board at once
SHAPE = dict(trunk_num_channels=384, mid_num_channels=192, gpool_num_channels=64, p1_num_channels=48, g1_num_channels=48, v1_num_channels=48, v2_size=128)
def load(path, side):
    net = kata_net.KataNet(SHAPE, side=side, gpool_blocks=[i in (2, 5, 8, 11, 14) for i in range(18)])
    f = pieces(path); used = set(); t = lambda x: torch.tensor(np.array(x))
    with torch.no_grad():
        [p.zero_() for p in net.parameters()]
        for n, m in net.named_modules():
            k = "model." + n
            # the file holds only what the engine uses: policy channels 0 and 5 of 6, the first 4 score numbers of 10 (and 2 others)
            keep = [0, 5] if "conv2p" in n or "linear_pass" in n else [0, 1, 2, 3] if "miscvalue" in n else slice(None)
            if isinstance(m, torch.nn.Conv2d) and k in f: m.weight[keep] = t(f[k][0]).permute(3, 2, 0, 1); used.add(k)     # a folded 3 x 3 + 1 x 1 pair comes as one
            elif isinstance(m, torch.nn.Linear):
                w = t(f[k][0]).T; m.weight[keep] = w[:4] if "miscvalue" in n else w; used.add(k)
                if m.bias is not None: q = k.replace("linear_", "bias_").replace("linear2", "bias2"); v = t(f[q][-1]); m.bias[keep] = v[:4] if "miscvalue" in n else v; used.add(q)
            elif isinstance(m, kata_net.Norm):
                z = f[k]; used.add(k); m.beta.copy_(t(z[-1])[None, :, None, None]); assert np.abs(z[0]).max() == 0
                if len(z) == 4: g = z[2] / np.sqrt(z[1] + 1e-20)
                else: g = 1 / np.sqrt(z[1] + 1e-20)
                if m.gamma is not None: m.gamma.copy_(t(g)[None, :, None, None] / (m.scale or 1.0))
                else: assert np.allclose(g, m.scale or 1.0, rtol=1e-4), (k, g[:3], m.scale)
    return net.eval(), sorted(set(f) - used)
