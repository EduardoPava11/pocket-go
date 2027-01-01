/* What the Pocket shows. A drawing, not the circuit. The screen is 800 x 720; the largest square is the 19 x 19 points, 39 pixels are left on each side.
   There are two full views, the board and the branching, and X changes between them. No board is ever shown small.
   Everything is made of three things. The board: where? The 19 x 19 points and the lines between them. The tree: what if? The stones that were tried. The colour: whose? The land.
   Three sentences hold everywhere:
     A number on a stone is what that move gave away, in points, against the best that is known. No number: nothing better is known.
     A stone you can look through is not on the board: it is still to come, or it is a branch you may take, or an idea of the computer's (Y): the larger, the more it likes it.
     Four corners are you: where you are, and beside the board, at which end of the scale your side sits.
     Beside the board, dark ground means Black leads there, light ground White.
   Left, BACK: the moves on the way through this board that gave away most, the earliest on top. A small stone behind one is another branch that was tried there; its colour is who leads in it.
   Right, ON: where the game goes from here. The middle is an even game, up is Black's, down is White's. The see-through stones: where it goes if Black has the next move, and if White has. The full ones: the branches.
*/
"use strict";
const View=(()=>{
const S=typeof module!=="undefined"?require("../draft/screen.js"):Screen;
const W=800,H=720,N=19,P=361,Q=38,LEFT=39,RIGHT=761,FIRST=58,out=new Uint32Array(W*H);
const rgb=(r,g,b)=>(255<<24|b<<16|g<<8|r)>>>0,G=v=>rgb(v,v,v),DARK=G(14),EVEN=G(127),BLACKS=G(58),WHITES=G(197),part=c=>[c&255,c>>8&255,c>>16&255],mix=(a,b,t)=>{const p=part(a),q=part(b);return rgb(...p.map((v,i)=>Math.round(v+(q[i]-v)*t)))};
const T=[null,{rim:G(127),body:G(14),light:G(84)},{rim:G(128),body:G(241),light:G(171)}],clip=(v,a,b)=>v<a?a:v>b?b:v;
const dot=(x,y,c)=>{if(x>=0&&x<W&&y>=0&&y<H)out[y*W+x]=c},box=(x,y,w,h,c)=>{for(let j=Math.max(0,y);j<Math.min(H,y+h);j++)out.fill(c,j*W+Math.max(0,x),j*W+Math.min(W,x+w))};

/* the land at rest, in the middle of its swing between the two readings, as wide as the square */
const lands=new Map(),land=(key,q)=>{if(!lands.has(key)){if(lands.size>60)lands.delete(lands.keys().next().value);const L=new S.Land();const mid=q.own.map((v,i)=>v+q.then[i]>>1);L.board(q.g);L.hear(mid,mid,q.last);L.settle(300);lands.set(key,L.u)}return lands.get(key)};
const hold=v=>clip(v,0,18),axis=v=>{const f=clip(v,-.49,18.49),b=Math.floor(f),t=f-b;return[[b-1,b,b+1,b+2].map(hold),[(1-t)**3/6,(3*t**3-6*t*t+4)/6,(3*t+3*t*t-3*t**3+1)/6,t**3/6]]};
const ACROSS=Array.from({length:RIGHT-LEFT},(_,x)=>axis((x+LEFT-FIRST)/Q));
const ALL={board:true,tree:true,colour:true,flip:false};                                                                 // what is shown: each of the three can be left out, and the players can change places
function colour(u,part){if(!part.colour||!u)return box(LEFT,0,RIGHT-LEFT,H,EVEN);const[uo,uf]=u,O=new Float64Array(N),F=new Float64Array(N);
  for(let y=0;y<H;y++){const[r,w]=axis((y-18)/Q);for(let c=0;c<N;c++){O[c]=F[c]=0;for(let j=0;j<4;j++){O[c]+=uo[r[j]*N+c]*w[j];F[c]+=uf[r[j]*N+c]*w[j]}}
    for(let x=0,p=y*W+LEFT;x<ACROSS.length;x++,p++){const[c,v]=ACROSS[x];out[p]=S.space(Math.round(clip((O[c[0]]*v[0]+O[c[1]]*v[1]+O[c[2]]*v[2]+O[c[3]]*v[3])/16,-128,127)),Math.round(clip((F[c[0]]*v[0]+F[c[1]]*v[1]+F[c[2]]*v[2]+F[c[3]]*v[3])/16,-127,127)))}}}
const deeper=()=>{const seen=new Set();return(x,y)=>{const p=y*W+x;if(x<LEFT||x>=RIGHT||y<0||y>=H||seen.has(p))return;seen.add(p);out[p]=(out[p]>>>1&0x7f7f7f|0xff000000)>>>0}};     // a line is the land itself, half as light
function lines(){const h=deeper(),L=18*Q;
  for(let k=0;k<N;k++)for(let i=0;i<=L;i++){h(FIRST+i,18+k*Q);h(FIRST+k*Q,18+i)}for(let i=-1;i<=L+1;i++){h(FIRST+i,17);h(FIRST+i,19+L);h(FIRST-1,18+i);h(FIRST+1+L,18+i)}
  for(const a of[3,9,15])for(const b of[3,9,15])for(let j=-4;j<=4;j++)for(let i=-4;i<=4;i++)if(i*i+j*j<=17)h(FIRST+a*Q+i,18+b*Q+j)}
/* a stone, n pixels across; see: how much of it hides what is under it */
function stone(u,v,n,c,see=1){const m=(n-1)/2,s=Math.max(1,Math.round(n/12)),a=Math.floor(u-m),b=Math.floor(v-m),t=T[c];
  for(let j=0;j<n;j++)for(let i=0;i<n;i++){const x=i-m,y=j-m,d=4*(x*x+y*y);if(d>(n-.6)*(n-.6)||a+i<0||a+i>=W||b+j<0||b+j>=H)continue;
    if(see<1){dot(a+i,b+j,d>(n-5)*(n-5)?t.body:mix(out[(b+j)*W+a+i],t.body,see));continue}
    const e=n>14?3.4:n>8?2:0,p=x+(c===1?-s:s),r=y+(c===1?-s:s);dot(a+i,b+j,e&&d>(n-e)*(n-e)?t.rim:n>20&&d<=(n-9)*(n-9)&&4*(p*p+r*r)>(n-6)*(n-6)?t.light:t.body)}}
const D=[".##.#..##..##..##..##..#.##.","..#..##...#...#...#...#..###",".##.#..#...#..#..#..#...####","###....#...#.##....#...####.","#..##..##..#####...#...#...#","#####...###....#...##..#.##.",".##.#...#...###.#..##..#.##.","####...#...#..#...#..#...#..",".##.#..##..#.##.#..##..#.##.",".##.#..##..#.###...#...#.##."];
const number=(n,u,v,c,z=3)=>{const s=String(Math.min(99,n)),w=s.length*5*z-z;[...s].forEach((k,j)=>{const f=D[k];for(let i=0;i<28;i++)if(f[i]==="#")box(u-(w>>1)+j*5*z+i%4*z,v-(7*z>>1)+(i/4|0)*z,z,z,c)})};
const points=p=>Math.round(p/10),marked=(u,v,c,p,see)=>{stone(u,v,37,c,see);if(p>=15)number(points(p),u,v,T[3-c].body)};                       // a stone, and what it gave away

/* BACK: a place is a move that gave points away. was: Black's lead before it; others: Black's leads in the other branches tried there; ahead: it is not on the board now */
const ground=l=>l>=20?BLACKS:l<=-20?WHITES:EVEN;
function back(list){box(0,0,37,H,EVEN);list.slice(0,N).forEach((e,i)=>{const v=18+Q*i;box(0,v-19,37,38,ground(e.was));e.others.slice(0,4).forEach((l,k)=>stone(k&1?5:32,k>1?v+13:v-13,13,l>0?1:2));marked(18,v,e.c,e.p,e.ahead?.62:1)})}
/* ON: how far from the middle a lead stands. Three points are the first line, then the lines lie 4, 5, 6 ... points apart: 7, 12, 18, 25, 33, 42, 52 */
const far=l=>{const p=Math.min(52,Math.abs(l)/10);return Math.round(360-Math.sign(l)*Q*(Math.sqrt(2*p+6.25)-2.5))};
function on(q){const u=781;box(763,0,37,333,BLACKS);box(763,333,37,54,EVEN);box(763,387,37,333,WHITES);
  const both=[[1,q.black],[2,q.white]];if(q.next===1)both.reverse();for(const[c,l]of both)if(l!==null)stone(u,far(l),37,c,c===q.next?.62:.3);
  const w=q.ways.filter(w=>w.lead!==null).map(w=>({...w,v:far(w.lead)})).sort((a,b)=>a.v-b.v);
  for(let i=1;i<w.length;i++)w[i].v=Math.max(w[i].v,w[i-1].v+Q);for(let i=w.length-1,m=664;i>=0;i--,m-=Q)w[i].v=Math.min(w[i].v,m);                // two that are worth the same stand side by side
  for(const e of w)marked(u,e.v,e.c,e.p,1);
  if(q.lead!==null&&points(Math.abs(q.lead)))number(points(Math.abs(q.lead)),u,q.lead>0?18:702,T[q.lead>0?2:1].body)}
/* q: you the side you sit on, key a name for the board, g the stones, own whose land, then the same if the other side were next, last the newest stone, next who moves, black and white the lead if the one or the other is next, lead the best that is known, ways the branches: at, c, p, lead */
const at=i=>[FIRST+i%N*Q,18+(i/N|0)*Q];
function board(q,list,hand=-1,part=ALL,ideas=null){if(part.flip){q=turned(q);list=list.map(turnedMove)}box(0,0,W,H,DARK);if(part.tree){back(list);on(q);corners(781,q.you===1?18:702,q.you,18)}else sides();colour(part.colour&&land(q.key,q),part);if(part.board){lines();
  for(let i=0;i<P;i++)if(q.g[i])stone(...at(i),37,q.g[i]);
  if(q.last>=0&&q.g[q.last]){const[u,v]=at(q.last);for(let j=-9;j<=9;j++)for(let i=-9;i<=9;i++){const d=i*i+j*j;if(d<=90&&d>42)dot(u+i,v+j,T[3-q.g[q.last]].body)}}}
  if(part.tree){const w=new Map(q.ways.map(w=>[w.at,w]));if(ideas)ideas.forEach((i,k)=>{if(i<P&&!w.has(i))stone(...at(i),37-6*k,q.next,.62)});for(const e of w.values())if(e.at<P&&(!ideas||ideas.includes(e.at)))marked(...at(e.at),e.c,e.p,.62);if(hand>=0)corners(...at(hand),q.next)}
  return out}
/* the four corners: you */
const corners=(u,v,c,n=20)=>{for(const[a,b]of[[-1,-1],[1,-1],[-1,1],[1,1]])for(const[r,k]of[[3,T[3-c].body],[0,T[c].body]]){const g=n+(r?1:0);box(a<0?u-g:u+g-10-(r?2:0),b<0?v-g:v+g-(r?5:3),10+(r?3:1),r?6:4,k);box(a<0?u-g:u+g-(r?5:3),b<0?v-g:v+g-10-(r?2:0),r?6:4,10+(r?3:1),k)}},sides=()=>{box(0,0,37,H,EVEN);box(763,0,37,H,EVEN)};
/* the players change places: every stone, every number and every colour becomes its opposite */
const turnedMove=e=>({...e,c:3-e.c,was:-e.was,others:e.others.map(l=>-l)}),minus=l=>l===null?null:-l;
function turned(s){if(s.cells)return{...s,cells:s.cells.map(e=>({...e,o:e.o===null?null:-1-e.o})),stones:s.stones.map(e=>({...e,c:3-e.c})),here:{...s.here,c:3-s.here.c},ends:s.ends.map(e=>({...e,lead:minus(e.lead)}))};
  const o=v=>v.map(x=>-1-x);return{...s,you:3-s.you,key:s.key+"turned",g:s.g.map(v=>v&&3-v),own:o(s.own),then:o(s.then),next:3-s.next,black:minus(s.white),white:minus(s.black),lead:minus(s.lead),ways:s.ways.map(w=>({...w,c:3-w.c,lead:minus(w.lead)}))}}

const shine=o=>S.space(o,o);                                                                                                      // one flat colour: of a board, in the picture of the memory
/* THE BRANCHING (t from Game.maze): the same square, the same points, the same colours. Where a path goes on there is a line; where none is, there is a wall. The colour of a point: Black's chance on that board,
   and, by the same walk along the lines as on the board of the game, whose the ends are that it leads to. Grey points: nobody has been there.
   Your row is drawn strong as far as you are. A try that your side has won runs out of the square on the right; every other one is a dead end. Change sides, and the ways out are the other side's. Beside it stands what each try has come to: the lead at its end, on dark ground if it is Black's */
function walk(g,ways){let u=new Int32Array(P);for(let i=0;i<P;i++)u[i]=g[i]===1?16384:g[i]===2?-16384:0;                          // src/Influence.hs. ways: 1 a line to the right, 2 down, 4 to the left, 8 up
  for(let n=0;n<81;n++){const t=new Int32Array(P);for(let i=0;i<P;i++){if(g[i]){t[i]=u[i];continue}const w=ways[i],s=(w&8?u[i-N]:u[i])+(w&2?u[i+N]:u[i])+(w&4?u[i-1]:u[i])+(w&1?u[i+1]:u[i]);t[i]=(s<0?s+3:s)>>2}u=t}
  return u.map(p=>{const m=Math.abs(p),w=Math.min(255,m>>6),s=Math.sign(p)*Math.min(2047,m>>3)*(w-(w>>4));return s+127+(s<0?1:0)>>8})}
const window_=t=>[clip(t.here.x-9,0,t.wide-N),clip(t.here.y-9,0,t.rows-N)];                                                    // more than 19 tries, or more than 18 forks on one way: the view goes with you
function branching(t,list,part=ALL){if(part.flip)t=turned(t);const[ox,oy]=window_(t),none=part.flip?-1:0,o=new Int32Array(P).fill(none),g=new Uint8Array(P),ways=new Uint8Array(P),own=new Array(P).fill(null),put=(x,y,f)=>{x-=ox;y-=oy;if(x>=0&&x<N&&y>=0&&y<N)f(y*N+x)};
  for(const e of t.cells)put(e.x,e.y,i=>{o[i]=e.o??none;own[i]=e.r;if(e.end&&e.o!==null)g[i]=e.o>=0?1:2});
  for(let i=0;i<P;i++){const r=own[i];if(!r)continue;const a=i%N<N-1&&own[i+1],b=i<P-N&&own[i+N];if(a&&(a===r||a.up===r)){ways[i]|=1;ways[i+1]|=4}if(b===r){ways[i]|=2;ways[i+N]|=8}}
  box(0,0,W,H,DARK);if(part.tree){back(part.flip?list.map(turnedMove):list);results(t,oy)}else sides();
  const L=new S.Land();L.shines=walk(g,ways);const mid=Array.from(o);L.hear(mid,mid,180);L.settle(300);colour(L.u,part);branching.said={o:mid,g:Array.from(g),ways:Array.from(ways)};
  if(part.board&&!part.tree)lines();else if(part.board){const h=deeper(),fat=i=>(i/N|0)+oy===t.here.y&&i%N+ox<t.here.x?1:0;
    for(const e of t.ends)if(e.out)for(let y=e.y0;y<=e.y1;y++)put(t.wide-1,y,i=>{const[a,b]=at(i),z=t.here.y===y&&t.here.x===t.wide-1?1:0;for(let k=0;k<RIGHT-a;k++)for(let v=-z;v<=z;v++)h(a+k,b+v)});              // the way out: its lines run on, out of the square
    for(let i=0;i<P;i++){const[a,b]=at(i),z=fat(i);if(ways[i]&1)for(let k=-z;k<=Q+z;k++)for(let y=-z;y<=z;y++)h(a+k,b+y);if(ways[i]&2)for(let k=0;k<=Q;k++)h(a,b+k);if(!own[i])for(let y=-1;y<=1;y++)for(let x=-1;x<=1;x++)h(a+x,b+y)}}
  if(part.tree){for(const e of t.stones)put(e.x,e.y,i=>marked(...at(i),e.c,e.p,e.lit?1:.62));put(t.here.x,t.here.y,i=>corners(...at(i),t.here.c))}
  branching.rows=r=>[(r.y0-oy)*Q-1,(r.y1+1-oy)*Q-1];                                                                                 // from which line of the screen to which a try goes
  branching.where=(x,y)=>{const c=clip(Math.round((x-FIRST)/Q),0,N-1)+ox,r=clip(Math.round((y-18)/Q),0,N-1)+oy;return t.cells.find(e=>e.x===c&&e.y===r)||null};                                                  // which board lies under a point
  return out}
function results(t,oy){for(const e of t.ends){const a=Math.max(0,(e.y0-oy)*Q-1),b=Math.min(H,(e.y1+1-oy)*Q-1);if(b<=0||a>=H)continue;box(763,a,37,b-a-1,e.lead===null?EVEN:ground(e.lead));if(e.lead!==null&&points(Math.abs(e.lead)))number(points(Math.abs(e.lead)),781,a+b>>1,T[e.lead>0?2:1].body)}}

/* THE MENU, behind Select: words on the same points, in your colour, for the menu is yours. Your stone lies on the line you have chosen. rows: [line of the board, text, and for a choice its points: [point, colour, number, taken]] */
const letters=(s,u,v,z,c)=>{for(const ch of s){const f=S.FONT[ch];if(f)for(let i=0;i<35;i++)if(f[i]==="#")box(u+i%5*z,v-(7*z>>1)+(i/5|0)*z,z,z,c);u+=(ch===" "?4:6)*z}};
function menu(m,list,q,part=ALL){if(part.flip){q=turned(q);list=list.map(turnedMove);m={...m,you:3-m.you,rows:m.rows.map(([y,t,c,z])=>[y,t,c&&c.map(([x,s,n,k])=>[x,3-s,n,k]),z])}}box(0,0,W,H,DARK);back(list);on(q);colour(null,part);const h=deeper();for(let i=0;i<P;i++){const[a,b]=at(i);for(let y=-1;y<=1;y++)for(let x=-1;x<=1;x++)h(a+x,b+y)}
  m.rows.forEach(([y,text,choice,z=5],k)=>{const v=18+Q*y;letters(text,FIRST+Q*(z<5?1:3)-12,v,z,T[m.you].body);if(k===m.pick)stone(FIRST+Q,v,37,m.you);for(const[x,c,n,taken]of choice||[]){const u=FIRST+Q*x;if(taken)stone(u,v,37,c);else stone(u,v,m.closed?.(k,x)?9:27,c,.3);if(n!==null&&(taken||!m.closed?.(k,x)))number(n,u,v,T[3-c].body,taken?3:2)}});
  return out}
const off=()=>{out.fill(G(0));return out};
return{W,H,out,board,branching,menu,off,at,far,points,shine,walk,ALL}
})();
if(typeof module!=="undefined")module.exports=View;
