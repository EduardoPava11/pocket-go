/* The board in the largest square the screen holds, and beside it what you can DO. A drawing, not the circuit.
   The screen is 800 x 720. Nineteen lines at 38 pixels fill its height; 39 pixels are left on each side, one more column of places for stones.
   The board has the colours: whose land. The sides have black, white and grey only: they say what the colours cannot.
     Left, WHERE TO GO BACK. The 19 moves of this game that gave away most, the earliest on top. A stone is a move: its colour played it, its size and its number are the points it gave away.
     Right, WHAT THIS MOVE BRINGS. The column is as high as the best move is worth, one line of the board is two points; the number stands at its foot.
       On top of it the stone in your hand, against it the other side's: the higher one leads, and carries the points it leads by, as Go writes it, B+6.
       A, B, C are your tries at this board: on the board where they were played, at the side where they have got to by now. A try as high as the stone in your hand takes its place: you have found it. */
"use strict";
const Sides=(()=>{
const S=typeof module!=="undefined"?require("../draft/screen.js"):Screen;
const W=800,H=720,N=19,P=361,Q=38,LEFT=39,RIGHT=761,FIRST=58,out=new Uint32Array(W*H);
const rgb=(r,g,b)=>(255<<24|b<<16|g<<8|r)>>>0,G=v=>rgb(v,v,v),DARK=G(14),GREY=G(127),part=c=>[c&255,c>>8&255,c>>16&255],mix=(a,b,t)=>{const p=part(a),q=part(b);return rgb(...p.map((v,i)=>Math.round(v+(q[i]-v)*t)))};
const T=[null,{rim:G(127),body:G(14),light:G(84)},{rim:G(128),body:G(241),light:G(171)}];
const dot=(x,y,c)=>{if(x>=0&&x<W&&y>=0&&y<H)out[y*W+x]=c},box=(x,y,w,h,c)=>{for(let j=Math.max(0,y);j<Math.min(H,y+h);j++)out.fill(c,j*W+Math.max(0,x),j*W+Math.min(W,x+w))};

/* the land at rest, as wide as the square */
const lands=new Map(),land=q=>{if(!lands.has(q)){if(lands.size>40)lands.clear();const L=new S.Land();L.board(q.g);L.hear(q.own,q.own,q.last);L.settle(300);lands.set(q,L.u)}return lands.get(q)};
const hold=v=>Math.min(18,Math.max(0,v)),axis=v=>{const f=Math.min(18.49,Math.max(-.49,v)),b=Math.floor(f),t=f-b;return[[b-1,b,b+1,b+2].map(hold),[(1-t)**3/6,(3*t**3-6*t*t+4)/6,(3*t+3*t*t-3*t**3+1)/6,t**3/6]]};
const ACROSS=Array.from({length:RIGHT-LEFT},(_,x)=>axis((x+LEFT-FIRST)/Q)),clip=(v,a,b)=>v<a?a:v>b?b:v;
function paint(q){const[uo,uf]=land(q),O=new Float64Array(N),F=new Float64Array(N);
  for(let y=0;y<H;y++){const[r,w]=axis((y-18)/Q);for(let c=0;c<N;c++){O[c]=F[c]=0;for(let j=0;j<4;j++){O[c]+=uo[r[j]*N+c]*w[j];F[c]+=uf[r[j]*N+c]*w[j]}}
    for(let x=0,p=y*W+LEFT;x<ACROSS.length;x++,p++){const[c,v]=ACROSS[x];out[p]=S.space(Math.round(clip((O[c[0]]*v[0]+O[c[1]]*v[1]+O[c[2]]*v[2]+O[c[3]]*v[3])/16,-128,127)),Math.round(clip((F[c[0]]*v[0]+F[c[1]]*v[1]+F[c[2]]*v[2]+F[c[3]]*v[3])/16,-127,127)))}}}
function lines(){const seen=new Set(),h=(x,y)=>{const p=y*W+x;if(x<LEFT||x>=RIGHT||y<0||y>=H||seen.has(p))return;seen.add(p);out[p]=(out[p]>>>1&0x7f7f7f|0xff000000)>>>0},L=18*Q;     // a line is the land itself, half as light
  for(let k=0;k<N;k++)for(let i=0;i<=L;i++){h(FIRST+i,18+k*Q);h(FIRST+k*Q,18+i)}for(let i=-1;i<=L+1;i++){h(FIRST+i,17);h(FIRST+i,19+L);h(FIRST-1,18+i);h(FIRST+1+L,18+i)}
  for(const a of[3,9,15])for(const b of[3,9,15])for(let j=-4;j<=4;j++)for(let i=-4;i<=4;i++)if(i*i+j*j<=17)h(FIRST+a*Q+i,18+b*Q+j)}
/* a stone, n pixels across; see: how much of it hides what is under it */
function stone(u,v,n,c,see=1){const m=(n-1)/2,s=Math.max(1,Math.round(n/12)),a=Math.floor(u-m),b=Math.floor(v-m),t=T[c];
  for(let j=0;j<n;j++)for(let i=0;i<n;i++){const x=i-m,y=j-m,d=4*(x*x+y*y);if(d>(n-.6)*(n-.6)||a+i<0||a+i>=W||b+j<0||b+j>=H)continue;
    if(see<1){dot(a+i,b+j,d>(n-5)*(n-5)?t.body:mix(out[(b+j)*W+a+i],t.body,see));continue}
    const e=n>14?3.4:n>9?2:0,p=x+(c===1?-s:s),r=y+(c===1?-s:s);dot(a+i,b+j,e&&d>(n-e)*(n-e)?t.rim:n>20&&d<=(n-9)*(n-9)&&4*(p*p+r*r)>(n-6)*(n-6)?t.light:t.body)}}
const D=[".##.#..##..##..##..##..#.##.","..#..##...#...#...#...#..###",".##.#..#...#..#..#..#...####","###....#...#.##....#...####.","#..##..##..#####...#...#...#","#####...###....#...##..#.##.",".##.#...#...###.#..##..#.##.","####...#...#..#...#..#...#..",".##.#..##..#.##.#..##..#.##.",".##.#..##..#.###...#...#.##."];
const A={A:".###.#...##...#######...##...##...#",B:"####.#...##...#####.#...##...#####.",C:".###.#...##....#....#....#...#.###."};
const glyph=(f,w,x,y,c)=>{for(let i=0;i<f.length;i++)if(f[i]==="#")box(x+i%w*3,y+(i/w|0)*3,3,3,c)};
const number=(n,u,v,c)=>{const s=String(Math.min(99,n)),w=s.length*15-3;[...s].forEach((k,j)=>glyph(D[k],4,u-(w>>1)+j*15,v-10,c))},letter=(k,u,v,c)=>glyph(A[k],5,u-7,v-10,c);

/* ---------------------------------------------------------------- what was given away, and what is at stake. both: at every board Black's lead if Black is next, and if White is next */
const gave=both=>{const r=[];for(let k=0;k+1<both.length;k++){const c=1+k%2;r.push({k,c,p:(both[k][c-1]-both[k+1][2-c])*(c===1?1:-1)})}return r};
const worst=both=>gave(both).sort((a,b)=>b.p-a.p).slice(0,N).sort((a,b)=>a.k-b.k);
const stake=(b,c)=>({c,worth:Math.max(0,b[0]-b[1]),lead:c===1?b[0]:-b[1],none:c===1?b[1]:-b[0]});         // none: where you are if you do not move here
const up=p=>Math.round(702-Q/2*p);
function left(list,here){box(0,0,37,H,GREY);list.forEach((e,i)=>{const v=18+Q*i,p=Math.max(0,Math.round(e.p)),d=Math.max(9,Math.min(37,Math.round(37*Math.sqrt(p/10))))|1;if(e.k===here)box(0,v-18,37,37,T[3-e.c].body);stone(18,v,d,e.c);if(p>=5)number(p,18,v,T[3-e.c].body)})}
function right(m,tries){const{c}=m,u=781,even=m.worth-m.lead,mine=Math.max(18,up(m.worth)),his=Math.max(18,up(even)),l=Math.round(Math.abs(m.lead)),got=t=>t.lead*(c===1?1:-1)-m.none,best=Math.max(-999,...tries.map(got));
  box(763,0,37,H,GREY);box(763,Math.max(0,up(m.worth)),37,H,mix(GREY,T[c].body,.55));number(Math.round(m.worth),u,707,T[3-c].body);
  const hand=()=>{if(best>m.worth-2)return;stone(u,mine,37,c,.62);if(m.lead>0&&l)number(l,u,mine,T[3-c].body)},other=()=>{if(even<.5)return;stone(u,his,37,3-c);if(m.lead<0&&l)number(l,u,his,T[c].body)};
  if(m.lead>0){other();hand()}else{hand();other()}                                        // the one that leads lies on top
  for(const t of tries){const v=clip(up(got(t)),18,702);stone(u,v,37,c);letter(t.name,u,v,T[3-c].body)}}

/* q: g the stones, own whose land, last the newest, c who is next, both the two leads. list: what was given away on this way. here: the move one has gone back to. tries: name, at, lead by now */
function scene(q,{list,here=-1,tries=[]}){
  box(0,0,W,H,DARK);left(list,here);right(stake(q.both,q.c),tries);paint(q);lines();const at=i=>[FIRST+i%N*Q,18+(i/N|0)*Q];
  for(let i=0;i<P;i++)if(q.g[i])stone(...at(i),37,q.g[i]);
  if(q.last>=0&&q.g[q.last]){const[u,v]=at(q.last);for(let j=-9;j<=9;j++)for(let i=-9;i<=9;i++){const d=i*i+j*j;if(d<=90&&d>42)dot(u+i,v+j,T[3-q.g[q.last]].body)}}
  for(const t of tries){const[u,v]=at(t.at);stone(u,v,37,q.c,.62);letter(t.name,u,v,T[3-q.c].body)}
  return out}
return{W,H,out,scene,gave,worst,stake}
})();
if(typeof module!=="undefined")module.exports=Sides;
