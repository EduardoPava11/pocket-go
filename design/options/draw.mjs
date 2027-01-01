// Options for the whole 800 x 720, drawn from one real board with the network's real numbers. A drawing, not the circuit: node draw.mjs ways.json pictures   (ways.json holds the boards and what the network says of them)
import fs from "fs";import zlib from "zlib";import {createRequire} from "module";const need=createRequire(import.meta.url),S=need("../draft/screen.js");
const crc=b=>{let c=~0;for(const x of b){c^=x;for(let k=0;k<8;k++)c=c>>>1^(c&1?0xedb88320:0)}return~c>>>0},chunk=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),l=Buffer.alloc(4),e=Buffer.alloc(4);l.writeUInt32BE(d.length);e.writeUInt32BE(crc(b));return Buffer.concat([l,b,e])};
function png(px,w,h,file){const raw=Buffer.alloc(h*(1+w*3));for(let y=0,o=0,p=0;y<h;y++){raw[o++]=0;for(let x=0;x<w;x++,p++){const c=px[p];raw[o++]=c&255;raw[o++]=c>>8&255;raw[o++]=c>>16&255}}const i=Buffer.alloc(13);i.writeUInt32BE(w,0);i.writeUInt32BE(h,4);i[8]=8;i[9]=2;fs.writeFileSync(file,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk("IHDR",i),chunk("IDAT",zlib.deflateSync(raw)),chunk("IEND",Buffer.alloc(0))]))}
const D=JSON.parse(fs.readFileSync(process.argv[2])),dir=process.argv[3],W=800,H=720,N=19,P=361;let out=new Uint32Array(W*H);
const rgb=(r,g,b)=>(255<<24|b<<16|g<<8|r)>>>0,ch=c=>[c&255,c>>8&255,c>>16&255],G=v=>rgb(v,v,v),mix=(a,b,t)=>{const p=ch(a),q=ch(b);return rgb(...p.map((v,i)=>Math.round(v+(q[i]-v)*t)))};
const BLACK=1,WHITE=2,T=[null,{rim:G(127),body:G(14),light:G(84)},{rim:G(128),body:G(241),light:G(171)}],BLUE=S.space(100,0),AMBER=S.space(-101,0);
const dot=(x,y,c)=>{if(x>=0&&x<W&&y>=0&&y<H)out[y*W+x]=c},get=(x,y)=>x>=0&&x<W&&y>=0&&y<H?out[y*W+x]:0,box=(x,y,w,h,c)=>{for(let j=Math.max(0,y);j<Math.min(H,y+h);j++)for(let i=Math.max(0,x);i<Math.min(W,x+w);i++)out[j*W+i]=c};
/* the land as it comes to rest: owner and influence at the 361 points */
const lands=new Map(),land=q=>{if(lands.has(q))return lands.get(q);const L=new S.Land();L.board(q.g);L.hear(q.land[0],q.land[0],q.last);L.settle(400);const u=L.u.map(v=>Float64Array.from(v));lands.set(q,u);return u};
const spline=t=>[(1-t)**3/6,(3*t**3-6*t*t+4)/6,(3*t+3*t*t-3*t**3+1)/6,t**3/6],hold=v=>Math.min(18,Math.max(0,v));
const axis=v=>{const f=Math.min(18.49,Math.max(-.49,v)),b=Math.floor(f);return[[b-1,b,b+1,b+2].map(hold),spline(f-b)]};
function paint(q,x0,y0,px,py,[xa,ya,xb,yb],fade=0){                                    // x0, y0: the middle of the first point. Beyond the board the colours run out
  const[uo,uf]=land(q),cols=[];for(let x=xa;x<xb;x++)cols.push(axis((x-x0)/px));
  for(let y=ya;y<yb;y++){const[r,w]=axis((y-y0)/py),O=new Float64Array(N),F=new Float64Array(N);for(let c=0;c<N;c++)for(let j=0;j<4;j++){O[c]+=uo[r[j]*N+c]*w[j];F[c]+=uf[r[j]*N+c]*w[j]}
    for(let x=xa;x<xb;x++){const[c,v]=cols[x-xa];let o=0,f=0;for(let j=0;j<4;j++){o+=O[c[j]]*v[j];f+=F[c[j]]*v[j]}let k=1;if(fade){const a=Math.max(0,(x0-px/2-x)/px,(x-x0-18.5*px)/px),b=Math.max(0,(y0-py/2-y)/py,(y-y0-18.5*py)/py);k=Math.max(0,1-Math.hypot(a,b)/fade);k=k*k*(3-2*k)}
      out[y*W+x]=S.space(Math.round(Math.max(-128,Math.min(127,o*k/16))),Math.round(Math.max(-127,Math.min(127,f*k/16))))}}}
