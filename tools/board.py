"""The board, 19 x 19, and where KataGo's network lies on this Mac, for every tool here."""
import os
import goban
N = goban.N; P = N * N; COLS = goban.COLS
MODEL = os.environ.get("KATAGO_NET", "/opt/homebrew/share/katago/kata1-b18c384nbt-s9996604416-d4316597426.bin.gz")      # what KataGo itself reads; comes with "brew install katago"
DATA = "test/data19"
def name(p): return "pass" if p is None else f"{COLS[p[0]]}{N - p[1]}"
def ask(o, moves): return o.raw([("BW"[c-1], name(p)) for c, p in moves])      # KataGo's own reading after these moves
def engine():                                              # KataGo itself, one look, the board not turned
    from oracle import Oracle; return Oracle(MODEL, N)
