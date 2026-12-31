# How many presses to the next stone, for a layout of pad, big step and tap back. `python3 design/draft/letters.py` (add `all` to try every layout; loose1 and loose2.json come from loose.py).
import os,sys,json,collections,numpy as np; sys.path.insert(0,"tools")
from katago import *
S=os.path.dirname(os.path.abspath(__file__)); XY=np.array([(i%19,i//19) for i in range(P)]); DX=XY[None,:,0]-XY[:,None,0]; DY=XY[None,:,1]-XY[:,None,1]; D=np.maximum(abs(DX),abs(DY)); MAN=abs(DX)+abs(DY)
SHAPE=np.minimum(abs(DX),abs(DY))*19+np.maximum(abs(DX),abs(DY)); e=np.minimum(XY,18-XY); PLACE=np.minimum(e[:,0],e[:,1])*10+np.maximum(e[:,0],e[:,1])
def load():
    G={"KataGo":[[None if p is None else p[1]*19+p[0] for _,p in r] for r in records()]}
    for n,f in (("looser","loose1.json"),("loosest","loose2.json")): G[n]=[[None if p is None else p[1]*19+p[0] for p in g] for g in json.load(open(f"{S}/{f}"))]
    return G
G=load();
def big(z,o,d): return [min(18,max(0,z%19+(d if dx and dy else o)*dx))+19*min(18,max(0,z//19+(d if dx and dy else o)*dy)) for dx in (-1,0,1) for dy in (-1,0,1)]
B={}
def table(o,d,hold=1):                                      # presses from any point to any other: big steps while the button is held, then single ones
    if (o,d,hold) in B: return B[o,d,hold]
    t=D.astype(float).copy(); R=[{z} for z in range(P)]
    for n in (1,2,3,4):
        R=[set().union(*[set(big(z,o,d)) for z in r]) for r in R]
        for s in range(P): t[s]=np.minimum(t[s],hold+n+D[list(R[s])].min(0))
    B[o,d,hold]=t; return t
def places(back,r,m):                                       # the earlier places: each stone further than r from those already there
    w=[back[0]]
    for z in back[1:]:
        if len(w)<m and all(D[z,q]>r for q in w): w.append(z)
    return w
def score(C,o,d,r,m,hold=1):
    t=table(o,d,hold); return np.array([min(j+t[z,q] for j,z in enumerate(places(back,r,m))) for _,back,q,_ in C])
def cases(g,every=1,at=0): return [(None,[z for z in g[:k][::-1] if z is not None],g[k],k) for k in range(1,len(g)) if g[k] is not None and k%every==at and any(z is not None for z in g[:k])]
best=None
if "all" in sys.argv:
    A=[c for n in ("KataGo","looser") for g in G[n][::2] for c in cases(g)]; print(len(A),"moves to choose the layout on")
    r1=sorted((score(A,o,d,0,1).mean(),o,d) for o in range(3,10) for d in range(3,10))[:6]; print("big step alone (straight, aslant):",[(round(v,2),o,d) for v,o,d in r1])
    best=[]
    for o,d in {(o,d) for _,o,d in r1}|{(6,6),(5,5),(6,4),(6,5)}:
        for r in range(0,7):
            for m in (2,3,4,6,10): best.append((score(A,o,d,r,m).mean(),o,d,r,m))
    best.sort(); print("with a tap back (straight, aslant, skip places nearer than, how many):",[(round(v,2),*x) for v,*x in best[:8]]); print("six and six:",[(round(v,2),*x) for v,*x in best if x[0]==6 and x[1]==6][:5])
print("on the half of the games not used for choosing:")
for n in G:
    C=[c for g in G[n][1::2] for c in cases(g)]; own=np.array([MAN[b[1] if len(b)>1 else b[0],q] for _,b,q,_ in C])
    for name,v in (("today",own),("cursor on the computer's stone",score(C,1,1,0,1,99)),("+ B held: six",score(C,6,6,0,1)),("+ a tap back to the stone before",score(C,6,6,0,10)),("+ the tap skips places within three points",score(C,6,6,3,10)),("+ the tap skips places within four points",score(C,6,6,4,10)),*([(f"the best of all layouts tried {best[0][1:]}",score(C,*best[0][1:]))] if best else [])):
        print(f"   {n:8} {name:58} average {v.mean():5.2f}   within 2: {100*(v<=2).mean():3.0f}%   within 3: {100*(v<=3).mean():3.0f}%   worst {int(v.max())}")
