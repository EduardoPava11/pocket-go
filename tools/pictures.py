"""The pictures of README.md and design/map.html, as the screen circuit draws them: a game on the real circuits with the real network, both sides by its first choice,
then twelve moves back, two more ways from there, and a walk through the fork. The way to a picture is quick; from the last board before it on, every frame goes through
the screen and the network's answers come 48 frames after the question, as on the chip: so the colour of the land is what you would see.
  python3 tools/pictures.py folder [moves]      (62 moves of your side: about a minute)"""
import os, sys, time
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]
import numpy as np
import display
from pocket import NAMES, Circuit, Network
out = sys.argv[1]; os.makedirs(out, exist_ok=True); box = Circuit(seconds=True); net = Network(); ideas = []; reply = None; now = 0; alive = False; nothing = bytes(1450)
key = lambda *n: sum(1 << NAMES[k] for k in n)
def frame(held=0):
    global ideas, reply, now
    if reply and now >= reply[0]: box.answer(reply[1]); reply = None
    ask, _ = box.frame(held, draw=False, alive=alive); now += 1
    if ask:
        second = ask is box.other; reply = (now + 47 * alive, nothing if second and not alive else net.look(*ask))      # on the way nobody sees the second look
        if not second: ideas = [int(i) for i in np.argsort(-np.frombuffer(reply[1], "<i2")[1:362], kind="stable")[:9]]
def tap(*n): frame(key(*n)); frame()
def rest(n=190): [frame() for _ in range(n)]                         # read once, read twice, and the land at rest
def go(i):                                                           # the cursor to a point, with the pad, and six at a time with B
    for _ in range(60):
        dx, dy = i % 19 - (box.cursor & 31), i // 19 - (box.cursor >> 5)
        if dx == dy == 0: return
        k = "right" if dx > 0 else "left" if dx else "down" if dy > 0 else "up"
        if abs(dx or dy) >= 6: frame(key("b")); frame(key("b", k)); frame(key("b")); frame()
        else: tap(k)
    raise SystemExit("the cursor does not get there")
def play(i):                                                         # a stone, and the computer's answer to it, as far as the network has read the board then
    go(i); at = box.board; tap("a")
    for _ in range(300):
        if box.board >= at + 2 and box.known: return
        frame()
    raise SystemExit("the computer does not answer")
def shot(name, held=0):
    global alive
    alive = True; rest(); due = now + 2
    while getattr(box, "drawn", -1) < due: frame(held)
    display.png(f"{out}/{name}.png", 800, 720, box.colours); print(f"{name}: move {box.board} of {box.total}, {time.time() - began:.0f} s", flush=True)
began = time.time(); Circuit.level(frame, 9); frame(); frame()
for _ in range(int(sys.argv[2]) if sys.argv[2:] else 62): play(ideas[0])
for _ in range(12): tap("l")
for _ in range(4): frame()
home, others = box.board, ideas[1:3]
for i in others:                                                     # two more ways from here, each with a few moves
    play(i)
    for _ in range(3): play(ideas[0])
    while box.board != home: tap("l")
    for _ in range(4): frame()
tap("select"); shot("fork"); tap("r"); shot("along"); tap("b", "r"); shot("end"); shot("land", key("x")); tap("b", "l"); tap("l"); tap("l"); shot("ideas", key("y")); box.close()
