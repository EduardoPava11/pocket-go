"""What every part of the core takes of the chip, and how much time it has to spare in a tick, out of Quartus's own reports of the last build:
  python3 tools/room.py [report]
The parts are modules of their own in the Verilog (src/Core.hs, src/Console.hs), and that is what makes this table possible."""
import os, sys
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); report = sys.argv[1] if sys.argv[1:] else TOP + "/quartus/work/pocket/output_files/ap_core.fit.rpt"
PARTS = [("the network", "theNetwork", []), ("the rules of Go, with ladders", "theRules", []), ("the small machine that runs the maze", "theWalker", []), ("the rest of the game: the maze's chip, levels, the count", "theGame", ["theRules", "theWalker"]),
         ("the screen", "theScreen", []), ("the memory chip's reader, and what joins the parts", "pocket_core:", ["theNetwork", "theGame", "theScreen"]), ("the frame: loading the file, the Pocket's side", "|apf_top", ["pocket_core:"])]
CHIP = (18480, 73920, 308, 198)
rows, on = {}, False
for l in open(report, encoding="latin-1"):
    if l.startswith("; Fitter Resource Utilization by Entity"): on = True
    elif on and l.startswith("; ") and "|" in l:
        c = [q.strip() for q in l.split(";")[1:]]; first = lambda s: float(s.split()[0].replace(",", ""))
        for _, name, _ in PARTS:
            if name in c[0].split("|")[-2 if c[0].endswith("|") else -1] + ("|apf_top" if c[0] == "|apf_top" else "") and name not in rows: rows[name] = [first(c[1]), first(c[7]), first(c[10]), 3 * first(c[11])]
    elif on and rows and not l.startswith(("+", ";")): break
missing = [n for _, n, _ in PARTS if n not in rows]
if missing: sys.exit(f"not in this report: {', '.join(missing)}")
# the time to spare: the worst of a slow chip, cold and warm (pocket/slowest.tcl). The part with the least sets the speed limit
slow = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(report))), "slowest.log"); spare = {}
for l in open(slow) if os.path.exists(slow) else []:
    if l.startswith("SPARE "): _, part, ns, *_ = l.split(); spare[part] = min(float(ns), spare.get(part, 99))
time = lambda name: f"{spare[name]:12.2f} ns" if name in spare else "  not measured"
print(f"{'':52s}{'logic (ALMs)':>16s}{'registers':>12s}{'memory blocks':>16s}{'multipliers':>13s}{'time to spare':>16s}")
total = [0] * 4
for label, name, within in PARTS:
    v = [a - sum(rows[w][k] for w in within) for k, a in enumerate(rows[name])]; total = [a + b for a, b in zip(total, v)]
    print(f"{label:52s}{v[0]:9,.0f}{100 * v[0] / CHIP[0]:5.0f} %{v[1]:12,.0f}{v[2]:16.0f}{v[3]:13.0f}{time(name.strip("|"))}")
print(f"{'together':52s}{total[0]:9,.0f}{100 * total[0] / CHIP[0]:5.0f} %{total[1]:12,.0f}{total[2]:16.0f}{total[3]:13.0f}{time(min(spare, key=spare.get, default=0))}"); print(f"{'the chip has':52s}{CHIP[0]:9,}{'':7s}{CHIP[1]:12,}{CHIP[2]:16}{CHIP[3]:13}{'of 13.47 ns':>15s}")
