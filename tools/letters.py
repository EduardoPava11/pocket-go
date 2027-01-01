"""The digits on the stones and the letters of the menu, drawn with a round pen: lines and arcs in a box. Every pixel holds how much of it the pen covers, in thirds, so the edges are smooth.
Usage: python3 tools/letters.py        writes src/Letters.hs: a row of pixels is a number, two bits a pixel, the left one lowest"""
import os
import numpy as np
ROWS = 32; ABC = "0123456789ABCDEGHIKLMNOPRSTUVWY"                                # the letters that the menu needs
def arc(cx, cy, rx, ry, a, b, n=40): t = np.radians(np.linspace(a, b, n)); return list(zip(cx + rx * np.cos(t), cy - ry * np.sin(t)))
PEN = {
"0": [arc(.5, .5, .5, .5, 0, 360)], "1": [[(.1, .2), (.55, 0), (.55, 1)]], "2": [arc(.5, .29, .47, .29, 165, -38) + [(0, 1), (1, 1)]],
"3": [arc(.46, .26, .45, .26, 150, -90), arc(.46, .745, .52, .255, 90, -150)], "4": [[(.7, 1), (.7, 0), (0, .7), (1, .7)]], "5": [[(.92, 0), (.14, 0), (.08, .46)] + arc(.46, .67, .52, .33, 137, -150)],
"6": [arc(.5, .68, .48, .32, 0, 360), arc(.88, .68, .86, .68, 180, 97)], "7": [[(0, 0), (1, 0), (.36, 1)]], "8": [arc(.5, .25, .42, .25, 0, 360), arc(.5, .745, .5, .255, 0, 360)], "9": [arc(.5, .32, .48, .32, 0, 360), arc(.12, .32, .86, .68, 0, -83)],
"A": [[(0, 1), (.5, 0), (1, 1)], [(.17, .68), (.83, .68)]], "B": [[(0, .48), (.5, .48)] + arc(.5, .24, .4, .24, -90, 90) + [(0, 0), (0, 1), (.55, 1)] + arc(.55, .74, .43, .26, -90, 90)], "C": [arc(.53, .5, .53, .5, 48, 312)],
"D": [[(0, 0), (.42, 0)] + arc(.42, .5, .56, .5, 90, -90) + [(0, 1), (0, 0)]], "E": [[(.9, 0), (0, 0), (0, 1), (.9, 1)], [(0, .48), (.78, .48)]], "G": [arc(.53, .5, .53, .5, 48, 360) + [(.6, .5)]],
"H": [[(0, 0), (0, 1)], [(1, 0), (1, 1)], [(0, .48), (1, .48)]], "I": [[(.5, 0), (.5, 1)]], "K": [[(0, 0), (0, 1)], [(.95, 0), (0, .62)], [(.3, .43), (1, 1)]], "L": [[(0, 0), (0, 1), (.88, 1)]],
"M": [[(0, 1), (0, 0), (.5, .62), (1, 0), (1, 1)]], "N": [[(0, 1), (0, 0), (1, 1), (1, 0)]], "O": [arc(.5, .5, .5, .5, 0, 360)], "P": [[(0, 1), (0, 0), (.52, 0)] + arc(.52, .27, .44, .27, 90, -90) + [(0, .54)]],
"R": [[(0, 1), (0, 0), (.52, 0)] + arc(.52, .26, .44, .26, 90, -90) + [(0, .52)], [(.5, .52), (1, 1)]], "S": [arc(.5, .255, .44, .255, 35, 270) + arc(.5, .755, .48, .245, 90, -148)], "T": [[(0, 0), (1, 0)], [(.5, 0), (.5, 1)]],
"U": [[(0, 0), (0, .62)] + arc(.5, .62, .5, .38, 180, 360) + [(1, 0)]], "V": [[(0, 0), (.5, 1), (1, 0)]], "W": [[(0, 0), (.22, 1), (.5, .3), (.78, 1), (1, 0)]], "Y": [[(0, 0), (.5, .5), (1, 0)], [(.5, .5), (.5, 1)]], "+": [[(0, .5), (1, .5)], [(.5, .18), (.5, .82)]]}
def paint(c, wide, w, h, thick):
    """32 rows of so many pixels: the letter in a box w x h in the middle, with a pen so thick"""
    S = 4; y, x = np.mgrid[0:ROWS * S, 0:wide * S]; x = (x + .5) / S - (wide - w) / 2; y = (y + .5) / S - (ROWS - h) / 2; far = np.full(x.shape, 1e9)
    for line in PEN[c]:
        q = [(a * w, b * h) for a, b in line]
        for (ax, ay), (bx, by) in zip(q, q[1:]):
            dx, dy = bx - ax, by - ay; l = dx * dx + dy * dy; t = np.clip(((x - ax) * dx + (y - ay) * dy) / l, 0, 1) if l else 0; far = np.minimum(far, (x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2)
    return np.rint((far <= (thick / 2) ** 2).reshape(ROWS, S, wide, S).mean((1, 3)) * 3).astype(int)
DIGITS = np.array([paint(c, 10, 7.5, 15.5, 2.5) for c in "0123456789"]); LETTERS = np.array([paint(c, 20, 16.4, 25, 3.6) for c in ABC])
SMALL = np.array([paint(c, 8, 5.9, 13.6, 2.3)[8:24] for c in "0123456789+"])               # on the stones of the map: 16 rows of eight pixels
if __name__ == "__main__":
    def rows(a): return ", ".join(hex(sum(int(v) << 2 * i for i, v in enumerate(r))) for r in a.reshape(-1, a.shape[-1]))
    def lines(s, n=230): out = [""]; [out.append(w) if len(out[-1]) + len(w) > n else out.__setitem__(-1, out[-1] + (" " if out[-1] else "") + w) for w in s.split(" ")]; return "\n  ".join(out)
    open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "src/Letters.hs"), "w").write(f'''-- | The digits on the stones and the letters of the menu, {ROWS} rows each, two bits a pixel: how much of it the pen covers, in thirds. Made by tools/letters.py: change it there, not here.
module Letters where

import Prelude

-- | 0 to 9, ten pixels wide.
digits :: [Integer]
digits =
  [ {lines(rows(DIGITS))} ]

-- | 0 to 9 and a plus, for the stones on the map of the game: 16 rows, eight pixels wide.
small :: [Integer]
small =
  [ {lines(rows(SMALL))} ]

-- | 0 to 9 and the letters that the menu needs, twenty pixels wide.
letters :: [Integer]
letters =
  [ {lines(rows(LETTERS))} ]

-- | Which letter is which.
abc :: String
abc = "{ABC}"
'''); print("rows with ink: digits", sorted({int(r) for r in np.nonzero(DIGITS)[1]})[::len(set(np.nonzero(DIGITS)[1])) - 1], "letters", sorted({int(r) for r in np.nonzero(LETTERS)[1]})[::len(set(np.nonzero(LETTERS)[1])) - 1])
