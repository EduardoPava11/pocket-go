# A pad that goes over the taken points: presses to the next stone on people's games. python3 skip.py games.npz
import os,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))+"/../../tools")
from letters_people import *
from katago import goban
D8=[(1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)]
def boards(i):
    b=goban.Board(); out=[]
    for t,m in enumerate(z["moves"][i]):
        out.append(np.array([v==0 for r in b.g for v in r]))
        if m<0: break
        b.play(1+t%2,None if m==361 else (int(m)%19,int(m)//19))
    return out
def edges(free,dirs,skip):
    E=[]
    for dx,dy in dirs:
        n=np.arange(P)
        for s in range(P):
            x,y=s%19+dx,s//19+dy
            if skip:
                while 0<=x<19 and 0<=y<19 and not free[y*19+x]: x+=dx; y+=dy
                if not(0<=x<19 and 0<=y<19): continue
            else: x=min(18,max(0,x)); y=min(18,max(0,y))
            n[s]=y*19+x
        E.append(n)
    return E
def far(back,E,big):
    t=np.full(P,99.)
    for j,q in enumerate(places(back,3)): t[q]=min(t[q],j)
    c=t.copy()
    for n in range(1,5):
        c2=np.full(P,99.)
        for g in big: np.minimum.at(c2,g,c+1)
        c=np.minimum(c,c2); t=np.minimum(t,c+1)
    while True:
        t2=t.copy()
        for g in E: np.minimum.at(t2,g,t+1)
        if (t2==t).all(): return t
        t=t2
def grid(o,dirs): return [np.array([min(18,max(0,s%19+dx*o))+19*min(18,max(0,s//19+dy*o)) for s in range(P)]) for dx,dy in dirs]
rng=np.random.default_rng(5); pick=np.sort(rng.choice(len(C),900,replace=False)); cache={}; res={k:[] for k in ("plain","skips","plain, no diagonals","skips, no diagonals")}; BG8,BG4=grid(6,D8),grid(6,D8[:4]); lost=0
for k in pick:
    i,t,back,p=C[k]; cache.setdefault(i,boards(i)); free=cache[i][t]
    for n,ds,sk,bg in (("plain",D8,0,BG8),("skips",D8,1,BG8),("plain, no diagonals",D8[:4],0,BG4),("skips, no diagonals",D8[:4],1,BG4)):
        f=far(back,edges(free,ds,sk),bg); u=(f>90)&(p>0); 
        if sk: lost+=p[u].sum()
        res[n].append(p@np.minimum(f,30))
TT=T[pick]; rk=RK[pick]; print(len(pick),"boards; stones that skipping can never reach, in 100:",round(100*lost/2/len(pick),2))
for n,v in res.items(): v=np.array(v); print(f"  {n:22} average {v.mean():.2f}   early {v[TT<60].mean():.2f}  middle {v[(TT>=60)&(TT<150)].mean():.2f}  late {v[TT>=150].mean():.2f}   20k {v[rk=='20k'].mean():.2f}  5d {v[rk=='5d'].mean():.2f}")
a=np.array(res["plain"])-np.array(res["skips"]); print(f"  saved with diagonals {a.mean():.2f} give or take {1.96*a.std()/len(a)**.5:.2f}")
