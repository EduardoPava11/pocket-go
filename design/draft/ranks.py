# Points given away a move: people of each rank, and the computer when it plays one of its first n favourites. Same boards, same judge (KataGo's own count of the score).
import json,subprocess,threading,queue,time,sys,os,numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); H=HERE+"/../../downloads/humanv0/b18c384nbt-humanv0.bin.gz"; K="/opt/homebrew/share/katago/kata1-b18c384nbt-s9996604416-d4316597426.bin.gz"
C="ABCDEFGHJKLMNOPQRST"; name=lambda i:"pass" if i==361 else C[i%19]+str(19-i//19)
class Kata:
    def __init__(s):
        s.p=subprocess.Popen(["/opt/homebrew/bin/katago","analysis","-config","/opt/homebrew/share/katago/configs/analysis_example.cfg","-model",K,"-human-model",H,"-override-config","logToStderr=false,logAllRequests=false,logDir=,logFile=/dev/null,numAnalysisThreads=64,numSearchThreadsPerAnalysisThread=1,nnMaxBatchSize=32"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True,bufsize=1)
        s.q=queue.Queue(); threading.Thread(target=lambda:[s.q.put(l) for l in s.p.stdout],daemon=True).start()
    def ask(s,i,moves,rank="20k",policy=True): s.p.stdin.write(json.dumps(dict(id=str(i),moves=[["BW"[t%2],name(m)] for t,m in enumerate(moves)],rules="japanese",komi=6.5,boardXSize=19,boardYSize=19,maxVisits=1,includePolicy=policy,overrideSettings=dict({"humanSLProfile":"rank_"+rank} if rank else {},reportAnalysisWinratesAs="BLACK")))+"\n"); s.p.stdin.flush()
    def get(s): d=json.loads(s.q.get(timeout=60)); assert "error" not in d,d; return d
    def many(s,qs):
        for i,q in enumerate(qs): s.ask(i,*q)
        out=[None]*len(qs)
        for _ in qs: d=s.get(); out[int(d["id"])]=d
        return out
RANKS=["20k","17k","15k","12k","10k","8k","5k","3k","1k","1d","3d","5d","9d"]
if __name__=="__main__":
    z=np.load(HERE+"/people.npz"); r=np.random.default_rng(4); n=int(sys.argv[1]) if len(sys.argv)>1 else 200; t0=time.time(); k=Kata(); pos=[]
    while len(pos)<n:
        g=int(r.integers(len(z["moves"]))); m=[int(x) for x in z["moves"][g] if x>=0]; t=int(r.integers(6,min(210,len(m)-2)))
        if 361 not in m[:t+1]: pos.append(m[:t])
    base=k.many([(m,) for m in pos]); IDX=[0,1,2,3,4,6,8,11,15,20,27,40]; qs=[]; who=[]
    for i,d in enumerate(base):
        o=np.argsort(-np.array(d["policy"][:361])); L=sum(x>=0 for x in d["policy"][:361])
        for a in IDX:
            if a<L: qs.append((pos[i]+[int(o[a])],"20k",False)); who.append((i,"computer",a))
    R=k.many([(m,x) for m in pos for x in RANKS]); 
    for i in range(len(pos)):
        for j,x in enumerate(RANKS):
            h=np.maximum(0,np.array(R[i*len(RANKS)+j]["humanPolicy"][:361])); h/=h.sum(); qs.append((pos[i]+[int(r.choice(361,p=h))],"20k",False)); who.append((i,x,0))
    A=k.many(qs); loss={}
    for (i,w,a),d in zip(who,A): s=1 if len(pos[i])%2==0 else -1; loss.setdefault((w,a),[]).append(s*(base[i]["rootInfo"]["scoreLead"]-d["rootInfo"]["scoreLead"]))
    k.p.kill(); f=np.interp(np.arange(41),IDX,[np.mean(loss["computer",a]) for a in IDX])
    print(f"{n} boards, {time.time()-t0:.0f} s. Points given away a move (give or take):"); print("  people  ","  ".join(f"{x} {np.mean(loss[x,0]):.2f} ({1.96*np.std(loss[x,0])/len(loss[x,0])**.5:.2f})" for x in RANKS)); print("  computer, one of its first n:","  ".join(f"{m}: {f[:m].mean():.2f}" for m in (1,2,3,4,5,6,8,10,13,17,22,30,40)))
