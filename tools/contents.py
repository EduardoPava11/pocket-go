"""Has Quartus put into every memory what the Verilog says? No simulator can see that: it reads the Verilog, and the chip gets what Quartus made of it. Without its contents the small machine would run 4,096 empty steps.
Every memory with starting contents in the folder game/ of a build, word for word against the lists (.mif) that Quartus wrote down for itself: python3 tools/contents.py quartus/work/pocket      (pocket/build.sh asks it at the end)"""
import glob, os, re, sys
W = sys.argv[1]; want = {}; have = {}; bad = []
for p in sorted(glob.glob(W + "/game/*.v")):
    for b in re.findall(r"initial begin(.*?)\n  end\n", open(p).read(), re.S):
        k = re.search(r"(\w+)\s*=\s*\{(.*?)\};\s*for \(\w+=0; \w+ < (\d+);.*?begin\s*(\w+)\[(\d+)-1-\w+\] = \1\[\w+\*(\d+)\+:(\d+)\]", b, re.S)
        if not k: bad.append(f"{os.path.basename(p)}: contents written in a way that is not known here"); continue
        bits = "".join(format(int(v, 2 if kind == "b" else 10) * (-1 if sign else 1) % 2**int(w), f"0{w}b") for sign, w, kind, v in re.findall(r"(-?)\s*(\d+)'(b|sd|d)([0-9]+)", k.group(2)))
        n, wide = int(k.group(3)), int(k.group(6)); want[f"{os.path.basename(p)[:-2]} {k.group(4)}"] = [bits[i * wide:(i + 1) * wide] for i in range(n)]; len(bits) == n * wide or bad.append(f"{os.path.basename(p)}: not read to the end")
for p in glob.glob(W + "/db/*.mif"):
    s = open(p).read(); of = lambda x: re.search(x + r"\s*=\s*(\w+)", s).group(1); base = dict(BIN=2, HEX=16, UNS=10, DEC=10); n, wide, ar, dr = int(of("DEPTH")), int(of("WIDTH")), base[of("ADDRESS_RADIX")], base[of("DATA_RADIX")]; t = [None] * n
    for a, b, v in re.findall(r"\[?([0-9A-Fa-f]+)(?:\.\.([0-9A-Fa-f]+)\])?\s*:\s*([^;]+);", s[s.index("BEGIN"):]):
        v = v.split(); i = int(a, ar)
        for q in range(i, (int(b, ar) if b else i + len(v) - 1) + 1): t[q] = format(int(v[(q - i) % len(v)], dr), f"0{wide}b")
    have[p] = t
bad += [f"{n} is not what the Verilog says" for n, t in want.items() if t not in have.values()] + ([] if want else ["no memories found"])
print(*[f"NOT GOOD: {b}" for b in bad] or [f"the starting contents of all {len(want)} memories are in the chip as the Verilog has them, {sum(map(len, want.values())):,} words"], sep="\n"); sys.exit(bool(bad))
