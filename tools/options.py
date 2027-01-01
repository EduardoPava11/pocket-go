"""What was every option worth? KataGo's network, in the chip's whole numbers, on the board after each of its five ideas, at every board of the recorded games (design/forks/session.js). In the chip the computer
reads them ahead while you think; here they are for the hill (design/forks/hill.js) and its test. Writes design/forks/options.js: for every board [the point, the lead after it in tenths for Black].
Usage: python3 tools/options.py            (a minute)"""
import json, os, pickle, subprocess, sys
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [os.path.join(TOP, "tools"), os.path.join(TOP, "game")]; os.chdir(TOP)
import numpy as np, katago as k
from board import goban
P, OUT = 361, "design/forks/options.js"
B = json.loads(subprocess.run(["node", "-e", """const F=require("./design/forks/forks.js"),Z=require("./design/forks/session.js");process.stdout.write(JSON.stringify([...Z].map(([up,move,lead,o,c,ideas])=>({up,move,lead,ideas}))))"""], capture_output=True, text=True, check=True).stdout)
def moves(b):
    w = []
    while b: w.append(B[b]["move"]); b = B[b]["up"]
    return w[::-1]
def ready(job):                                                             # the board after one more stone, and whose turn it is then
    q = goban.Board(); all_ = moves(job[0]) + [job[1]]; [q.play(1 + t % 2, None if m == P else (m % 19, m // 19)) for t, m in enumerate(all_)]; return k.features(q, 1 + len(all_) % 2)
if __name__ == "__main__":
    from multiprocessing import get_context
    prog, so = pickle.load(open("dist-game/network19.pkl", "rb")); jobs = [(b, i) for b in range(len(B)) for i in B[b]["ideas"] if i < P]; out = {}; same = differ = 0
    with get_context("fork").Pool(10) as pool: f = pool.map(ready, jobs, 8)
    for n in range(0, len(jobs), 64):
        part = f[n:n+64]; (_, win, lead, *_), _, _ = k.play(prog, so, np.stack([a for a, _ in part]).astype(np.float32), np.stack([g for _, g in part]).astype(np.float32))
        for (b, i), v in zip(jobs[n:n+64], np.asarray(lead).reshape(len(part), -1)[:, 0]): out.setdefault(b, []).append([i, int(round(float(v) * 10)) * (1 if (len(moves(b)) + 1) % 2 == 0 else -1)])
    of = {(b["up"], b["move"]): b["lead"] for b in B[1:]}
    for b, l in out.items():
        for i, v in l:
            if (b, i) in of: same += of[b, i] == v; differ += of[b, i] != v
    open(OUT, "w").write("/* What every idea of the computer was worth, board by board: [the point, Black's lead after it in tenths]. Written by tools/options.py */\nconst OPTIONS=" + json.dumps(out, separators=(",", ":")) + ";\nif(typeof module!==\"undefined\")module.exports=OPTIONS;\n")
    print(len(jobs), "options read.", same, "of them were played and agree with the recording,", differ, "differ"); sys.exit(differ > 0)
