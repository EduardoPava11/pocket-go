# How many presses of the pad does a player need to reach the next stone they play? Real 19 x 19 games, both players' own moves.
import os, sys, collections, numpy as np; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))+"/../../tools")
from katago import *
R=[[p for _,p in r] for r in records()]; print(len(R),"games", sum(map(len,R)),"moves")
D4=[(1,0),(-1,0),(0,1),(0,-1)]; D8=D4+[(1,1),(1,-1),(-1,1),(-1,-1)]; stars=(3,9,15)
def far(a,b,diag,wrap):
    d=[abs(a[k]-b[k]) for k in (0,1)]; d=[min(x,19-x) for x in d] if wrap else d; return max(d) if diag else sum(d)
def jump(kind,a,g):                                    # where a big step can bring you from a
    out=set()
    for dx,dy in D8:
        if kind=="star":                               # to the next of the nine star points in that direction
            x,y=a; nx=next((s for s in (stars if dx>0 else stars[::-1]) if (s-x)*dx>0),None) if dx else min(stars,key=lambda s:abs(s-x)); ny=next((s for s in (stars if dy>0 else stars[::-1]) if (s-y)*dy>0),None) if dy else min(stars,key=lambda s:abs(s-y))
            if nx is not None and ny is not None: out.add((nx,ny))
        if kind=="six":                                # six points further
            out.add((min(18,max(0,a[0]+6*dx)),min(18,max(0,a[1]+6*dy))))
        if kind=="stone":                              # along the line to the next stone, or to the edge
            x,y=a
            while 0<=x+dx<19 and 0<=y+dy<19:
                x+=dx; y+=dy
                if g[y][x]: break
            out.add((x,y))
    return out-{a}
def withjumps(kind,a,b,g):                             # best mix: some big steps first (one press each, the held button counts as one), then small ones
    best=far(a,b,True,False); front={a}; seen={a}
    for n in range(1,5):
        front={q for p in front for q in jump(kind,p,g)}-seen; seen|=front
        for q in front: best=min(best,1+n+far(q,b,True,False))
        if best<=n+2: break
    return best
T=collections.defaultdict(list)
for r in R[:60]:
    b=goban.Board(); c=1
    for k,p in enumerate(r):
        if p is not None and k>=2 and r[k-2] is not None and r[k-1] is not None:
            p=tuple(p); own=tuple(r[k-2]); his=tuple(r[k-1])
            T["pad only, from your last stone (today)"].append(far(own,p,False,False)); T["with diagonals"].append(far(own,p,True,False))
            T["diagonals, from the computer's stone"].append(far(his,p,True,False)); T["diagonals, his stone, edges joined"].append(far(his,p,True,True))
            for kind in ("star","six","stone"): T["diagonals, his stone, hold a button: "+{"star":"star to star","six":"six points","stone":"to the next stone"}[kind]].append(withjumps(kind,his,p,b.g))
        b.play(c,p); c=3-c
for k,v in T.items(): v=np.array(v); print(f"{k:62} average {v.mean():5.2f}   half within {int(np.median(v)):2}   one in ten needs {int(np.percentile(v,90)):2} or more   worst {v.max()}")
