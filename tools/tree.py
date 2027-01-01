"""The tree of moves (src/Tree.hs) held to a plain tree (test/TreeTest.hs), in Haskell and without any Verilog: L, R, forks and ways, a million small steps in seconds.
Then the same test on fifteen trees with one fault planted in each. The test must see every one of them, and see it as a wrong answer: a tree that does not
compile, or a test that breaks off, is no fault caught.
  python3 tools/tree.py [name of a fault ...]"""
import os, sys, shutil, subprocess, tempfile, glob; from concurrent.futures import ThreadPoolExecutor
TOP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); TREE, PARTS = (open(f"{TOP}/src/{f}.hs").read() for f in ("Tree", "Parts"))
FAULTS = {
    'ring_order':   ('toBeside = if some t then Just (last t, now t)', 'toBeside = if some t then Just (first t, now t)'),
    'ring_open':    ('toBeside = Just (born, if some t then first t else born)', 'toBeside = Just (born, born)'),
    'way_forgotten':('was = mine t }, none { toWay = Just (node t, now t) })', 'was = mine t }, none)'),
    'new_way_not_taken':('toWay = Just (node t, now t), toRow = Just (at t + 1, (mine t, False))','toRow = Just (at t + 1, (mine t, False))'),
    'chance_lost':  ('toSight = Just (born, mine t)', "toSight = Just (born, even')"),
    'sixteenth':    ('else satSucc SatBound (nr t)', 'else nr t + 1'),
    'one_board_less':('count t == 1024', 'count t == 1023'),
    'fork_here':    ('after = resize (at t) + 2', 'after = resize (at t) + 1'),
    'old_way_on':   ('toWay = Just (born, 0)', 'toWay = Nothing'),
    'fork_unmarked':('toRow = Just (at t, (mine t, some t)) } )', 'toRow = Just (at t, (mine t, False)) } )'),
    'row_chance':   ('u = t { was = sight see', 'u = t { was = mine t'),
    'pass_counted': ('nr = if by see == pass then nr t else satSucc','nr = if by see == pass then satSucc SatBound (nr t) else satSucc'),
    'pass_chosen':  ('now = if by see == pass then beside see else now t','now = now t'),
    'not_the_first':('Stone else Free, now = first t','Stone else Free, now = last t'),
    'end_short':    ('ends = step t }', 'ends = at t + 1 }'),
}
GHC = ["ghc-9.8.4", "-package-env", (glob.glob(TOP + "/.ghc.environment.*") or ["-"])[0], "-O1"] + "-XGHC2021 -XDataKinds -XDerivingStrategies -XDeriveAnyClass -XLambdaCase -XNoStarIsType -XTypeFamilies -XViewPatterns -XTemplateHaskell -fplugin GHC.TypeLits.Extra.Solver -fplugin GHC.TypeLits.Normalise -fplugin GHC.TypeLits.KnownNat.Solver".split()
def one(name):
    a, b = FAULTS.get(name, ("", "")); d = tempfile.mkdtemp()
    if name and TREE.count(a) != 1: return name, f"NOT PLANTED, {TREE.count(a)} places"
    for f, text in (("Tree", TREE.replace(a, b) if name else TREE), ("Parts", PARTS)): open(f"{d}/{f}.hs", "w").write("{-# LANGUAGE NoImplicitPrelude #-}\n" + text)
    c = subprocess.run([*GHC, f"-i{d}", "-outputdir", d + "/out", TOP + "/test/TreeTest.hs", "-o", d + "/test"], capture_output=True, text=True)
    r = None if c.returncode else subprocess.run([d + "/test", *(["8", "4000"] if name else ["20", "6000"])], capture_output=True, text=True); shutil.rmtree(d)
    if r is None: return name, "DOES NOT COMPILE " + c.stderr[-400:]
    o = r.stdout.strip().split("\n"); wrong = [l for l in o if l.startswith("WRONG")]
    return name, "PASS " + " ".join(o[:-1]) if o[-1] == "PASS" and r.returncode == 0 else "FAIL " + wrong[0] if o[-1] == "FAIL" and wrong else "BROKE OFF " + (r.stderr or r.stdout)[-300:]
if __name__ == "__main__":
    with ThreadPoolExecutor(4) as x: got = dict(x.map(one, sys.argv[1:] or ["", *FAULTS]))
    bad = [f"{n or 'the tree itself'}: {s[:400]}" for n, s in got.items() if not s.startswith("FAIL " if n else "PASS ")]
    print(got.get("", "")[5:][:300]); print(f"{len(got) - ('' in got) - sum(b.split(':')[0] in FAULTS for b in bad)} of {len(got) - ('' in got)} planted faults caught"); [print("WRONG:", b) for b in bad]; print("FAIL" if bad else "PASS"); sys.exit(bool(bad))