const half=(x,y)=>{if(x>=0&&x<W&&y>=0&&y<H){const p=y*W+x;out[p]=(out[p]>>>1&0x7f7f7f|0xff000000)>>>0}};
function lines(x0,y0,px,py,edge=1){const X=18*px,Y=18*py,seen=new Set(),h=(x,y)=>{const k=y*W+x;if(!seen.has(k)){seen.add(k);half(x,y)}};
  for(let k=0;k<N;k++){for(let i=0;i<=X;i++)h(x0+i,y0+k*py);for(let i=0;i<=Y;i++)h(x0+k*px,y0+i)}
  for(let e=1;e<=edge;e++){for(let i=-e;i<=X+e;i++){h(x0+i,y0-e);h(x0+i,y0+Y+e)}for(let i=-e;i<=Y+e;i++){h(x0-e,y0+i);h(x0+X+e,y0+i)}}
  const r=py>30?4:py>20?3:1;for(const a of[3,9,15])for(const b of[3,9,15])for(let j=-r;j<=r;j++)for(let i=-r;i<=r;i++)if(i*i+j*j<=r*r+1)h(x0+a*px+i,y0+b*py+j)}
function stone(u,v,n,c,ghost=0){const m=(n-1)/2,s=Math.max(1,Math.round(n/12)),a=Math.floor(u-m),b=Math.floor(v-m);
  for(let j=0;j<n;j++)for(let i=0;i<n;i++){const x=i-m,y=j-m,d=4*(x*x+y*y);if(d>(n-.6)*(n-.6))continue;const t=T[c],e=n>14?3.4:n>9?2:0,rim=d>(n-e)*(n-e)&&e,sx=c===1?x-s:x+s,sy=c===1?y-s:y+s,l=n>20&&d<=(n-9)*(n-9)&&4*(sx*sx+sy*sy)>(n-6)*(n-6);
    if(ghost){dot(a+i,b+j,d>(n-5)*(n-5)?t.body:mix(get(a+i,b+j),t.body,ghost))}else dot(a+i,b+j,rim?t.rim:l?t.light:t.body)}}
