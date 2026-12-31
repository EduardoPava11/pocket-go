"""A Go board, and the network's input for a position (KataGo's 22 pictures and 19 numbers).

Rows run from the top: y = 0 is rank 19, as KataGo lays its boards. The ladder pictures (14 to 17) are left at zero here:
tools/ladders.py reads them, tools/katago.py puts them in. The pictures of settled area (18, 19) stay zero: Japanese rules do not use them here.
"""
import numpy as np

N = 19
COLS = "ABCDEFGHJKLMNOPQRST"


def pt(name):
    if name.lower() == "pass":
        return None
    return (COLS.index(name[0].upper()), N - int(name[1:]))


class Board:
    def __init__(self):
        self.g = [[0] * N for _ in range(N)]      # 0 empty, 1 black, 2 white; g[y][x]
        self.ko = None
        self.moves = []                            # (colour, point or None)

    def group(self, x, y):
        c = self.g[y][x]
        seen, libs, stack = {(x, y)}, set(), [(x, y)]
        while stack:
            a, b = stack.pop()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                u, v = a + dx, b + dy
                if 0 <= u < N and 0 <= v < N:
                    if self.g[v][u] == 0:
                        libs.add((u, v))
                    elif self.g[v][u] == c and (u, v) not in seen:
                        seen.add((u, v)); stack.append((u, v))
        return seen, libs

    def play(self, colour, p):
        self.moves.append((colour, p))
        if p is None:
            self.ko = None
            return
        x, y = p
        assert self.g[y][x] == 0 and p != self.ko, f"illegal {p}"
        self.g[y][x] = colour
        taken = []
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            u, v = x + dx, y + dy
            if 0 <= u < N and 0 <= v < N and self.g[v][u] == 3 - colour:
                s, l = self.group(u, v)
                if not l:
                    for a, b in s:
                        self.g[b][a] = 0
                    taken += list(s)
        s, l = self.group(x, y)
        assert l, "suicide"
        self.ko = taken[0] if len(taken) == 1 and len(s) == 1 and len(l) == 1 else None


def features(board, to_play, komi=6.5):
    """KataGo's input for Japanese rules (territory scoring, simple ko, seki taxed), main phase."""
    s = np.zeros((22, N, N), dtype=np.float32)
    g = np.zeros(19, dtype=np.float32)
    s[0] = 1.0
    opp = 3 - to_play
    done = set()
    for y in range(N):
        for x in range(N):
            c = board.g[y][x]
            if c == 0:
                continue
            s[1 if c == to_play else 2, y, x] = 1.0
            if (x, y) not in done:
                grp, libs = board.group(x, y)
                done |= grp
                if len(libs) <= 3:
                    for a, b in grp:
                        s[2 + len(libs), b, a] = 1.0
    if board.ko is not None:
        s[6, board.ko[1], board.ko[0]] = 1.0
    # The five moves before, the newest first, for as long as the colours alternate back from the mover.
    want = opp
    for k, (c, p) in enumerate(reversed(board.moves[-5:])):
        if c != want:
            break
        if p is None:
            g[k] = 1.0
        else:
            s[9 + k, p[1], p[0]] = 1.0
        want = 3 - want
    # Territory scoring is counted 'chilled': every stone played costs its player a point, so White's
    # komi grows by the stones Black has played beyond White's (passes are not stones).
    chill = sum(1 for c, p in board.moves if p is not None and c == 1) - sum(1 for c, p in board.moves if p is not None and c == 2)
    white_komi = komi + chill
    g[5] = (white_komi if to_play == 2 else -white_komi) / 20.0
    g[9] = 1.0      # territory scoring
    g[10] = 1.0     # seki taxed
    if board.moves and board.moves[-1][1] is None:
        g[14] = 1.0  # a pass now would end the phase
    return s, g
