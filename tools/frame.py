"""Reads the pictures the core drew in Analogue's frame (test/tb_frame.v).
  python3 tools/frame.py picture.raw NETWORK      the picture must say NETWORK FILE WRONG      (MEMORY: MEMORY FAULT)
  python3 tools/frame.py picture.raw PLAY         four pictures: the five moves, nothing played under the Pocket's menu, one stone, an empty board again. PLAY10: and after ten more starts still so"""
import os, sys
import numpy as np
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); out, what = sys.argv[1:3]
look = lambda n: np.frombuffer(open(f"{out}.{n}", "rb").read(), np.uint8).reshape(720, 800)
if what[:4] != "PLAY":
    q = look(1); size = {"NETWORK": 18, "MEMORY": 12}[what]; ys, xs = np.nonzero(q == 3); wide = (xs.max() - xs.min() + 1) / 4 if len(xs) else 0
    ok = set(np.unique(q)) == {1, 3} and abs(wide - (6 * size - 1)) <= 2 and ys.max() - ys.min() + 1 == 28
    print(f"the screen says {what}: one line, {wide:.0f} dots wide where {6 * size - 1} are wanted"); print("PASS" if ok else "FAIL"); sys.exit()
def stones(q):      # a stone fills its crossing: more than half of the middle 21 x 21 places are the darkest or the lightest shade, which the board itself never is
    n = 0
    for i in range(361):
        x, y = 8 + 37 * (i % 19), 8 + 37 * (i // 19); c = q[y + 8:y + 29, x + 8:x + 29]; n += max((c == 0).mean(), (c == 3).mean()) > .5
    return n
a = [look(n) for n in ((1, 2, 3, 4, 5) if what == "PLAY10" else (1, 2, 3, 4))]; n = [stones(q) for q in a]; rubbish = sum(int((q == 9).sum()) for q in a)
print("stones on the board: with the menu open", n[1], ", after A", n[2], ", started again", n[3], *([", and ten times more", n[4]] if len(n) > 4 else []), "; colours that are not ours:", rubbish)
print("PASS" if n[1:] == [0, 1, 0, 0][:len(n) - 1] and rubbish == 0 else "FAIL")