const disc=(u,v,r,c)=>{for(let j=-r;j<=r;j++)for(let i=-r;i<=r;i++)if(i*i+j*j<=r*r+r)dot(u+i,v+j,c)};
const circle=(u,v,r,w,c)=>{for(let j=-r;j<=r;j++)for(let i=-r;i<=r;i++){const d=i*i+j*j;if(d<=r*r+r&&d>(r-w)*(r-w)+(r-w))dot(u+i,v+j,c)}};
const FONT={"+":".......#....#..#####..#....#.......","-":"...............#####...............","0":".###.#...##..###.#.###..##...#.###.","1":"..#...##....#....#....#....#...###.","2":".###.#...#....#...#...#...#...#####","3":"#####...#...#.....#.....##...#.###.","4":"...#...##..#.#.#..#.#####...#....#.","5":"######....####.....#....##...#.###.","6":"..##..#...#....####.#...##...#.###.","7":"#####....#...#...#...#....#....#...","8":".###.#...##...#.###.#...##...#.###.","9":".###.#...##...#.####....#...#..##..",A:".###.#...##...#######...##...##...#",B:"####.#...##...#####.#...##...#####.",C:".###.#...##....#....#....#...#.###."};
const wide=(s,z)=>s.length*6*z-z,mid=(s,u,v,z,c)=>{s=String(s);let x=u-(wide(s,z)>>1),y=v-(7*z>>1);for(const k of s){const f=FONT[k];if(f)for(let i=0;i<35;i++)if(f[i]==="#")box(x+i%5*z,y+(i/5|0)*z,z,z,c);x+=6*z}};
/* one board anywhere on the screen, with what lies on its points */
function board(q,x0,y0,px,py,o={}){
  const at=i=>[x0+i%N*px,y0+(i/N|0)*py],n=Math.min(px,py);
  if(!o.bare){o.area&&paint(q,x0,y0,px,py,o.area,o.fade);lines(x0,y0,px,py,n>25?1:0)}
  for(let i=0;i<P;i++)if(q.g[i])stone(...at(i),n,q.g[i]);
  if(q.last>=0&&q.g[q.last]&&!o.quiet){const[u,v]=at(q.last);n>25?circle(u,v,9,3,T[3-q.g[q.last]].body):disc(u,v,n>15?3:2,T[3-q.g[q.last]].body)}
  if(o.wish)for(let i=0;i<P;i++){const b=o.wish.b[i],w=o.wish.w[i];if(q.g[i]||!(b||w))continue;const[u,v]=at(i),R=[0,3,5,7,9,11,13];if(b&&w)half2(u,v,R[b],R[w]);else{disc(u,v,R[b||w]+1,T[b?1:2].rim);disc(u,v,R[b||w],T[b?1:2].body)}}
  if(o.line)o.line.forEach((m,k)=>{const c=(k%2?3-o.first:o.first),[u,v]=at(m);stone(u,v,n,c,.62);n>25&&mid(k+1,u,v,3,T[3-c].body)});       // a way on from here, numbered as in a book
  if(o.other)o.other.forEach(([m,s])=>{const[u,v]=at(m);stone(u,v,n,o.first,.62);mid(s,u,v,3,T[3-o.first].body)});
  if(o.hand!==undefined){const[u,v]=at(o.hand);stone(u,v,n,o.c,.5)}
  return at}
const half2=(u,v,l,r)=>{const m=Math.max(l,r)+1;for(let j=-m;j<=m;j++)for(let i=-m;i<=m;i++){const q=i<0?l:r,c=i<0?1:2,d=i*i+j*j;if(d<=q*q+q)dot(u+i,v+j,T[c].body);else if(d<=(q+1)*(q+1)+q+1)dot(u+i,v+j,T[c].rim)}};
const save=n=>{png(out,W,H,`${dir}/${n}.png`);out=new Uint32Array(W*H).fill(G(127))};
const h=D.here,w=D.ways,first=h.c,mine=w[0].moves[0],look=k=>({...w[k].end,g:h.g,last:h.last}),rest=k=>w.map((x,i)=>[x.moves[0],"ABC"[i]]).filter((x,i)=>i!==k);       // looking at a way: the stones of now, the land where it leads
out.fill(G(127));
/* 1. the board is the whole screen, its points a little wider than high, as on a wooden board */
{const g=[40,27,40,37],a=[0,0,W,H];
 board(h,...g,{area:a,hand:mine,c:first});save("1-play");
 board(D.ask,...g,{area:a,wish:D.ask.wish});save("1-ask");board(D.ask10,...g,{area:a,wish:D.ask10.wish});save("1-ask10");
 for(const k of[0,1]){lands.set(look1(k),land(w[k].end));board(look1(k),...g,{area:a,line:w[k].moves,first,other:rest(k)});save("1-back"+(k?"-b":""))}}
