"""The margin of a finished game, as the draft counts it, against the official result of 40 recorded games (39 have a margin). Needs the draft running."""
import re,json,urllib.request,collections
d=collections.Counter(); ex=[]; rules=collections.Counter()
for l in open(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'../../test/data19/games.sgf')):
    if not l.strip(): continue
    R=re.search(r'RE\[([^\]]*)\]',l); K=re.search(r'KM\[([^\]]*)\]',l); U=re.search(r'RU\[([^\]]*)\]',l); mv=[[1 if c=='B' else 2,-1 if (not p or p=='tt') else ord(p[0])-97+19*(ord(p[1])-97)] for c,p in re.findall(r';([BW])\[([a-t]{0,2})\]',l)]
    rules[(U and U[1],K and K[1])]+=1
    mv=mv[:next((k+1 for k in range(1,len(mv)) if mv[k][1]<0 and mv[k-1][1]<0),len(mv))]
    if not R or '+' not in R[1] or R[1][2:] in('R','T'): d['no margin']+=1; continue
    want=float(R[1][2:])*(1 if R[1][0]=='B' else -1); a=json.load(urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:'+__import__('os').environ.get('PORT','8783')+'/look',json.dumps(dict(moves=mv,next=3-mv[-1][0])).encode(),{'Content-Type':'application/json'})))
    st=[sum(1 for c,m in mv if c==q and m>=0) for q in(1,2)]; got=a['points']-st[0]+st[1]-float(K[1]); d[got-want]+=1; ex.append((want,got))
print(rules); print('ours minus the official margin -> games:',dict(d)); print('winner wrong:',sum((w>0)!=(g>0) for w,g in ex)); print([e for e in ex if e[0]!=e[1]][:8])
