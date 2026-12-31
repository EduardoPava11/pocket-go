"""Pictures for the full screen (src/Display.hs): writes what lies on every point for the test bench, and reads the drawn picture back.
A scene: stones (0, 1 Black, 2 White), marks (1 Black's point, 2 White's, 8 + n a number), and the strip beside the board."""
import json, struct, sys, zlib
LETTERS = "0123456789. ABCEIKLNOPRSTUWY*oG-"; GREEN = [(224, 248, 208), (136, 192, 112), (52, 104, 86), (8, 24, 32)]
word = lambda w: [LETTERS.index(c) for c in f"{w:<4}"[:4]]
def hexes(path, stones, marks, past, cursor, last, white, thinking, took, words=None, chosen=15, viewing=None):
    w = [0] * 1024; at = lambda p: (p[1] << 5) | p[0] if p else 1023; two = lambda t: [(t[0] << 5) | t[1], (t[2] << 5) | t[3]]
    for i in range(361): w[i] = marks[i] | stones[i] << 4
    for i, c in enumerate(past[:512]): w[361 + i] = round(76 * c)
    w[900:908] = [at(cursor), at(last), white | thinking << 1, *two(word(f" {took[0]:<3}")), *two(word(f" {took[1]:<3}")), min(len(past), 511)]; w[908] = int(words is not None); w[909] = chosen; w[910] = min(len(past), 511) - 1 if viewing is None else viewing
    for i, s in enumerate((words or []) + [""] * (16 - len(words or []))): w[920 + 2*i:922 + 2*i] = two(word(s))
    open(path, "w").write("\n".join(f"{x:x}" for x in w) + "\n")
def pixels(path): raw = open(path, "rb").read().split(b"\n", 3); w, h = map(int, raw[1].split()); return w, h, raw[3]
def png(path, w, h, p):
    c = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d)); pal = [bytes(g) for g in GREEN]
    rows = b"".join(b"\0" + b"".join(pal[v] for v in p[y*w:(y+1)*w]) for y in range(h))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + c(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + c(b"IDAT", zlib.compress(rows, 9)) + c(b"IEND", b""))