function look1(k){look1.m??=[];return look1.m[k]??=look(k)}
/* 2. the board, and the game underneath it from left to right, as L and R go */
const shift=(l,m)=>Math.sign(l)*Math.round(m*Math.abs(l)/(Math.abs(l)+10));
function river(ways,on){const y0=662,n=74,split=ways?556:762,cw=split/n;                    // blue from below: Black's part; amber from above: White's
  const col=(x,x2,l,ya,yb,pale)=>{const m=(ya+yb)/2,c=Math.round(m+shift(-l,(yb-ya)*.5));box(x,ya,x2-x,c-ya,pale?mix(AMBER,G(127),.62):AMBER);box(x,c,x2-x,yb-c,pale?mix(BLUE,G(127),.62):BLUE)};
  box(0,y0,W,H-y0,G(14));D.leads.forEach((l,k)=>col(Math.round(k*cw),Math.round((k+1)*cw),l,y0+3,H,false));
  if(ways){const b=ways.length,hh=H-y0-3,x0=split+30,fw=(W-x0)/9;ways.forEach((q,i)=>{const ya=Math.round(y0+3+i*(hh+3)/b),yb=Math.round(y0+3+(i+1)*(hh+3)/b)-3;if(i===on)box(split+6,ya,22,yb-ya,T[2].body);mid("ABC"[i],split+17,(ya+yb)>>1,2,T[i===on?1:2].body);q.leads.forEach((l,k)=>col(Math.round(x0+k*fw),Math.round(x0+(k+1)*fw),l,ya,yb,false))})}
  else{box(765,y0+3,35,H-y0-3,G(127));stone(782,692,33,first,.5)}}
{const g=[58,17,38,35],a=[0,0,W,661];
 board(h,...g,{area:a,hand:mine,c:first});river();save("2-play");
 board(look1(0),...g,{area:a,line:w[0].moves,first,other:rest(0)});river(w,0);save("2-back")}
/* 3. where the game forks, the screen does too: the board of now, and every way on as a board of its own. In the middle, who leads in each */
function lead(u,v,l,n=57){const p=l>0?1:2,s=String(Math.round(Math.abs(l))),z=3,x0=u-((12+wide(s,z))>>1);stone(u,v,n,p);const c=T[3-p].body;box(x0,v-1,9,3,c);box(x0+3,v-4,3,9,c);mid(s,x0+12+(wide(s,z)>>1),v,z,c)}
{const cell=(i,j)=>[i*402,j*362,i*402+398,j*362+358],put=(q,i,j)=>{const[xa,ya,xb,yb]=cell(i,j),p=19,x0=Math.round((xa+xb)/2-9*p),y0=Math.round((ya+yb)/2-9*p);board(q,x0,y0,p,p,{area:[xa,ya,xb,yb],quiet:true});return[x0,y0,p]};
 out.fill(T[2].body);put(h,0,0);w.forEach((q,k)=>{const[i,j]=[[1,0],[0,1],[1,1]][k],[x0,y0,p]=put(q.end,i,j),m=q.moves[0],u=x0+m%N*p,v=y0+(m/N|0)*p;circle(u,v,14,4,T[2].body);circle(u,v,15,1,T[2].rim)});
 lead(370,330,h.leads[0]);lead(430,330,w[0].leads.at(-1));lead(370,390,w[1].leads.at(-1));lead(430,390,w[2].leads.at(-1));save("3-back")}
/* the same in all of them: the count. A square is a point of land; the stone in the middle says who leads, and by how much, as Go writes it: B+5 */
{const q=D.late,g=[40,27,40,37],at=board(q,...g,{area:[0,0,W,H],quiet:true}),l=q.land[0];for(let i=0;i<P;i++){const c=l[i]>=64?1:l[i]<-64?2:0;if(c&&c!==q.g[i]){const[u,v]=at(i);box(u-6,v-6,13,13,T[c].rim);box(u-5,v-5,11,11,T[c].body)}}const p=q.leads[0]>0?1:2;stone(400,360,117,p);mid("+"+Math.round(Math.abs(q.leads[0])),400,360,8,T[3-p].body);save("count")}
/* the match: your game as Black, and your game as White. Under each, whom you play and how many stones are given */
{box(0,0,400,H,T[1].body);box(400,0,400,H,T[2].body);[[h,0,5,0],[D.late,1,3,0]].forEach(([q,s,level,given])=>{const X=s*400,p=21,x0=X+200-9*p;board(q,x0,10,p,p,{area:[X,0,X+400,398],quiet:true});const own=1+s,foe=2-s;
  for(let k=1;k<10;k++){const u=X+36+(k-1)*41,v=486;if(k<=6){stone(u,v,35,foe);mid(k,u,v,3,T[own].body)}else{circle(u,v,17,2,G(127));mid(k,u,v,3,G(127))}if(k===level)circle(u,v,24,4,T[foe].body)}
  [0,2,3,4,5,6,7,8,9].forEach((n,k)=>{const u=X+36+k*41,v=600;stone(u,v,35,1);mid(n,u,v,3,T[2].body);if(n===given)circle(u,v,24,4,T[foe].body)})});save("match")}
