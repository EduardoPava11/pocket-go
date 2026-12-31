# From wins and losses to ranks: strength as one smooth falling curve of the chance added to the computer's liking.  python3 fit.py games.json [more.json]
import sys,json,numpy as np
D=[x for f in sys.argv[1:] for x in json.load(open(f)) if x["n"]>=1]; T=np.array([x["n"] for x in D]); V=np.array([x["v"] for x in D],float); W=np.array([1 if x["win"] else -1 for x in D]); KN=np.array([1,1.25,1.5,1.75,2.1,3.0])
name=lambda v: "above 9 dan" if v>10 else "below 20 kyu" if v<-20.5 else (f"{1-round(v)} kyu" if round(v)<=0 else f"{round(v)} dan")
def fit(t,v,w,rounds=1500):                                 # strength at the knots (falling), and how much one rank is worth; climbed step by step
    p=np.array([12,-6,-9,-6,-4,-5,np.log(.3)],float); A=lambda p: np.interp(t,KN,np.cumsum(np.r_[p[0],np.minimum(p[1:6],0)])); f=lambda p: -np.log1p(np.exp(-np.exp(p[6])*(A(p)-v)*w)).sum()-.5*((p[6]-np.log(.3))/.5)**2-.0005*(p[1:6]**2).sum()
    b=f(p); r=np.random.default_rng(1); st=np.array([2,2,2,2,2,2,.2])
    for i in range(rounds):
        q=p+r.normal(size=7)*st*(r.random(7)<.4)*(.15+1.2*(1-i/rounds)); q[1:6]=np.minimum(q[1:6],0); c=f(q)
        if c>b: p,b=q,c
    return p
curve=lambda p: np.cumsum(np.r_[p[0],np.minimum(p[1:6],0)]); p=fit(T,V,W,6000); c=curve(p); r=np.random.default_rng(2); X=np.linspace(1,3,201); B=[]
for _ in range(60): i=r.integers(len(D),size=len(D)); B.append(np.interp(X,KN,curve(fit(T[i],V[i],W[i]))))
lo,hi=np.percentile(B,[10,90],0); y=np.interp(X,KN,c); print(f"{len(D)} games")
for v in (6,1,-4,-9,-14,-19): k=int(np.argmin(abs(y-v))); print(f"  {name(v):>12}: chance {X[k]:.2f}   four times in five the truth lies between {name(lo[k])} and {name(hi[k])}")
for t in sorted(set(T)): k=int(np.argmin(abs(X-t))); g=T==t; print(f"  chance {t:4}: {name(y[k]):>12}   ({(W[g]>0).sum()} of {g.sum()} won against {name(V[g].min())} to {name(V[g].max())})")
