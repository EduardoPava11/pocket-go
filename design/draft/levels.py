# What does it cost, in points a move, when the computer plays one of its N favourite moves at random instead of the first?
import os, sys, time, pickle, numpy as np; TOP=os.path.dirname(os.path.abspath(__file__))+"/../../"; sys.path[:0]=[TOP+"tools",TOP+"game"]
import pocket; from katago import *
R=[[p for _,p in r] for r in records()]; r=np.random.default_rng(3)
prog,sO=pickle.load(open(TOP+"dist-game/network19.pkl","rb"))
def look(F): return play(prog,sO,np.stack([f[0] for f in F]).astype(np.float32),np.stack([f[1] for f in F]).astype(np.float32))[0]
pos=[]; t=time.time()
for i in range(48):
    g=R[i%40]; n=int(r.integers(4,min(220,len(g)-4))); b=goban.Board(); c=1
    for p in g[:n]: b.play(c,p if p is None else tuple(p)); c=3-c
    pos.append((b,c))
print("boards",round(time.time()-t,1)); t=time.time(); F=[features(b,c) for b,c in pos]; print("features each",(time.time()-t)/len(F))
t=time.time(); A=look(F); ranks=[0,1,2,3,4,6,8,11,15,20,27,36,50,70,100,140]; Q=[]; who=[]
for i,(b,c) in enumerate(pos):
    L=legal(b,c)[:P]; order=np.argsort(np.where(L,-A[0][i][:P],1e9),kind="stable"); m=int(L.sum())
    for k in ranks:
        if k>=m: continue
        q=int(order[k]); h=goban.Board(); cc=1
        for cc,p in b.moves: h.play(cc,p)
        h.play(c,(q%19,q//19)); Q.append(features(h,3-c)); who.append((i,k))
print(len(Q),"boards after a move",round(time.time()-t,1)); B=look(Q); loss={k:[] for k in ranks}
for n,(i,k) in enumerate(who): loss[k].append(float(A[2][i][0]+B[2][n][0]))      # my lead before, minus my lead after
m=[np.mean(loss[k]) for k in ranks]; print("rank:average points lost by playing exactly that favourite"); print({k+1:round(x,2) for k,x in zip(ranks,m)})
full=np.interp(np.arange(141),ranks,m); print("one of the first n at random, points lost a move:",{n:round(float(full[:n].mean()),2) for n in (1,2,3,4,6,8,12,18,27,40,60,90,140)}); print(round(time.time()-t,1),"s")
