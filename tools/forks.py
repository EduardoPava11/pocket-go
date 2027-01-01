"""The tree of moves in the game circuit, through the Pocket's buttons, held to a plain tree:
  python3 tools/forks.py          ten made-up players play, go back, branch and jump at random; after every button all 576,000 dots of the screen must be what the plain tree says
  python3 tools/forks.py room     a tree of 1,024 boards, all the memory holds: the screen says so, nothing more grows, and every way can still be walked
  python3 tools/forks.py mash     buttons at any moment, while the rules, the tree and the network are busy: the game must never stand still
  python3 tools/forks.py ticks    a button at every single tick round the one at which the tree of moves hears the network's answer: it must do what it always does"""
import os, sys, random, copy, time, math
MODE = sys.argv[1] if sys.argv[1:] else "walk"
if MODE == "mash": os.environ["TICKS"] = "700"                        # frames so short that every button falls into something
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]; os.chdir(TOP)
from collections import Counter; from multiprocessing import Pool
import numpy as np, goban, display; from pocket import *; from katago import legal, P
key = lambda *names: sum(1 << NAMES[n] for n in names)

class Node:                                                 # a board: how it was made, the ways on in the order they were played, the one taken last, Black's chance in 56 dots
    def __init__(s, up, move, share): s.up, s.move, s.share, s.ways, s.next, s.deep, s.turn = up, move, share, [], None, up.deep + 1 if up else 0, 3 - up.turn if up else 1; s.board = goban.Board(); s.took = [0, 0]
    def child(s, move):
        n = Node(s, move, s.share); n.board = copy.deepcopy(s.board); n.board.play(s.turn, move); n.took = list(s.took); c = 3 - s.turn; n.took[s.turn-1] += sum(v == c for q in s.board.g for v in q) - sum(v == c for q in n.board.g for v in q); s.ways.append(n); return n
    def fork(s): return len(s.ways) > 1
    def over(s): return s.deep > 1 and s.move is None and s.up.move is None or s.deep == 511

