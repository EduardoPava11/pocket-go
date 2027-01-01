"""KataGo's network behind two pipes, for tools/maze.mjs. It is told how a board came about, and gets the 22 pictures and 19 numbers that the game's circuit has shown of it. Those it works out anew, from the
moves alone, as KataGo does (tools/katago.py); or it gets none of them, if only the answer is wanted. Back come: how many of the numbers are other, and the network's answer in the circuit's own whole numbers: pass, 361 moves, 361 owners, win, loss, lead."""
import json, os, struct, sys
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [TOP + "/tools", TOP + "/game"]; os.chdir(TOP)
from katago import *; from pocket import Network
net = Network(); from_, to = open(sys.argv[1], "rb"), open(sys.argv[2], "wb"); known = {}
def board(q):
    b = given(q["given"]); c = 2 if q["given"] else 1
    for m in q["line"]: b.play(c, None if m == P else (m % N, m // N)); c = 3 - c
    return b, c
while (n := from_.read(4)):
    q = json.loads(from_.read(struct.unpack("<i", n)[0])); b, c = board(q); s, g = (turned if q["other"] else features)(b, c)
    planes, nums = (s.reshape(-1).astype(np.uint8).tobytes(), np.rint(g * 4096).astype("<i2").tobytes()) if q.get("alone") else (from_.read(22 * P), from_.read(38))
    wrong = int((np.frombuffer(planes, np.uint8) != s.reshape(-1).astype(np.uint8)).sum() + (np.frombuffer(nums, "<i2") != np.rint(g * 4096).astype(int)).sum()); key = planes + nums
    if key not in known: known[key] = net.look(planes, nums)
    to.write(struct.pack("<h", min(wrong, 30000)) + known[key]); to.flush()
