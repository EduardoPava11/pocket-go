# Games by looser players: every move drawn from the network's liking, flattened by T. Many games side by side.
import os,sys,pickle,json,time,numpy as np; sys.path.insert(0,"tools")
from katago import *
T=float(sys.argv[1]); G=20; L=int(sys.argv[2]); prog,sO=pickle.load(open("dist-game/network19.pkl","rb")); r=np.random.default_rng(int(10*T)); bs=[goban.Board() for _ in range(G)]; t0=time.time(); H=[]
for t in range(L):
    c=1+t%2; F=[features(b,c) for b in bs]; o=play(prog,sO,np.stack([f[0] for f in F]).astype(np.float32),np.stack([f[1] for f in F]).astype(np.float32))[0][0]
    for i,b in enumerate(bs):
        ok=legal(b,c)[:P]; z=np.where(ok,o[i][:P],-1e9); p=np.exp((z-z.max())/T); p/=p.sum(); q=np.exp(z-z.max()); q/=q.sum(); H.append(float(-(q*np.log2(q+1e-12)).sum())); k=int(r.choice(P,p=p)); b.play(c,(k%19,k//19))
    if time.time()-t0>150: break
json.dump([[None if p is None else list(p) for _,p in b.moves] for b in bs],open(sys.argv[3],"w")); print(f"T {T}: {G} games of {t+1} moves, {time.time()-t0:.0f} s; the network's own doubt {np.mean(H):.2f} bits a move")
