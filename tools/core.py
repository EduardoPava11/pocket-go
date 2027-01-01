"""Reads the pictures the whole core drew, and holds every pixel of them against pictures made here: the inks from tools/display.py, the land from tools/field.py, the numbers from the network.
  python3 tools/core.py picture.raw      from test/tb_core.v, inks and colours: Y held on the empty board, so the five moves the network likes best, numbered; and picture.raw.2: Black's stone in the middle
tools/frame.py asks the same of the pictures in Analogue's frame, colours alone."""
import math, os, sys
FILE = os.path.abspath(sys.argv[1]); TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]; os.chdir(TOP)
from pocket import *; from katago import *; import display; from field import Field, painted
def empty():                                                # what the network says of the empty board
    s, g = features(goban.Board(), 1); return np.frombuffer(Network().look(s.astype(np.uint8).tobytes(), np.rint(g * 4096).astype("<i2").tobytes()), "<i2").astype(int)
def compare(rgb, says, moves=False, stone=False, inks=None):
    """says: the network's numbers for the empty board, None: it has not read it yet. moves: Y is held. stone: Black has just played in the middle, and it is White's turn.
    How long ago the reading and the stone came is not known here: the picture that fits best is looked for, first the owners, by the blue light alone, then the influence. Back: how many pixels are other, and which pictures they were."""
    middle, marks, board, line = (9, 9), np.zeros(P, int), np.zeros(P, int), [(28, False)]
    if says is not None:
        lead = int(says[723] - says[724]); w = round(1000 / (1 + math.exp(-min(511, abs(lead)) / 64))); line = [((57 * (1000 - w if lead < 0 else w) + 512) >> 10, False)]
        if moves: marks[np.argsort(-says[1:P + 1], kind="stable")[:5]] = 9 + np.arange(5)
    if stone: board[9 * 19 + 9] = 1; line.append((28, False))
    q = display.picture(board, 2 if stone else 1, middle, middle if stone else None, marks, line=line, here=len(line) - 1); land = q == display.LAND; there = np.ones((720, 800), bool)
    if stone: there[666:671, 716:] = False                   # the computer thinks: the bar beside its stone runs
    own, shine = Field(), Field(); own.beat(); shine.beat(); best = 10 ** 9; k = j = 0
    if says is not None: own.hear(says[P + 1:2 * P + 1], 1, False, (31, 31))
    for n in range(130 if says is not None else 1):
        d = int((rgb[..., 2] != painted(q, own)[..., 2])[land].sum())
        if d < best: best, k, keep = d, n, own.u[0]
        if d == 0: break
        own.beat()
    if stone: shine.board(board)
    best = 10 ** 9
    for n in range(40 if stone else 1):
        own.u[0] = keep; own.u[1] = shine.u[1]; d = int(((rgb != painted(q, own)).any(-1) & there).sum())
        if d < best: best, j = d, n
        if d == 0: break
        shine.beat()
    if inks is not None: best += int(((inks != q) & there).sum())
    return best, f"{best} of {int(there.sum())} pixels differ" + (f", {k} pictures after the reading" if says is not None else "") + (f", {j} after the stone" if stone else "")
if __name__ == "__main__":
    good = True; says = empty(); out = []
    for name, what in ((FILE, dict(moves=True)), (FILE + ".2", dict(stone=True))):
        raw = open(name, "rb").read(); d, words = compare(np.frombuffer(raw[576000:], np.uint8).reshape(720, 800, 3), says, inks=display.dots(raw[:576000]), **what); good &= d == 0; out.append(words)
    print("the whole core, from the memory chip's pins to the pixels. The five moves on the empty board:", out[0] + ". Black's stone in the middle:", out[1]); print("PASS" if good else "FAIL")
