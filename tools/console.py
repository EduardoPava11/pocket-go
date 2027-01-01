"""Plays the full game with the Pocket's buttons and holds every board to the reference:   python3 tools/console.py [moves] [seed]
A made-up player presses the pad and A; the computer answers. Then it walks back and forward, plays on from an old board, passes, and ends the game.
python3 tools/console.py joined file: reads what test/joined.cpp wrote, the game circuit and the real network circuit wired together.
python3 tools/console.py record 20: a whole game KataGo played, to the last pass and the count. A file in place of 20: a game kept there, a list of points. The computer is told what to like, so that it follows the record.
Every board the circuit hands to the network must be exactly the reference's 22 pictures and 19 numbers, and every move it plays the network's favourite."""
import os, sys, time, random
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]; os.chdir(TOP)
from pocket import *; from katago import *; from display import BODY, LAND, LIGHT, dots
net = Network(); box = Circuit() if sys.argv[1:2] != ["joined"] else None; r = random.Random(int(sys.argv[2]) if sys.argv[2:] and sys.argv[2].isdigit() else 4); moves = []; at = [9, 9]; bad = []; count = dict(boards=0, played=0, walks=0, refused=0, pictures=0, seconds=0); slow = 0; K = {n: 1 << b for n, b in NAMES.items()}; last = [None]; script = None
def expected(mv):
    b = goban.Board(); c = 1
    for p in mv: b.play(c, p); c = 3 - c
    return b, c, *features(b, c)
