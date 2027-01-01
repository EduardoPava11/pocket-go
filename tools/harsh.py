"""Makes the small memories of a circuit as unkind as the chip's may be:   python3 tools/harsh.py verilog/Umpire.topEntity folder
In a simulator a memory of 32 places shows a new value at once. On the chip nobody promises that in the tick right after the writing, and
Quartus does not say so in its timing report. Here that one tick gives every bit wrong. A circuit that still passes its tests does not lean on it.
It also watches that no weight changes in the tick in which its set steps into the multipliers."""
import glob, os, re, sys
src, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True); done = 0
def harsh(m):
    global done
    b = m[0]; name = re.search(r"reg (?:signed )?\[(\d+):0\] (RAM(?:_\d+)?) \[0:32-1\];", b)
    if not name: return b
    n = name[2]; clk = re.search(r"always @\(posedge (.+?)\)", b)[1]; we = re.search(r"\bif \((.*?)\s*\) begin", b)[1]
    wa = re.search(re.escape(n) + r"\[(.*)\] <= ", b)[1]; q, ra = re.search(r"assign (.+?) = " + re.escape(n) + r"\[(.*)\];", b).groups(); done += 1
    new = f"reg {n}_just = 0; reg [63:0] {n}_at = 0; always @(posedge {clk}) begin {n}_just <= {we}; {n}_at <= {wa}; end\n"
    new += f"  assign {q} = {n}[{ra}] ^ {{{int(name[1]) + 1}{{{n}_just && {n}_at == {ra}}}}};"
    return re.sub(r"assign .+? = " + re.escape(n) + r"\[.*\];", lambda _: new, b)
for f in sorted(glob.glob(src + "/*.v")):
    t = re.sub(r"// asyncRam begin.*?// asyncRam end", harsh, open(f).read(), flags=re.S)
    if re.search(r"assign swap = ", t) and re.search(r"assign gotSet = ", t):       # quartus/pocket_core.sdc counts on this
        clock = re.search(r"input wire\s+(\S+)\s*// clock", t)[1]      # in a part of the core it has another name than outside
        t = re.sub(r"(  assign swap = )", r'  always @(posedge ' + clock.replace("\\", r"\\") + r' ) if (swap && gotSet) begin $display("FAIL: a weight changed while its set stepped over"); $finish; end\n\1', t, count=1)
        print("weights watched")
    open(os.path.join(out, os.path.basename(f)), "w").write(t)
print(done, "small memories made harsh")
