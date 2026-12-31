# The same count as letters.py on people's play: every point a person might choose is weighed by how likely it is, so no luck of the draw.
# python3 letters_people.py games.npz [all]
import sys,numpy as np
z=np.load(sys.argv[1]); P=361; XY=np.array([(i%19,i//19) for i in range(P)]); DX=abs(XY[:,None,0]-XY[None,:,0]); DY=abs(XY[:,None,1]-XY[None,:,1]); D=np.maximum(DX,DY); MAN=DX+DY; LO=np.minimum(DX,DY)
RANKS=["20k","15k","10k","5k","1d","5d"]; B={}
def table(o,d):
    if (o,d) in B: return B[o,d]
    t=D.astype(np.float32).copy(); go=[[min(18,max(0,s%19+(d if dx and dy else o)*dx))+19*min(18,max(0,s//19+(d if dx and dy else o)*dy)) for dx in (-1,0,1) for dy in (-1,0,1)] for s in range(P)]
    R=[{s} for s in range(P)]
    for n in (1,2,3,4):
        R=[set(x for q in r for x in go[q]) for r in R]
        for s in range(P): t[s]=np.minimum(t[s],1+n+D[list(R[s])].min(0))
    B[o,d]=t; return t
def places(back,r,m=10):
    w=[]
    for q in back:
        if len(w)<m and all(D[q,x]>r for x in w): w.append(q)
    return w
C=[]
for i,t,h in zip(z["game"],z["turn"],z["liking"]):
    back=[int(m) for m in z["moves"][i][:t][::-1] if m!=361]
    if not back: continue
    h=h[:P].astype(np.float64); s=h.sum()
    if s<.5: continue                                       # most likely a pass: there is nothing to reach
    C.append((i,t,back,h/s))
G=np.array([c[0] for c in C]); T=np.array([c[1] for c in C]); RK=z["rank"][G]; VS=z["computer"][G]; half=(G//2)%2==0
def cost(c,o,d,r,m=10): t=table(o,d); return np.min([j+t[q] for j,q in enumerate(places(c[2],r,m))],0)
def score(o,d,r,m=10,which=range(len(C))): return np.array([C[k][3]@cost(C[k],o,d,r,m) for k in which])
def own(c): w=c[2]; return MAN[w[1] if len(w)>1 else w[0]]
W={}
def straight(o):                                           # no diagonals at all: four directions, big steps of o with B held
    if o in W: return W[o]
    t=MAN.astype(np.float32).copy(); go=[[min(18,s%19+o)+19*(s//19),max(0,s%19-o)+19*(s//19),s%19+19*min(18,s//19+o),s%19+19*max(0,s//19-o)] for s in range(P)]; R=[{s} for s in range(P)]
    for n in range(1,7):
        R=[set(x for q in r for x in go[q])|r for r in R]
        for s in range(P): t[s]=np.minimum(t[s],1+n+MAN[list(R[s])].min(0))
    W[o]=t; return t
def sc(o,r,which,far=1): 
    t=straight(o); return np.array([C[k][3]@np.min([j+t[q] for j,q in enumerate(places(C[k][2],r))],0) for k in which])
if __name__=="__main__":
    print(len(C),"boards. In 100 stones, from the stone just played:"); S=[("touch",0,1),("diagonal",1,1),("knight's move",1,2),("one-point jump",0,2)]
    f=lambda k,a,b: C[k][3][(LO[C[k][2][0]]==a)&(D[C[k][2][0]]==b)].sum()
    F={n:np.array([f(k,a,b) for k in range(len(C))]) for n,a,b in S}; lay=[("pad from his own last stone",np.array([c[3]@own(c) for c in C])),("cursor on the newest stone",np.array([c[3]@D[c[2][0]] for c in C])),("+ B held: six",score(6,6,0,1)),("+ tap B, as in the draft",score(6,6,3))]
    old=np.array([c[3]@(np.min([D[q] for q in places(c[2],3,99)],0)<=2) for c in C])
    print("     "+" ".join(f"{n:>15}" for n in F)+"   four together   near some place")
    for rk in RANKS+["all"]:
        s=(RK==rk)|(rk=="all"); print(f"{rk:4} "+" ".join(f"{100*v[s].mean():15.0f}" for v in F.values())+f"{100*sum(v[s].mean() for v in F.values()):16.0f}{100*old[s].mean():18.0f}")
    print("\npresses to reach the next stone"); 
    for n,v in lay: print(f"  {n:30}"+"  ".join(f"{rk} {v[RK==rk].mean():5.2f}" for rk in RANKS)+f"   all {v.mean():5.2f}   against KataGo {v[VS].mean():5.2f}   early {v[T<60].mean():5.2f}  middle {v[(T>=60)&(T<150)].mean():5.2f}  late {v[T>=150].mean() if (T>=150).any() else 0:5.2f}")
    if "all" in sys.argv:
        tr=[k for k in range(len(C)) if half[k]][::4]; res=sorted((score(o,d,r,10,tr).mean(),o,d,r) for o in range(3,9) for d in range(3,9) for r in (1,2,3,4,5)); print("\nbest layouts on half the games (straight, aslant, places further apart than):",[(round(a,3),*b) for a,*b in res[:5]],"  six, six, three:",[round(a,3) for a,*b in res if b==[6,6,3]])
        te=[k for k in range(len(C)) if not half[k]]; b=res[0][1:]; x=score(*b,10,te); y=score(6,6,3,10,te); print(f"on the other half: best {b} {x.mean():.2f}, the draft {y.mean():.2f}")
    print()
    allk=range(0,len(C),3); K0=np.array(list(allk)); rk=RK[K0]
    rows=[("cursor on the newest stone",np.array([C[k][3]@MAN[C[k][2][0]] for k in allk])),("+ B held: six",sc(6,99,allk)),("+ tap B, as in the draft",sc(6,3,allk))]
    print("never a diagonal:"); 
    for n,v in rows: print(f"  {n:30}"+"  ".join(f"{q} {v[rk==q].mean():5.2f}" for q in RANKS)+f"   all {v.mean():5.2f}")
    tr=[k for k in allk if half[k]]; te=[k for k in allk if not half[k]]; res=sorted((sc(o,r,tr).mean(),o,r) for o in range(3,9) for r in (1,2,3,4,5)); print("  best on half the games (step, places further apart than):",[(round(float(a),2),*b) for a,*b in res[:5]]); b=res[0][1:]; print(f"  on the other half: best {b} {sc(*b,te).mean():.2f}, the draft {sc(6,3,te).mean():.2f}")
    # where do the dear ones go?
    c1=[cost(C[k],6,6,3) for k in allk]; bins=np.array([[C[k][3][(c>=a)&(c<b)].sum() for a,b in ((0,2.5),(2.5,3.5),(3.5,4.5),(4.5,99))] for k,c in zip(allk,c1)]); print("share of stones needing up to 2, 3, 4, 5 or more presses (with diagonals):",np.round(100*bins.mean(0)).astype(int).tolist()," worst",int(max(c.max() for c in c1)))