def frame(held=0, draw=False):                                          # one frame; when the circuit asks, it gets its answer at once
    global slow
    ask, _ = box.frame(held, draw); slow = max(slow, box.ticks)
    if box.total == len(moves) + 1:                         # the computer has moved: it must be the network's favourite for that board
        if last[0][0] != len(moves): bad.append(f"the computer moved after looking at board {last[0][0]}, wanted {len(moves)}")
        moves.append(last[0][1]); count["played"] += 1
    if box.other:                                           # the second look at a board, as if the other side were to move. It was answered with nonsense, which must not reach the game
        b, c, _, _ = expected(moves[:box.board]); s, g = turned(b, c); got = np.frombuffer(box.other[0], np.uint8).reshape(22, 19, 19); n = np.frombuffer(box.other[1], "<i2"); box.other = None; count["seconds"] += 1
        if not (got == s).all() or not (n == np.rint(g * 4096)).all(): bad.append(f"board {box.board} for the other side: pictures {[k for k in range(22) if not (got[k] == s[k]).all()]}, numbers {np.nonzero(n != np.rint(g * 4096))[0].tolist()}")
    if ask:
        b, c, s, g = expected(moves[:box.board]); got = np.frombuffer(ask[0], np.uint8).reshape(22, 19, 19); n = np.frombuffer(ask[1], "<i2"); count["boards"] += 1
        if not (got == s).all() or not (n == np.rint(g * 4096)).all(): bad.append(f"board {box.board}: pictures {[k for k in range(22) if not (got[k] == s[k]).all()]}, numbers {np.nonzero(n != np.rint(g * 4096))[0].tolist()}")
        if script and box.board < len(script):              # a record is followed: the network is made to "like" the move that was played
            f = np.full(725, -500, np.int16); f[P+1:] = 0; p = script[box.board]; f[0 if p is None else 1 + p[1]*19 + p[0]] = 500; a = f.tobytes()
        else: a = net.look(*ask)
        v = np.frombuffer(a, "<i2").astype(int); L = legal(b, c); f = np.where(L[:P], v[1:P+1], -10**6); i = int(f.argmax()); last[0] = (box.board, None if f[i] < v[0] else (i % 19, i // 19), f, v); box.answer(a)
def words():                                                # the letters in the strip beside the board
    src = open("src/Shapes.hs").read(); g = [x for x in __import__("re").findall(r'"([.#|]{41})"', src)]; L = "0123456789. AVCEIKLNOPRSTUWY*oG-"; q = dots(box.picture)
    read = lambda x0, y0: "".join((lambda t: L[g.index(t)] if t in g else "?")("|".join("".join("#" if q[y0 + 3*j + 1, x0 + 18*k + 3*i + 1] // 2 == BODY // 2 else "." for i in range(5)) for j in range(7))) for k in range(4))
    return [read(720, y) for y in (62, 105 + 32, 105 + 96, 105 + 160, 637)]
def tap(name): frame(K[name]); frame()
def landed():                                               # after a walk the cursor stands where the line goes on, else on the newest stone
    b = box.board; at[:] = (moves[b] if b < len(moves) else None) or (moves[b-1] if b else None) or at
def rest(n=20):
    for _ in range(n): frame()
def go(p):
    while at[0] != p[0]: k = "right" if at[0] < p[0] else "left"; tap(k); at[0] += 1 if k == "right" else -1
    while at[1] != p[1]: k = "down" if at[1] < p[1] else "up"; tap(k); at[1] += 1 if k == "down" else -1
def look_at(held=0):                                        # read the picture itself: stones, cursor, the last move, and the marks while X or Y is held
    frame(held); frame(held, True); q = dots(box.picture); count["pictures"] += 1
    b, c, _, _ = expected(moves[:box.board]); px = lambda x, y, dx, dy: int(q[26 + 37*y + dy, 26 + 37*x + dx]); own = last[0][3][P+1:2*P+1] * (1 if c == 1 else -1); order = np.argsort(-last[0][2], kind="stable")[:5].tolist()
    over = len(moves[:box.board]) > 1 and moves[box.board-1] is None and moves[box.board-2] is None
    for i in range(P):
        x, y = i % 19, i // 19; v = b.g[y][x]; stone = {BODY: 1, BODY + 1: 2}.get(px(x, y, 9, -9), 0); wants = 1 if own[i] > 256 else 2 if own[i] < -256 else 0
        if stone != v: bad.append(f"picture of board {box.board}: {name((x, y))} shows {stone}, wanted {v}"); break
        mark = px(x, y, 3, 3); want = {1: BODY, 2: BODY + 1}.get(wants) if wants != v and (held == K["x"] or over) else None
        if want is not None and mark != want: bad.append(f"whose land, board {box.board}: {name((x, y))} shows {mark}, wanted {want}"); break
        if held == K["y"] and (px(x, y, -13, 0) // 2 == LIGHT // 2 and px(x, y, -13, 3) // 2 == LIGHT // 2) != (i in order) and v == 0: bad.append(f"the five moves, board {box.board}: {name((x, y))} is wrong"); break
    if q[0, 0] != LAND or (not over and px(*at, 17, 17) // 2 != BODY // 2 and not held): bad.append("the cursor is not where it should be")
def check(what, n): 
    if (box.board, box.total) != n: bad.append(f"{what}: at move {box.board} of {box.total}, wanted {n}")
def reply():                                                # wait for the computer's move
    n = len(moves)
    for _ in range(12):
        if len(moves) % 2 == 0: break
        frame()
    check("the computer's move", (len(moves),) * 2); landed(); n % 2 and len(moves) == n and bad.append("the computer did not move")
def mine(p=None, silly=True, new=None):                    # new: not this one, it is a way already
    b, c, _, _ = expected(moves); L = legal(b, c); f = last[0][2] if last[0] and last[0][0] == len(moves) else None
    if p is None: q = int(r.choice(np.argsort(-f)[:4])) if f is not None and r.random() < .7 else int(r.choice(np.nonzero(L[:P])[0])); p = (q % 19, q // 19)
    if p == new: return mine(None, silly, new)
    if silly and r.random() < .2 and (~L[:P]).any():                  # first a point where no stone may go: nothing must happen
        q = int(r.choice(np.nonzero(~L[:P])[0])); go((q % 19, q // 19)); n = box.total; tap("a"); count["refused"] += 1; rest(3); check("a refused move", (len(moves), n))
    go(p); moves.append(p); frame(K["a"]); check("my move", (len(moves),) * 2); frame()
    return p
if __name__ == "__main__":
    t0 = time.time()
    if sys.argv[1:2] == ["joined"]:                         # three boards, two answers: empty; my stone in the middle; the computer's reply
        raw = open(sys.argv[2], "rb").read(); parts = []; i = 0
        while i < len(raw): n = 22 * P + 38 if raw[i:i+1] == b"L" else 1450; parts.append((raw[i:i+1], raw[i+1:i+1+n])); i += 1 + n
        boards = [x for k, x in parts if k == b"L"]; heard = [x for k, x in parts if k == b"a"]; mv = []; same = 0
        for k, x in enumerate(boards):
            b, c, st, g = expected(mv); ok = x[:22*P] == st.astype(np.uint8).tobytes() and (np.frombuffer(x[22*P:], "<i2") == np.rint(g * 4096)).all(); ok or bad.append(f"board {k}")
            if k == 2: break
            a = net.look(x[:22*P], x[22*P:]); same += int((np.frombuffer(a, "<i2") == np.frombuffer(heard[k], "<i2")).sum()); v = np.frombuffer(a, "<i2").astype(int); f = np.where(legal(b, c)[:P], v[1:P+1], -10**6); i = int(f.argmax()); mv.append((9, 9) if k == 0 else None if f[i] < v[0] else (i % 19, i // 19))
        if len(boards) != 3 or len(heard) != 2 or same != 1450: bad.append(f"{len(boards)} boards, {len(heard)} answers, {same} of 1450 numbers")
        print(f"game and network circuits wired together: {same} of 1450 numbers as the exact model has them; Black {name(mv[0])}, the computer answers {name(mv[1])}"); [print("WRONG:", b) for b in bad]; print("FAIL" if bad else "PASS"); sys.exit(bool(bad))
    if sys.argv[1:2] == ["record"]:
        script = [p for _, p in records()[int(sys.argv[2])]] if sys.argv[2].isdigit() else [None if m < 0 else (m % 19, m // 19) for m in json.load(open(sys.argv[2]))]; script += [None] * (2 - sum(p is None for p in script[-2:])); Circuit.level(frame, 9); rest()
        while len(moves) < len(script):
            p = script[len(moves)]
            if p is None: tap("start"); moves.append(None); frame(K["a"]); frame()
            else: mine(tuple(p), False)
            if len(moves) < len(script): reply()
        rest(); look_at(); b, _, _, _ = expected(moves); own = last[0][3][P+1:2*P+1] * (1 if len(moves) % 2 == 0 else -1); stones = [sum(p is not None for p in moves[k::2]) for k in (0, 1)]; on = [sum(v == k for q in b.g for v in q) for k in (1, 2)]
        sure = np.where(np.array(b.g).reshape(-1) == 0, 256, 0); half = 2 * (int((own > sure).sum()) - int((own < -sure).sum()) - stones[0] + stones[1]) - 13; m = abs(half) // 2; two = lambda n: f" {n}  " if n < 10 else f" {n} "
        want = [two(stones[1] - on[1]), " *  " if half > 0 else " o  ", "WINS", (f"{m:>2}.5" if m < 100 else f"{m} "), two(stones[0] - on[0])]
        if words() != want: bad.append(f"the end shows {words()}, wanted {want}")
        tap("a"); rest(); check("nothing more after the end", (len(moves),) * 2); t1 = time.time(); n = len(moves)
        for k in range(12): tap("l")
        rest(30); check("back from the end", (n - 12, n)); [tap("r") for _ in range(12)]; rest(30); landed(); look_at(); check("and forward", (n, n)); print("the end:", want)
        print(f"{n} moves, {count['boards']} boards handed to the network, {count['seconds']} a second time for the other side, {count['refused']} refused, {count['pictures']} pictures read; busiest frame {slow:,} ticks, {time.time()-t0:.0f} s"); [print("WRONG:", b) for b in bad[:12]]
        print("FAIL" if bad else "PASS"); box.close(); sys.exit(bool(bad))
    N = int(sys.argv[1]) if len(sys.argv) > 1 else 24; Circuit.level(frame, 9); rest()      # level 9: no chance, always the favourite
    while len(moves) < N: mine(); reply(); rest(); look_at()
    look_at(K['x']); look_at(K['y']); look_at()
    for k in range(9): tap("l"); count["walks"] += 1; check("back", (len(moves) - k - 1, len(moves)))
    rest(30); landed(); look_at(); look_at(K["x"])
    rest(30)                                                # an old board: the network looks at it, and its pictures must be right
    for k in range(4): tap("r"); count["walks"] += 1
    check("forward", (len(moves) - 5, len(moves))); rest(30); landed(); here = len(moves) - 5; old = moves[here]; del moves[here:]; mine(new=old); reply(); rest(30)      # play on from there: another way. The old one stays
    rest(); before = len(moves); [tap("l") for _ in range(before)]; check("all the way back", (0, before)); rest(30)
    for _ in range(18 + 4 * before): frame(K["r"])          # hold R: run to the newest board
    check("run forward", (before, before)); rest(30); landed(); look_at()
    # the end: I pass, the computer goes on or passes; then the menu's GO, and a new game as White
    tap("start"); moves.append(None); frame(K["a"]); reply(); rest(); look_at(); check("a pass", (len(moves),) * 2)
    if moves[-1] is not None:                               # the menu's GO: the computer plays for me, and then for itself
        n = len(moves); tap("start"); tap("down"); tap("a"); rest(); check("the computer plays my move", (n + 2, n + 2)); landed(); look_at()
    tap("start"); [tap("down") for _ in range(3)]; moves.clear(); last[0] = None; before = box.total; frame(K["a"]); rest(); check("a new game as White: the computer begins", (1, 1)); landed(); look_at()
    print(f"{count['boards']} boards handed to the network, {count['seconds']} a second time for the other side, {count['played']} moves by the computer, {count['walks']} steps back and forward, {count['refused']} refused; busiest frame {slow:,} ticks, {time.time()-t0:.0f} s"); [print("WRONG:", b) for b in bad[:12]]
    print("FAIL" if bad else "PASS"); box.close(); sys.exit(bool(bad))
