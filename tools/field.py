"""The colour space and the land (src/Field.hs, src/Influence.hs) in whole numbers, step by step as the circuit does it. tools/display.py holds the screen circuit to it, pixel for pixel."""
import math
import numpy as np
turned = lambda v: -1 - v                                                    # every bit turned over
SURE = np.array([round(127 * math.tanh((8 * i + 4) * math.atanh(.5) / 256)) for i in range(256)])
SWING = np.array([round(127 * math.sin((i + .5) * math.pi / 128)) for i in range(64)])
def curve():
    rows = []
    for k in range(38):
        f = k / 38; e = [x * (255 / 6) for x in ((1-f)**3, 3*f**3 - 6*f*f + 4, 3*f + 3*f*f - 3*f**3 + 1, f**3)]; low = [math.floor(x) for x in e]; rest = [x - l for x, l in zip(e, low)]
        rows.append([l + (sum(rest[j] > rest[i] or (rest[j] == rest[i] and j < i) for j in range(4)) < 255 - sum(low)) for i, l in enumerate(low)])
    return np.array(rows)
CURVE = curve(); assert (CURVE.sum(1) == 255).all()
def level(own):                                                              # the network's numbers for the 361 points: 256 is three to one
    a = np.where(own < 0, turned(own), own); s = SURE[np.where(a >> 11, 255, a >> 3 & 255)]; return np.where(own < 0, turned(s), s)
stretch = lambda l: l * 16 + (l >> 3 & 15)                                   # -128 .. 127 onto -2048 .. 2047
back = lambda f, s: (s + 127 + (f and s < 0) if np.isscalar(s) else s + 127 + (f * (s < 0))) >> 8       # f: is it the influence? Its numbers stand for themselves, an owner's u for u + 1/2
part = lambda v, f: np.sign(v) * np.maximum(1, f(np.abs(v)))
STEPS, ONE = 81, 16384                                                       # the length of the walk; the chance 1
ALL = np.full(361, 3)                                                        # the lines that go on from every point: 2 to the right, 1 down. On the board all of them
def influence(stones, lines=ALL):                                            # 361 points: 1 Black, 2 White, anything else nobody. Walk along the lines at random: whose stone is met first?
    r = np.pad(np.asarray(lines).reshape(19, 19) >> 1 & 1, 1)[1:-1]; d = np.pad(np.asarray(lines).reshape(19, 19) & 1, 1)[:, 1:-1]
    s = np.asarray(stones).reshape(19, 19); pole = np.where(s == 1, ONE, np.where(s == 2, -ONE, 0)); u = pole
    for _ in range(STEPS): p = np.pad(u, 1, mode="edge"); t = np.where(d[:-2], p[:-2, 1:-1], u) + np.where(d[1:-1], p[2:, 1:-1], u) + np.where(r[:, :-2], p[1:-1, :-2], u) + np.where(r[:, 1:-1], p[1:-1, 2:], u); u = np.where(pole != 0, pole, t + 3 * (t < 0) >> 2)
    return u.reshape(361)
def strong(u): m = abs(u); w = np.minimum(255, m >> 6); return back(True, np.sign(u) * np.minimum(2047, m >> 3) * (w - (w >> 4)))              # its square, and 15 sixteenths of that
def place(v):                                                                # a pixel of the 722 of the board, across or down: which four points count, and how much
    v = min(max(v, 0), 721); c, i = divmod(v, 38); base, k = (c, i - 19) if i >= 19 else (c - 1, i + 19)
    return [min(max(base - 1 + j, 0), 18) for j in range(4)], CURVE[k]
ACROSS = [place(v - 39) for v in range(800)]; DOWN = [place(v + 1) for v in range(720)]
def smooth(rows, axis, places, cut): return np.stack([cut(np.tensordot(w, rows.take(who, axis), (0, axis))) for who, w in places], axis)
def spread(u, f):                                                            # from the 361 points to 720 x 800 pixels, 8 bits a pixel
    c = np.clip(u, -2047 if f else -2048, 2047).reshape(19, 19); down = smooth(c + 3 * (f and c < 0) >> 2 if not f else c + 3 * (c < 0) >> 2, 0, DOWN, lambda s: back(f, s)); return smooth(down, 1, ACROSS, lambda s: (s + np.where(s < 0, 512, 511) if f else s + 127) >> 10)
def colours(o, f=0): return np.clip(np.stack([127 - o - f, 127 - (o >> 1) + f, 128 + o + 0 * f], -1), 0, 255).astype(np.uint8)                # the colour space: owner and influence, from Black's 127 to White's
class Field:
    """What the circuit knows, and its steps: a board is put down (board), a reading of the network comes (hear), a picture ends (beat), the picture that is drawn then (land)."""
    def __init__(s): s.u = np.zeros((2, 361), int); s.v = np.zeros((2, 361), int); s.a = np.zeros(361, int); s.b = np.zeros(361, int); s.news = np.zeros((2, 361), int); s.shines = np.zeros(361, int); s.age = 127; s.phase = 0; s.start = (9, 9); s.begun = False
    def board(s, stones, lines=ALL): s.shines = strong(influence(stones, lines))
    def hear(s, own, then, start):                                           # levels, from 127 surely Black's to -128 surely White's: with the side to move next, and if the other one were
        s.news = np.array([own, then], int); s.start = start if start[0] <= 18 else (9, 9); s.age = 0; s.phase = 0
    def beat(s):
        s.age = min(127, s.age + 1); s.phase = (s.phase + 1) & 255
        if not s.begun: s.begun = True; return                           # the first round only makes a clean start
        y, x = np.divmod(np.arange(361), 19)
        if s.age < 64:
            here = 3 * ((y - s.start[0]) ** 2 + (x - s.start[1]) ** 2) <= s.age * s.age; s.a = np.where(here, s.news[0], s.a); s.b = np.where(here, s.news[1], s.b)
        q = s.phase & 127; w = 128 + int(SWING[127 - q if q > 63 else q]); w = 255 - w if s.phase > 127 else w
        goal = np.stack([back(False, stretch(s.a) * w + stretch(s.b) * (255 - w)), s.shines])
        s.v = np.clip(s.v + part(goal - s.u, lambda d: d >> 5) - part(s.v, lambda d: d * 5 >> 5), -511, 511); s.u = s.u + s.v
    def land(s): return spread(s.u[0], False), spread(s.u[1], True)
    def picture(s): return colours(*s.land())
def space():                                                                 # every owner with every influence: as many colours, none of them a grey, and the opposite is every bit turned over
    o, f = np.meshgrid(np.arange(-128, 128), np.arange(-127, 128), indexing="ij"); c = colours(o, f).astype(int); n = c.reshape(-1, 3); many = len(np.unique(n @ [65536, 256, 1])); greys = int((n.max(1) == n.min(1)).sum() + (n.max(1) >> 1 == n.min(1) >> 1).sum())
    return many, len(n), greys, bool((colours(turned(o), -f) == 255 - c).all())
