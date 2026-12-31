# Games as people of a rank play them: every move drawn from KataGo's network of human play (downloads/humanv0).
# In half of them White is KataGo's own first choice, as in the game on the Pocket. python3 people.py out.npz [games a rank] [seconds]
import os,json,subprocess,threading,queue,time,sys,numpy as np
HOME=os.path.dirname(os.path.abspath(__file__))+"/../../"; H=HOME+"downloads/humanv0/b18c384nbt-humanv0.bin.gz"; K="/opt/homebrew/share/katago/kata1-b18c384nbt-s9996604416-d4316597426.bin.gz"
OUT=sys.argv[1]; G=int(sys.argv[2]) if len(sys.argv)>2 else 16; LIMIT=float(sys.argv[3]) if len(sys.argv)>3 else 60
RANKS=["20k","15k","10k","5k","1d","5d"]; LONG=240; r=np.random.default_rng(19)
p=subprocess.Popen(["/opt/homebrew/bin/katago","analysis","-config","/opt/homebrew/share/katago/configs/analysis_example.cfg","-model",K,"-human-model",H,"-override-config","logToStderr=false,logAllRequests=false,logDir=,logFile=/dev/null,numAnalysisThreads=64,numSearchThreadsPerAnalysisThread=1,nnMaxBatchSize=32"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True,bufsize=1)
Q=queue.Queue(); threading.Thread(target=lambda:[Q.put(l) for l in p.stdout],daemon=True).start()
C="ABCDEFGHJKLMNOPQRST"; name=lambda i:"pass" if i==361 else C[i%19]+str(19-i//19)
games=[dict(rank=k,computer=g%2==1,moves=[],over=False) for k in RANKS for g in range(G)]; rows=[]
def ask(i):
    g=games[i]; p.stdin.write(json.dumps(dict(id=str(i),moves=[["BW"[t%2],name(m)] for t,m in enumerate(g["moves"])],rules="japanese",komi=6.5,boardXSize=19,boardYSize=19,maxVisits=1,includePolicy=True,overrideSettings={"humanSLProfile":"rank_"+g["rank"]}))+"\n"); p.stdin.flush()
for i in range(len(games)): ask(i)
alive=len(games); t0=time.time(); n=0
while alive and time.time()-t0<LIMIT:
    d=json.loads(Q.get(timeout=60)); assert "error" not in d,d
    i=int(d["id"]); g=games[i]; t=len(g["moves"]); n+=1
    if g["computer"] and t%2==1: m=int(np.argmax(d["policy"]))
    else:
        h=np.maximum(0,np.array(d["humanPolicy"],float)); h/=h.sum(); m=int(r.choice(362,p=h)); rows.append((i,t,h.astype(np.float16)))
    g["moves"].append(m)
    if len(g["moves"])>=LONG or g["moves"][-2:]==[361,361]: alive-=1
    else: ask(i)
p.kill(); L=[len(g["moves"]) for g in games]
np.savez_compressed(OUT,game=np.array([x[0] for x in rows]),turn=np.array([x[1] for x in rows]),liking=np.array([x[2] for x in rows]),moves=np.array([g["moves"]+[-1]*(LONG-len(g["moves"])) for g in games],np.int16),rank=np.array([g["rank"] for g in games]),computer=np.array([g["computer"] for g in games]))
print(f"{n} boards in {time.time()-t0:.0f} s, {len(games)} games of {min(L)} to {max(L)} moves, {alive} unfinished")
