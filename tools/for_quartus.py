"""Makes a circuit's Verilog ready for Quartus:   python3 tools/for_quartus.py verilog/Core.topEntity folder
Two things, found on 2026-12-30 with Quartus 25.1:
1. Plain names. Names out of Haskell like \\sums' or c$app_arg crash Quartus while it rewrites logic for speed (hdb_inst_name.cpp, line 703).
2. The memories of 32 places that are read without waiting for a tick (the rules keep the board in them) go into the chip's small memories.
   Without the note Quartus builds them from loose registers: 13,000 of them, and the slowest wires of the whole core."""
import glob, os, re, sys
src, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True); noted = 0; names = {}      # one list for all files: a module's wires have the same names on both sides
for f in sorted(glob.glob(src + "/*.v")):
    t = open(f).read()
    t = re.sub(r"\\\S+\s", lambda m: names.setdefault(m[0].strip(), "q%d_" % len(names) + re.sub(r"\W", "_", m[0][1:].strip())) + " ", t)
    t = re.sub(r"(?<=\w)\$(?=\w)", "_S_", t)
    t, n = re.subn(r"^( *)(reg (?:signed )?\[\d+:0\] RAM(?:_\d+)? \[0:32-1\];)", r'\1(* ramstyle = "MLAB, no_rw_check" *) \2', t, flags=re.M); noted += n
    open(os.path.join(out, os.path.basename(f)), "w").write(t)
print(noted, "small memories noted")
