"""Reads the picture the whole core drew (test/tb_core.v): the five numbered moves must be the five KataGo's network likes best on the empty board.
  python3 tools/core.py picture.raw"""
import os, re, sys
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]; os.chdir(TOP)
from pocket import *; from katago import *
raw = open(sys.argv[1], "rb").read(); q = np.frombuffer(raw, np.uint8).reshape(720, 800); glyphs = re.findall(r'"([.#|]{41})"', open("src/Shapes.hs").read())[:10]; got = {}
for i in range(P):
    x, y = 8 + 37 * (i % 19), 8 + 37 * (i // 19); t = "|".join("".join("#" if q[y + 9 + 3*b, x + 12 + 3*a] == 0 else "." for a in range(5)) for b in range(7))
    if t in glyphs: got[glyphs.index(t)] = i
s, g = features(goban.Board(), 1); a = np.frombuffer(Network().look(s.astype(np.uint8).tobytes(), np.rint(g * 4096).astype("<i2").tobytes()), "<i2").astype(int); want = np.argsort(-a[1:P+1], kind="stable")[:5].tolist()
show = lambda w: " ".join(name((i % 19, i // 19)) for i in w); mine = [got.get(k, -1) for k in range(1, 6)]
print("the whole core, from the memory chip's pins to the pixels: five moves", show(m for m in mine if m >= 0), "wanted", show(want)); print("PASS" if mine == want else "FAIL")
