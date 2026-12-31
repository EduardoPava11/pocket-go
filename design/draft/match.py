# Whole games, always to the end: the computer, with some chance added to how much it likes each move, against people of a rank.
# After a win it meets a stronger rank, after a loss a weaker one. python3 match.py out.json [seconds in which new games start] [chance,chance,...]
#   chance@rank,... keeps the rank fixed and plays twelve games each (-19 is 20 kyu, 0 is 1 kyu, 1 is 1 dan)
import sys,json,time,numpy as np; from ranks import *
OUT=sys.argv[1]; LIMIT=float(sys.argv[2]) if len(sys.argv)>2 else 200; ARG=(sys.argv[3] if len(sys.argv)>3 else "0.6,0.8,1,1.25,1.5,1.75,2,2.4,3").split(","); NS=[float(x.split("@")[0]) for x in ARG]; FIX={float(x.split("@")[0]):int(x.split("@")[1]) for x in ARG if "@" in x}; LANES=12 if FIX else 8
rk=lambda v: f"{1-v}k" if v<=0 else f"{v}d"; START={.6:7,.8:5,1:3,1.25:0,1.5:-4,1.75:-9,2:-14}
r=np.random.default_rng(int.from_bytes(OUT.encode()[-9:],"big")); k=Kata(); t0=time.time(); done=[]; boards=0
def pick(d,T):                                              # the move it likes best once chance is added to each liking; it passes when passing is what it likes best without chance
    p=np.array(d["policy"]); q=p[:361]; ok=np.nonzero(q>0)[0]
    if not len(ok) or p[361]>q.max(): return 361
    return int(ok[np.argmax(np.log(q[ok])+T*r.gumbel(size=len(ok)))])
lanes=[dict(n=n,v=FIX.get(n,START.get(n,-19)),lane=i,round=0,moves=[]) for n in NS for i in range(LANES)]
def ask(i): g=lanes[i]; k.ask(i,g["moves"],None if len(g["moves"])%2==(g["lane"]+g["round"])%2 else rk(g["v"]))
for i in range(len(lanes)): ask(i)
busy=len(lanes)
while busy:
    d=k.get(); boards+=1; i=int(d["id"]); g=lanes[i]; m=g["moves"]; t=len(m); bot=(g["lane"]+g["round"])%2
    if m[-2:]==[361,361] or t>=340:
        L=d["rootInfo"]["scoreLead"]*(1 if bot==0 else -1); win=int(L>0); done.append(dict(n=g["n"],v=g["v"],win=win,moves=t,lead=round(L,1))); step=[4,3,2,1,1][min(4,g["round"])]; g["v"]=max(-19,min(9,g["v"]+(step if win else -step))); g["round"]+=1; g["moves"]=[]
        if FIX or time.time()-t0>LIMIT: busy-=1; continue
    elif t%2==bot: m.append(pick(d,g["n"]))
    else: h=np.maximum(0,np.array(d["humanPolicy"])); m.append(int(r.choice(362,p=h/h.sum())))
    ask(i)
k.p.kill(); json.dump(done,open(OUT,"w")); print(f"{len(done)} games, {boards} boards, {time.time()-t0:.0f} s, on average {np.mean([x['moves'] for x in done]):.0f} moves")
for n in NS: print(n," ".join(f"{rk(x['v'])}{'+' if x['win'] else '-'}" for x in sorted((x for x in done if x["n"]==n),key=lambda x:x["v"])))
