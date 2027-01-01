"""Reads the pictures the core drew in Analogue's frame (test/tb_frame.v).
  python3 tools/frame.py picture.raw NETWORK      the picture must say NETWORK FILE WRONG      (MEMORY: MEMORY FAULT)
  python3 tools/frame.py picture.raw PLAY         four pictures, every pixel of them: the five moves; nothing played under the Pocket's menu; one stone; an empty board again. PLAY10: and after ten more starts the five moves again"""
import os, sys
import numpy as np
from display import BODY, RIM, inks
out, what = os.path.abspath(sys.argv[1]), sys.argv[2]; look = lambda n: np.frombuffer(open(f"{out}.{n}", "rb").read(), np.uint8).reshape(720, 800, 3)
if what[:4] != "PLAY":
    q = inks(look(1)); size = {"NETWORK": 18, "MEMORY": 12}[what]; ys, xs = np.nonzero(q == BODY); wide = (xs.max() - xs.min() + 1) / 4 if len(xs) else 0
    ok = set(np.unique(q)) == {RIM, BODY} and abs(wide - (6 * size - 1)) <= 2 and ys.max() - ys.min() + 1 == 28
    print(f"the screen says {what}: one line, {wide:.0f} dots wide where {6 * size - 1} are wanted"); print("PASS" if ok else "FAIL"); sys.exit()
from core import compare, empty
says = empty(); good = True; a = [look(n) for n in range(1, 6 if what == "PLAY10" else 5)]
for rgb, (name, how) in zip(a, (("the five moves", dict(moves=True)), ("A under the Pocket's menu", {}), ("a stone", dict(stone=True)), ("started again", dict(says=None)), ("ten more starts", dict(moves=True)))):
    d, words = compare(rgb, how.pop("says", says), **how); good &= d == 0; print(f"{name}: {words}", end="; ")
print(); print("PASS" if good else "FAIL")