class Player:
    def __init__(s, seed, you=1):
        s.began = time.time(); s.box = Circuit(); s.r = random.Random(seed); s.you = 1; s.bad = []; s.did = Counter(); s.boards = 1; s.cur = Node(None, None, 28); s.hand = (9, 9); s.known = None; s.force = s.touched = False; Circuit.level(s.frame, 9)
        if you == 2: [s.tap(k) for k in ("start", "down", "down", "down")]; s.you = 2; s.cur = Node(None, None, 28); s.known = None; s.tap("a")
        s.rest()
    # THE PLAIN TREE. Every step says which way was taken last, so the line always leads through this board
    def line(s):
        w = [s.cur]
        while w[0].up: w.insert(0, w[0].up)
        while w[-1].next: w.append(w[-1].next)
        return w
    def under(s): return next((w for w in s.cur.ways if s.touched and w.move == s.hand), None)      # only where the player has put the cursor
    def land(s, n): s.cur = n; s.known = None; s.touched = False; s.hand = n.next.move if n.next and n.next.move else n.move or s.hand
    def forth(s, far):
        s.cur.next = s.under() or s.cur.next; n = s.cur.next
        while far and n and n.next and not n.fork(): n = n.next
        n and s.land(n)
    def play(s, move):                                      # a way that is there is taken again; else a new one, if the rules and the room allow it
        old = next((w for w in s.cur.ways if w.move == move), None)
        if old: s.cur.next = old; s.land(old); s.did["ways taken again"] += 1; return "old"
        if s.cur.over() or s.boards == 1024 or move and not legal(s.cur.board, s.cur.turn)[move[1]*19 + move[0]]: return None
        s.cur.next = n = s.cur.child(move); s.cur = n; s.known = None; s.boards += 1; s.did["new boards"] += 1; return "new"
    def theirs(s): return s.cur.turn != s.you and not s.cur.next and not s.cur.over() and s.boards < 1024
    # THE CIRCUIT
    def frame(s, held=0, draw=False):
        ask, _ = s.box.frame(held, draw)
        if ask: s.hear(ask, held)
    def tap(s, *k): s.frame(key(*k)); s.frame()
    def rest(s, n=17):
        for _ in range(n): s.frame()
    def hear(s, ask, held):                                 # the network is asked: a made-up answer, which must be heard before the next button. The hands stay where they are
        n = s.cur; q = np.frombuffer(ask[0], np.uint8).reshape(22, 361); g = np.array(n.board.g).reshape(-1); s.did["looks"] += 1
        if not ((q[1] == (g == n.turn)).all() and (q[2] == (g == 3 - n.turn)).all()): s.bad.append(f"the network was asked about another board than the one of move {n.deep}")
        v = np.zeros(725, np.int64); v[1:362] = [s.r.randrange(-900, 900) for _ in range(361)]; v[0] = 2000 if s.r.random() < s.passes else -1000; v[362:723] = [s.r.choice((-400, -200, 0, 0, 200, 400)) for _ in range(361)]; v[723] = s.r.randrange(-300, 300)
        s.box.answer(v.astype("<i2").tobytes()); f = np.where(legal(n.board, n.turn)[:P], v[1:362], -10**6); s.known = (np.argsort(-f, kind="stable")[:5].tolist(), v); i = int(f.argmax())
        w = min(511, abs(int(v[723]))); w = round(1000 / (1 + math.exp(-w / 64))); w = 1000 - w if v[723] < 0 else w; n.share = (57 * (w if n.turn == 1 else 1000 - w) + 512) >> 10
        s.best = None if f[i] < v[0] or f[i] == -10**6 else (i % 19, i // 19)
        if s.theirs() or s.force: s.answer()
        s.frame(held)
    def answer(s):
        s.force = False; m = s.best; new = s.play(m) == "new"; s.hand = m if m and new else s.hand; s.did["moves by the computer"] += 1
        if m is None: s.quiet = 95
    passes = 0; quiet = 0
    def see(s, what, held=0):                               # wait until nothing is left to do, then the whole picture
        s.rest(max(17, s.quiet)); s.quiet = 0; n = s.cur; line = s.line(); s.frame(held); s.frame(held, True); g = np.array(n.board.g).reshape(-1); marks = np.zeros(361, int); words = voice = None; order, v = s.known or ([], None)
        if (s.box.board, s.box.total) != (n.deep, len(line) - 1): s.bad.append(f"{what}: at move {s.box.board} of {s.box.total}, wanted {n.deep} of {len(line) - 1}"); return
        if (n.over() or held == key("x")) and v is not None: own = v[362:723] * (1 if n.turn == 1 else -1); marks = np.where((own > 256) & (g != 1), 1, np.where((own < -256) & (g != 2), 2, 0))
        elif held == key("y"): marks[order] = 9 + np.arange(len(order)); marks[g > 0] = 0
        if n.over():
            path = line[1:n.deep+1]; put = [sum(m.move is not None and 3 - m.turn == c for m in path) for c in (1, 2)]; sure = np.where(g == 0, 256, 0); half = 2 * (int((own > sure).sum()) - int((own < -sure).sum()) - put[0] + put[1]) - 13; m = abs(half) // 2
            words = ["", "*" if half > 0 else "o", "", "WINS", "", f"{m:>2}.5" if m < 100 else str(m)]; words[1] = " " + words[1]; voice = 1 if half > 0 else 2
        elif s.boards == 1024 and n.move and (n.turn != s.you and not n.next or s.full): words = ["", "NO", "", "NEW", "", "WAYS"]
        want = display.picture(g, n.turn, s.hand, n.move, marks, [w.move for w in n.ways if w.move] if n.fork() and not held and not n.over() else (), n.took, [(m.share, m.fork()) for m in line], n.deep, words, voice=voice); got = display.dots(s.box.picture); s.did["pictures"] += 1
        if (got != want).any(): y, x = np.argwhere(got != want)[0]; s.bad.append(f"{what}, move {n.deep} of {len(line) - 1}, {len(n.ways)} ways on: {int((got != want).sum())} dots are wrong, the first at {x}, {y} (point {(x - 8) // 37}, {(y - 8) // 37})"); s.shots = (got, want)
    full = False
    # A BUTTON, on both sides
    def press(s, what):
        n = s.cur; s.did[what] += 1
        if what == "L" and n.up: n.up.next = n; s.land(n.up)
        elif what == "R": s.forth(False)
        elif what == "B L" and n.up:
            while True:
                n.up.next = n; n = n.up
                if n.fork() or not n.up: break
            s.land(n)
        elif what == "B R": s.forth(True)
        elif what == "B": s.hand = n.move or s.hand
        elif what == "Select" and n.fork(): w = [m.move for m in n.ways if m.move]; s.hand = w[(w.index(s.hand) + 1) % len(w)] if s.hand in w else w[0]; s.touched = True
        elif what == "A" and not s.theirs() and not s.play(s.hand): s.quiet = max(s.quiet, 95 if s.boards == 1024 and not n.over() else 30)      # a PASS of the computer may still stand on the screen
        elif what == "pass": s.play(None)
        if what == "pass": s.tap("start"); s.tap("a")
        elif what == "GO":                                  # for this board the computer may have to look first
            if n.over(): pass
            elif s.known: s.answer()
            else: s.force = True
            s.tap("start"); s.tap("down"); s.tap("a")
        else: s.tap(*(k.lower() for k in what.split()))
    def go(s, p):                                           # the pad, in big steps while B is held, then one by one
        s.touched |= s.hand != p
        for a, (less, more) in enumerate((("left", "right"), ("up", "down"))):
            while s.hand[a] != p[a]:
                d = p[a] - s.hand[a]; big = abs(d) >= 4; v = max(0, min(18, s.hand[a] + (6 if big else 1) * (1 if d > 0 else -1))); s.hand = (v, s.hand[1]) if a == 0 else (s.hand[0], v); s.frame(key(more if d > 0 else less, *(["b"] if big else []))); s.frame(key("b") if big and s.r.random() < .5 else 0); s.frame()
    def close(s): s.box.p.stdin.close(); s.box.p.wait()

def pass_on(s):
    """A line that goes on with a pass, which is nowhere on the board, while the cursor stands on another way: L and then R, or B with R, stay on the line all the same."""
    home = s.cur; there = (s.r.randrange(3, 16), s.r.randrange(3, 16))
    def back(to):
        while to(s.cur) and not s.bad: s.press("L")
        s.see("on the way back")
    s.go(there); s.press("A"); s.see("a stone"); back(lambda n: n is not home); s.press("pass"); s.see("a pass from the same board")
    for on in ("R", "B R"):                                 # one L before the start the cursor is put on the other way: the last L finds no place to move it to
        if s.bad: return
        back(lambda n: n.up is not home); s.go(there); s.press("L"); s.see("back at the start")
        if (s.hand, home.next.move, len(home.ways)) != (there, None, 2): s.bad.append(f"the line that goes on with a pass was not set up: the cursor is on {s.hand}"); return
        s.did["a pass is next, the cursor on another way"] += 1; s.press(on); s.see(f"{on} where the line goes on with a pass")
STEPS = {"plays on": 110, "walks": 420, "branches": 300}
MOODS = {"plays on": (62, 8, 8, 3, 4, 3, 1, 1, 5, 5), "walks": (22, 18, 18, 8, 8, 8, 3, 1, 4, 10), "branches": (45, 6, 6, 30, 3, 6, 1, 0, 1, 2)}      # how often: A, L, R, B L, B R, Select, B, pass, GO, a look with X or Y held
def walk(job):
    seed, mood = job; s = Player(seed, 1 + seed % 2); s.passes = 0 if mood == "plays on" else .02; names = ["A", "L", "R", "B L", "B R", "Select", "B", "pass", "GO", "look"]
    if s.you == 1 and mood != "plays on": pass_on(s)
    for k in range(125 if mood == "plays on" else 0):        # a long game first, so that lines of more than 256 moves come up
        if s.bad or s.cur.over(): break
        L = np.nonzero(legal(s.cur.board, s.cur.turn)[:P])[0].tolist(); i = min(s.r.sample(L, min(6, len(L))), key=lambda i: abs(i % 19 - s.hand[0]) + abs(i // 19 - s.hand[1])); s.go((i % 19, i // 19)); s.press("A"); s.rest(1)
        if k % 25 == 24: s.see(f"player {seed}, stone {k} of the opening")
    for k in range(STEPS[mood]):
        if s.bad: break
        what = s.r.choices(names, MOODS[mood])[0]; held = 0
        if what == "look": s.rest(); held = key(s.r.choice("xy"))
        elif what == "A":
            if s.r.random() < .8: L = np.nonzero(legal(s.cur.board, s.cur.turn)[:P])[0]; i = int(s.r.choice(L)) if len(L) else 0; s.go((i % 19, i // 19))
            elif s.r.random() < .3 and (np.array(s.cur.board.g) > 0).any(): y, x = s.r.choice(np.argwhere(np.array(s.cur.board.g) > 0).tolist()); s.go((x, y)); s.did["A on a stone"] += 1
            s.press(what)
        else: s.press(what)
        s.did["forks"] += s.cur.fork(); s.did["ten ways"] += len(s.cur.ways) > 9; s.did["lines over 128"] += len(s.line()) > 128; s.did["lines over 256"] += len(s.line()) > 256
        if s.r.random() < .7: s.see(f"player {seed}, step {k}, after {what}", held)
    s.see(f"player {seed}, the end"); s.close(); os.environ.get("TIMES") and print(f"player {seed}, {mood}: {time.time() - s.began:.0f} s, line {len(s.line()) - 1}", flush=True)
    return s.did, s.bad, getattr(s, "shots", None)
def room(seed):
    s = Player(seed)
    while s.boards < 1024 and not s.bad:                    # from the first fork on, one way after the other, each ten moves long
        for _ in range(5):
            L = np.nonzero(legal(s.cur.board, s.cur.turn)[:P])[0]; i = int(s.r.choice(L)); s.go((i % 19, i // 19)); s.press("A"); s.rest(1)
        s.press("B L"); s.r.random() < .5 and s.press("R"); s.r.random() < .3 and s.see("while it fills")
    s.see("the last board fits"); s.full = True; held = s.boards
    for _ in range(3):                                      # an even board, so it is my move: a new stone does not fit, and the screen says so. Two seconds later all is as before
        s.cur.turn != s.you and s.press("L"); L = [i for i in np.nonzero(legal(s.cur.board, s.cur.turn)[:P])[0].tolist() if (i % 19, i // 19) not in [w.move for w in s.cur.ways]]; i = s.r.choice(L); s.full = False; s.see("before"); s.go((i % 19, i // 19)); s.press("A"); s.quiet = 0
        s.full = True; s.see("a stone too many"); s.full = False; s.rest(95); s.see("and after"); s.press("L"); s.see("one back")
    for _ in range(60): s.press(s.r.choice(["L", "R", "B L", "B R", "Select", "A"])) if s.cur.fork() or s.r.random() < .8 else s.press("B L"); s.quiet = max(s.quiet, 95); s.r.random() < .5 and s.see("a full tree can be walked")
    s.close(); return s.did, s.bad + ([] if s.boards == held == 1024 else [f"{s.boards} boards"]), getattr(s, "shots", None)
def mash(seed):
    r = random.Random(seed); box = Circuit(); bad = []; wait = [None]; asked = [[]]; did = Counter(); keys = ["up", "down", "left", "right", "a", "a", "b", "l", "l", "r", "r", "select", "x", "y"]
    def answer(): v = np.zeros(725, np.int64); v[1:362] = [r.randrange(-900, 900) for _ in range(361)]; v[0] = 2000 if r.random() < .03 else -1000; v[723] = r.randrange(-300, 300); box.answer(v.astype("<i2").tobytes()); wait[0] = None
    def fr(h=0, rest=False):
        a, _ = box.frame(h, False, rest); did["frames"] += 1
        if a: wait[0] = did["frames"] + r.randrange(0, 40); asked[0].append(1)           # the network takes its time
        if wait[0] is not None and (rest or did["frames"] >= wait[0]): answer()
        if rest and box.ticks >= 40_000_000: bad.append(f"player {seed}: it never comes to rest")
    def calm(): [fr(rest=True) for _ in range(20) if not bad]        # hands off: the last look, the computer's stone, and the look after it
    def one(k, d, what):                                    # one move back, one move on: always along the same line
        if bad: return
        b, n = box.board, box.total; asked[0] = []; fr(key(k)); calm(); to = max(0, min(n, b + d)); did["steps"] += 1
        # the end of the line can be a board on which the computer had no time to answer: back there, it looks at that board, plays, and looks at the next
        if (box.board, box.total) == (n + 1, n + 1) and to == n != b and len(asked[0]) == 2: did["the computer goes on"] += 1; return
        if (box.board, box.total) != (to, n): bad.append(f"player {seed}, {what}: {k} at move {b} of {n} leads to {box.board} of {box.total}")
    for turn in range(60):
        for _ in range(r.randrange(20, 160)): fr(key("start") if r.random() < .02 else key(*r.sample(keys, r.choice((0, 1, 1, 1, 2, 3)))))
        calm(); fr(key("start")); fr(); fr(key("b")); calm(); did["longest line"] = max(did["longest line"], box.total)      # a menu that was left open is closed by this, or opened and closed
        if box.board > 1: one("l", -1, f"turn {turn}"); one("r", 1, f"turn {turn}"); one("l", -1, f"turn {turn}")
        if bad: break
    if not box.board: fr(key("r")); calm()                   # at the start L does nothing, and the cursor may have been put on another way
    n = box.total
    while box.board and not bad: one("l", -1, "all the way back")
    while box.board < n and not bad: one("r", 1, "all the way on")
    box.p.kill(); box.p.wait(); return did, bad, None

BACK = {"r": ["l", "select", "select", "r", "l", "l"], "select": ["select", "l"], "b r": ["b l", "l"], "b l": ["b r", "l"], "l": []}; BACK["a"] = BACK["r"]      # from where the button leads back to the board before the fork, and another question to the tree on the way
def ticks(job):
    """The tree is asked by the buttons and told by the network, and it can hear only one of the two in a tick. At a fork of three ways the network's answer is given, and so
    many ticks later a button is pressed. The board, the line, the cursor and everything on the screen must be the same at any tick, but for one thing: pressed before the
    answer is worked through, the button leaves a board behind whose chance to win is still the old one."""
    what, part = job; box = Circuit(); bad = []; did = Counter(); now = 200
    def fr(h=0, mine=False):                                # a question of the network is answered at once, but for the one that counts
        a = box.frame(h, False)[0]
        if a and not mine: answer(100); fr(h)
        return a
    def tap(names): fr(key(*names.split())); fr()
    def answer(w): v = np.zeros(725, np.int64); v[0] = -1000; v[1:362] = 900 - 2 * ((np.arange(361) - 60) % 361); v[723] = w; box.answer(v.astype("<i2").tobytes())
    def stone(*pad):                                        # mine, and the computer's: the first free point from C16 on. In the corner its stones would keep the rules reading ladders for 280,000 ticks a step
        for k in pad: tap(k)
        tap("a"); fr(); fr()
    def once(w, wait, what=what):                           # from the board before the fork: on to it, the network looks, answers w, and `wait` ticks later comes the button
        tap("r"); box.lasts(3); [fr() for _ in range(16)]; box.lasts(0); a = fr(0, True) or fr(0, True)      # sixteen frames without L or R, then it looks
        what in ("r", "a") and tap("select"); a or bad.append(f"{what}: the network is not asked"); answer(w); box.lasts(wait); fr(); box.lasts(0); fr(key(*what.split())); fr(); fr(); got = (box.board, box.total, box.cursor, box.told)
        for k in BACK[what]: tap(k)
        return got
    Circuit.level(fr, 9); fr()
    stone(); stone("b down"); tap("l"); tap("l"); stone("b right", "down"); tap("l"); tap("l"); stone("b left", "down"); [tap("l") for _ in range(4)]; stone("b up"); tap("l"); tap("l"); tap("select"); tap("r")      # two ways from the start; three from the board after two stones
    if (box.board, box.total) != (1, 4): return did, [f"{what}: the fork was not set up, at move {box.board} of {box.total}"], None
    for w in (200, -200, 200): once(w, 0)                   # at rest: what it always does, with either chance
    right = {w: once(w, 0) for w in (-200, 200)}; now = 200; low, high = 1, 4000
    def at(d):                                              # "old", "new", or something else
        nonlocal now
        w = -now; g = once(w, d); r = "new" if g == right[w] else "old" if g == right[now] else None
        if r == "new": now = w
        if not r: bad.append(f"{what}, {d} ticks after the answer: at move {g[0]} of {g[1]}, the cursor on {g[2]}; wanted {right[w][:3]}" + (", and the picture is another one" if g[:3] == right[w][:3] else ""))
        return r
    if bad or right[200] == right[-200]: return did, bad[:1] or [f"{what}: the chance does not show"], None
    while high - low > 1 and not bad and what != "select": m = (low + high) // 2; low, high = (m, high) if at(m) == "old" else (low, m)      # when does the tree hear it? Select stays on the board, so there it always hears it, and any tick will do
    if what == "select": high = 2200
    seen = [(d, at(d)) for d in sorted({*range(max(1, high - 100), high + 100), *range(1, 3500, 29)})[part::3] if not bad]; did["buttons"] = len(seen); did["before"] = sum(r == "old" for _, r in seen)
    if not bad and [r for _, r in seen] != sorted((r for _, r in seen), reverse=True): bad.append(f"{what}: the tree hears the answer, and later it does not")      # first all old, then all new
    box.close(); return did, bad, None

if __name__ == "__main__":
    t = time.time()
    jobs = {"walk": (walk, [(k, ("walks", "plays on", "branches", "walks", "plays on")[k % 5]) for k in range(10)]), "room": (room, [1, 2]), "mash": (mash, range(1, 9)), "ticks": (ticks, [(b, k) for k in range(3) for b in BACK])}[MODE]
    with Pool(min(10, os.cpu_count() or 4)) as p: out = p.map(jobs[0], jobs[1], 1)
    did = Counter(); [did.update(d) for d, _, _ in out]; bad = [b for _, w, _ in out for b in w]; must = {"walk": ["forks", "ten ways", "lines over 128", "lines over 256", "ways taken again", "A on a stone", "a pass is next, the cursor on another way"], "room": [], "mash": [], "ticks": ["before"]}[MODE]
    bad += [f"never came up: {m}" for m in must if not did[m]]; shots = [q for _, _, q in out if q]
    if shots and os.environ.get("SHOTS"): [display.png(f"{os.environ['SHOTS']}_{k}.png", 800, 720, q.tobytes()) for k, q in zip(("got", "want"), shots[0])]
    print(", ".join(f"{v:,} {k}" for k, v in sorted(did.items(), key=lambda q: -q[1])) + f"; {time.time()-t:.0f} s"); [print("WRONG:", b) for b in bad[:8]]; print("FAIL" if bad else "PASS"); sys.exit(bool(bad))
