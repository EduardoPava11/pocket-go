"""The screen's test: a 19 x 19 board into test/data, and the frames the circuit drew into pictures you can look at.
  python3 tools/screen.py board <position.json>        python3 tools/screen.py picture <in.pgm> <out.png> <times> [green]
  python3 tools/screen.py random <seed>                    python3 tools/screen.py read <in.pgm>   reads the board back from the picture"""
import sys, json, zlib, struct, random
if sys.argv[1] == "board":
    d = json.load(open(sys.argv[2])); rows = [l for l in d["board"] if l[:2].strip().isdigit()]; b = [[" .XO".index(l[3 + 2*x]) - 1 for x in range(19)] for l in rows]
    last = d["moves"][-1]; cols = "ABCDEFGHJKLMNOPQRST"; at = lambda s: (cols.index(s[0]) << 5) | (19 - int(s[1:])); three = lambda n: int(f"{n:03d}", 16)
    by = {k: int(next(l for l in d["board"] if l.startswith(k)).split()[-1]) for k in ("B stones", "W stones")}; white = any("Next player: White" in l for l in d["board"])
    open("test/data/screen_board.hex", "w").write("\n".join(str(v) for r in b for v in r) + "\n")
    # digits: the first one drawn is the hundreds
    open("test/data/screen_info.hex", "w").write("\n".join(f"{v:x}" for v in (at("Q10"), at(last), int(white), three(by["W stones"]), three(by["B stones"]), round(100 * (1 - d["win"])), 0)) + "\n"); print(sum(v == 1 for r in b for v in r), "black", sum(v == 2 for r in b for v in r), "white, last", last, "black wins", round(100 * (1 - d["win"]), 1))
elif sys.argv[1] == "random":                                # any stones anywhere: the screen does not ask whether a board is possible
    r = random.Random(int(sys.argv[2])); three = lambda n: int(f"{n:03d}", 16)
    open("test/data/screen_board.hex", "w").write("\n".join(str(r.randrange(3)) for _ in range(361)) + "\n")
    at = lambda: (r.randrange(19) << 5) | r.randrange(19); open("test/data/screen_info.hex", "w").write("\n".join(f"{v:x}" for v in (at(), at(), r.randrange(2), three(r.randrange(1000)), three(r.randrange(1000)), r.randrange(101), 0)) + "\n")
elif sys.argv[1] == "read":
    raw = open(sys.argv[2], "rb").read().split(b"\n", 3); w, h = map(int, raw[1].split()); p = raw[3]; sq, off, side, big = (7, 5, 145, 1) if w == 160 else (15, 1, 292, 2)
    want = [int(l) for l in open("test/data/screen_board.hex")]; info = [int(l, 16) for l in open("test/data/screen_info.hex")]; m = sq // 2; px = lambda x, y: p[y*w + x]
    got = [{0: 2, 3: 1}.get(px(off + sq*c + m - 2*big, off + sq*l + m - big), 0) for l in range(19) for c in range(19)]
    corners = [(c << 5) | l for l in range(19) for c in range(19) if all(px(off + sq*c + dx, off + sq*l + dy) == 3 for dx in (0, sq - 1) for dy in (0, sq - 1))]
    shapes = ["###|#.#|#.#|#.#|###", ".#.|##.|.#.|.#.|###", "###|..#|###|#..|###", "###|..#|.##|..#|###", "#.#|#.#|###|..#|..#", "###|#..|###|..#|###", "###|#..|###|#.#|###", "###|..#|..#|..#|..#", "###|#.#|###|#.#|###", "###|#.#|###|..#|###"]
    def number(top):
        o = 0
        for k in range(3):
            g = "|".join("".join("#" if px(side + big*(4*k + x), top + big*y) == 3 else "." for x in range(3)) for y in range(5)); o = o*16 + (shapes.index(g) if g in shapes else 15)
        return o
    bar = sum(px(side + 4*big, 31*big + y) == 3 for y in range(75*big)) // big; right = [got == want, corners == [info[0]], number(16*big) == info[3], number(h - 16*big) == info[4], bar == (info[5] >> 1) + (info[5] >> 2)]
    print("PASS" if all(right) else "FAIL", f"{w} x {h}: stones, cursor, Black's count, White's count, bar:", right); sys.exit(not all(right))
else:
    raw = open(sys.argv[2], "rb").read().split(b"\n", 3); w, h = map(int, raw[1].split()); p = raw[3]; k = int(sys.argv[4])
    pal = [(224, 248, 208), (136, 192, 112), (52, 104, 86), (8, 24, 32)] if len(sys.argv) > 5 else [(245, 245, 240), (178, 178, 172), (104, 104, 100), (20, 20, 20)]
    px = b"".join(b"\0" + b"".join(bytes(pal[p[y*w + x]]) * k for x in range(w)) for y in range(h) for _ in range(k)); c = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(sys.argv[3], "wb").write(b"\x89PNG\r\n\x1a\n" + c(b"IHDR", struct.pack(">IIBBBBB", w*k, h*k, 8, 2, 0, 0, 0)) + c(b"IDAT", zlib.compress(px, 9)) + c(b"IEND", b""))
