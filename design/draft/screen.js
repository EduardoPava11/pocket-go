/* The whole screen, 800 x 720 pixels, as one plain function: a scene goes in, the colours come out. No blur, no picture files, only what a circuit can say pixel by pixel.
   Go has lines and stones, so there is nothing else here.
     A line is where you can go: 19 x 19 of them for the place, and one more beside the board for the game in time.
     A stone has three states: thought of, a dot; in the hand, a ring; played, full. A full stone lies on the board you see, a small one on a way that goes on from it.
     Black and white are the two players. The colours are the land: what they own, and what their stones have influence over. */
"use strict";
const Screen=(()=>{
const W=800,H=720,N=19,P=361,EDGE=714,MID=757,Q=37;                                     // the strip begins at EDGE; MID is its middle; Q: from line to line, on the board and beside it
const out=new Uint32Array(W*H);
const rgb=(r,g,b)=>(255<<24|b<<16|g<<8|r)>>>0,clip=v=>v<0?0:v>255?255:v;
const space=(o,f)=>rgb(clip(127-o-f),clip(127-(o>>1)+f),clip(128+o));                   // the three sums of the colour space
const grey=v=>rgb(v,v,v),OPEN=grey(127),LINE=grey(63);
const TONE=[null,{rim:grey(127),body:grey(14),light:grey(84)},{rim:grey(128),body:grey(241),light:grey(171)}];
const OWN=[0,space(100,0),space(-101,0)],LATER=[0,space(40,0),space(-41,0)];              // a player's part of the strip; and of what lies ahead

/* ---------------------------------------------------------------- the land: two fields between the points, as src/Field.hs works them out */
const CURVE=Array.from({length:Q},(_,k)=>{const f=k/Q,e=[(1-f)**3,3*f**3-6*f*f+4,3*f+3*f*f-3*f**3+1,f**3].map(x=>x*255/6),l=e.map(Math.floor),r=e.map((x,i)=>x-l[i]),n=255-l.reduce((a,b)=>a+b);return l.map((x,i)=>x+(r.filter((q,j)=>q>r[i]||(q===r[i]&&j<i)).length<n?1:0))});
const PLACE=Array.from({length:W},(_,p)=>{const v=Math.min(702,Math.max(0,p-8)),c=v/Q|0,i=v%Q,[b,k]=i>=18?[c,i-18]:[c-1,i+19];return{who:[0,1,2,3].map(j=>Math.min(18,Math.max(0,b-1+j))),w:CURVE[k]}});
const SWING=Array.from({length:64},(_,i)=>Math.round(127*Math.sin((i+.5)*Math.PI/128)));
const part=(v,f)=>v===0?0:v<0?-Math.max(1,f(-v)):Math.max(1,f(v)),stretch=l=>l*16+(l>>3&15),back=(f,s)=>(s+127+(f&&s<0?1:0))>>8;
function influence(g){                                                                    // walk at random along the lines: whose stone is met first?
  let u=new Int32Array(P);for(let i=0;i<P;i++)u[i]=g[i]===1?16384:g[i]===2?-16384:0;
  for(let n=0;n<81;n++){const t=new Int32Array(P);for(let y=0,i=0;y<N;y++)for(let x=0;x<N;x++,i++){if(g[i]===1||g[i]===2){t[i]=u[i];continue}const s=u[y?i-N:i]+u[y<18?i+N:i]+u[x?i-1:i]+u[x<18?i+1:i];t[i]=(s<0?s+3:s)>>2}u=t}
  return u.map(p=>{const m=Math.abs(p),w=Math.min(255,m>>6);return back(true,Math.sign(p)*Math.min(2047,m>>3)*(w-(w>>4)))})}
class Land{
  constructor(){this.u=[new Int32Array(P),new Int32Array(P)];this.v=[new Int32Array(P),new Int32Array(P)];this.a=new Int32Array(P);this.b=new Int32Array(P);this.news=[this.a,this.b];this.age=127;this.phase=0;this.from=180;this.shines=new Int32Array(P);this.pix=new Uint32Array(W*H)}
  board(g){this.shines=influence(g)}
  hear(first,second,from){this.news=[first,second];this.from=from>=0?from:180;this.age=0;this.phase=0}         // the owners as if the one were next, and as if the other were
  beat(){                                                                                 // once a picture: every point is drawn to its goal as by a spring; news runs out from the newest stone
    this.age=Math.min(127,this.age+1);this.phase=this.phase+1&255;const fy=this.from/N|0,fx=this.from%N,q=this.phase&127,s=128+SWING[q>63?127-q:q],w=this.phase>127?255-s:s;let moves=false;
    for(let i=0;i<P;i++){
      if(this.age<64){const dy=(i/N|0)-fy,dx=i%N-fx;if(3*(dy*dy+dx*dx)<=this.age*this.age){this.a[i]=this.news[0][i];this.b[i]=this.news[1][i]}}
      const goal=[back(false,stretch(this.a[i])*w+stretch(this.b[i])*(255-w)),this.shines[i]];
      for(let k=0;k<2;k++){const u=this.u[k],v=this.v[k],d=goal[k]-u[i];if(!d&&!v[i])continue;moves=true;v[i]=Math.max(-511,Math.min(511,v[i]+part(d,x=>x>>5)-part(v[i],x=>x*5>>5)));u[i]+=v[i]}}
    return moves}
  settle(n=200){for(let i=0;i<n;i++)this.beat()}
  paint(){
    const O=new Int32Array(N),F=new Int32Array(N),[uo,uf]=this.u,pix=this.pix;
    for(let y=0;y<H;y++){const{who,w}=PLACE[y];
      for(let c=0;c<N;c++){let o=0,f=0;for(let j=0;j<4;j++){const i=who[j]*N+c,a=Math.max(-2048,Math.min(2047,uo[i])),b=Math.max(-2047,Math.min(2047,uf[i]));o+=(a>>2)*w[j];f+=((b<0?b+3:b)>>2)*w[j]}O[c]=back(false,o);F[c]=back(true,f)}
      for(let x=0,p=y*W;x<EDGE;x++,p++){const q=PLACE[x],a=q.who,v=q.w,o=O[a[0]]*v[0]+O[a[1]]*v[1]+O[a[2]]*v[2]+O[a[3]]*v[3],f=F[a[0]]*v[0]+F[a[1]]*v[1]+F[a[2]]*v[2]+F[a[3]]*v[3];pix[p]=space(o+127>>10,f+(f<0?512:511)>>10)}}
    return pix}}

/* ---------------------------------------------------------------- lines and stones */
const dot=(x,y,c)=>{if(x>=0&&x<W&&y>=0&&y<H)out[y*W+x]=c};
const box=(x,y,w,h,c)=>{for(let j=Math.max(0,y);j<Math.min(H,y+h);j++)out.fill(c,j*W+Math.max(0,x),j*W+Math.min(W,x+w))};
const deep=(x,y)=>{const p=y*W+x;out[p]=(out[p]>>>1&0x7f7f7f|0xff000000)>>>0};              // a line of the board is the land itself, half as light
const FORM={};const form=n=>{if(FORM[n])return FORM[n];const m=n>>1,f=new Uint8Array(n*n),inn=(r,x,y)=>4*(x*x+y*y)<=r*r,s=Math.max(1,Math.round(n/12));for(let j=0;j<n;j++)for(let i=0;i<n;i++){const x=i-m,y=j-m;f[j*n+i]=!inn(n-1,x,y)?0:!inn(n-4,x,y)?1:inn(n-9,x,y)&&!inn(n-6,x-s,y-s)?3:2}return FORM[n]=f};
function stone(u,v,n,c){const f=form(n),m=n>>1,t=TONE[c];for(let j=0;j<n;j++)for(let i=0;i<n;i++){const k=c===1?f[j*n+i]:f[(n-1-j)*n+n-1-i];if(k)dot(u-m+i,v-m+j,k===1?t.rim:k===2?t.body:t.light)}}
const round=(u,v,r,f)=>{for(let j=-r;j<=r;j++)for(let i=-r;i<=r;i++){const d=i*i+j*j;if(d<=r*r+r){const c=f(d,i,j);if(c)dot(u+i,v+j,c)}}};
/* the stone in the hand: only its edge, so the land shows through. Grey: here it cannot be played */
const ring=(u,v,r,c,w=4)=>{const t=c?TONE[c]:{rim:LINE,body:OPEN},a=(r-1)*(r-1)+r-1,b=(r-1-w)*(r-1-w)+r-1-w,z=(r-2-w)*(r-2-w)+r-2-w;round(u,v,r,d=>d>a?t.rim:d>b?t.body:d>z?t.rim:0)};
/* a stone thought of: the left half says how much Black would like it, the right half how much White would. If only one of them does, it is a whole dot */
const RAD=[0,3,5,7,9,11,13],wish=(u,v,b,w)=>{const l=RAD[b],r=RAD[w];round(u,v,Math.max(l,r)+1,(d,i)=>{const c=!l?2:!r?1:i<0?1:2,q=c===1?l:r;return d<=q*q+q?TONE[c].body:d<=(q+1)*(q+1)+q+1?TONE[c].rim:0})};
const newest=(u,v,c,n)=>{for(let j=-n;j<=n;j++)for(let i=-n;i<=n;i++)if(Math.abs(i)+Math.abs(j)<=n+1)dot(u+i,v+j,TONE[3-c].body)};
const FONT={"+":".......#....#..#####..#....#.......","0":".###.#...##..###.#.###..##...#.###.","1":"..#...##....#....#....#....#...###.","2":".###.#...#....#...#...#...#...#####","3":"#####...#...#.....#.....##...#.###.","4":"...#...##..#.#.#..#.#####...#....#.","5":"######....####.....#....##...#.###.","6":"..##..#...#....####.#...##...#.###.","7":"#####....#...#...#...#....#....#...","8":".###.#...##...#.###.#...##...#.###.","9":".###.#...##...#.####....#...#..##..",A:".###.#...##...#######...##...##...#",B:"####.#...##...#####.#...##...#####.",C:".###.#...##....#....#....#...#.###.",D:"###..#..#.#...##...##...##..#.###..",E:"######....#....####.#....#....#####",F:"######....#....####.#....#....#....",G:".###.#...##....#.####...##...#.####",H:"#...##...##...#######...##...##...#",I:".###...#....#....#....#....#...###.",K:"#...##..#.#.#..##...#.#..#..#.#...#",L:"#....#....#....#....#....#....#####",M:"#...###.###.#.##...##...##...##...#",N:"#...###..##.#.##..###...##...##...#",O:".###.#...##...##...##...##...#.###.",P:"####.#...##...#####.#....#....#....",R:"####.#...##...#####.#.#..#..#.#...#",S:".#####....#.....###.....#....#####.",T:"#####..#....#....#....#....#....#..",U:"#...##...##...##...##...##...#.###.",V:"#...##...##...##...#.#.#..#.#...#..",W:"#...##...##...##.#.##.#.##.#.#.#.#.",Y:"#...##...##...#.#.#...#....#....#.."};
const wide=(s,z)=>[...s].reduce((a,ch)=>a+(ch==="."?2:ch===" "?4:6)*z,0)-z;
const text=(s,x,y,z,c)=>{for(const ch of s){if(ch==="."){box(x,y+6*z,z,z,c);x+=2*z;continue}const f=FONT[ch];if(f)for(let i=0;i<35;i++)if(f[i]==="#")box(x+i%5*z,y+(i/5|0)*z,z,z,c);x+=(ch===" "?4:6)*z}};
const mid=(s,u,v,z,c)=>text(s,u-(wide(s,z)>>1),v-(7*z>>1),z,c);

/* ---------------------------------------------------------------- the board */
const at=i=>[26+i%N*Q,26+(i/N|0)*Q];
function lines(){
  for(let k=0;k<N;k++)for(let p=0;p<=666;p++){deep(26+p,26+k*Q);if(p%Q)deep(26+k*Q,26+p)}
  for(const t of[0,666])for(const d of[-1,1])for(let p=-1;p<=667;p++){deep(26+p,26+t+d);if(p%666!==-1&&p%666!==1&&p%Q&&p>1&&p<665)deep(26+t+d,26+p)}
  for(const a of[3,9,15])for(const b of[3,9,15])for(let j=-4;j<5;j++)for(let i=-4;i<5;i++)if(i&&j&&Math.abs(i)+Math.abs(j)<=5)deep(26+a*Q+i,26+b*Q+j)}
function board(s){
  for(let i=0;i<P;i++)if(s.g[i])stone(...at(i),Q,s.g[i]);
  if(s.last>=0&&s.g[s.last])newest(...at(s.last),s.g[s.last],6);
  if(s.wish)for(let i=0;i<P;i++)if(!s.g[i]&&(s.wish.b[i]||s.wish.w[i])&&!s.ways.some(w=>w.at===i))wish(...at(i),s.wish.b[i],s.wish.w[i]);
  for(const w of s.ways)stone(...at(w.at),23,w.c);                                         // a way that goes on from here: the stone lies there, but not on this board
  if(s.count)for(let i=0;i<P;i++){const o=s.count.land[i];if(o&&o!==s.g[i]){const[u,v]=at(i);box(u-6,v-6,13,13,TONE[o].rim);box(u-5,v-5,11,11,TONE[o].body)}}
  if(s.hand&&s.hand.at>=0)ring(...at(s.hand.at),18,s.hand.c)}

/* ---------------------------------------------------------------- beside the board: the two players, and between them the game in time, one stone a move.
   You sit below, and now is near you; what is long ago is far away and small, up to the first stone. Every stone of the line is a place where you can play another one:
   at a black one you would play Black, at a white one White. Blue and amber behind it: how the game stood, the further to the right the better for Black.
   What is open now is grey: from where the game stands if the one moves next to where it stands if the other does. The next stone falls somewhere in there. */
const TOP=45,BOTTOM=674,SKY=82,GROUND=637;                                               // the line of time runs from SKY down to GROUND
const HIGH=d=>d<3?Q:Math.max(1,Math.round(Q*.88**(d-2))),FAR=[0];for(let d=1;d<600;d++)FAR.push(FAR[d-1]+HIGH(d));      // how high a move is that lies d moves away, and how far it is from now
const shift=l=>Math.sign(l)*Math.round(40*Math.abs(l)/(Math.abs(l)+10)),inside=(x,r)=>Math.max(EDGE+1+r,Math.min(W-1-r,x));
const spot=n=>GROUND-19-Math.min(259,FAR[Math.min(n,599)]);                              // where now stands, with n moves after it: at the bottom, or as far up as they need, but never above the middle
function player(v,c,says,on){stone(MID,v,61,c);if(says)mid(says,MID,v,wide(says,4)<=46?4:3,TONE[3-c].body);if(on){ring(MID,v,36,on,3)}}
function strip(s){
  box(EDGE,0,W-EDGE,H,OPEN);
  const bowl=s.hand&&s.hand.at===-1?s.hand.c:0;
  player(TOP,3-s.you,s.says[3-s.you],bowl===3-s.you?bowl:0);player(BOTTOM,s.you,s.says[s.you],bowl===s.you?bowl:0);
  if(s.count)return tally(s);
  const n=s.line.length,v0=s.now??spot(n-s.here),rows=[],lead=s.leads?s.leads[0]:s.here?s.line[s.here-1].lead:0;
  for(let d=0;d<=s.here;d++){const h=HIGH(d),v=v0-FAR[d]+(d?(Q>>1)-(h>>1):0),y=v-(h>>1);if(y+h<=SKY)break;rows.push([s.here-d,v,y,h])}
  for(let d=1;s.here+d<n;d++){const h=HIGH(d),y=v0+19+FAR[d-1],v=y+(h>>1);if(y>=GROUND)break;rows.push([s.here+d,v,y,h])}
  for(const[k,v,y,h]of rows){                                                            // first the balance
    const m=s.line[k],past=k<s.here,t=past?OWN:LATER,a=Math.max(SKY,y),z=Math.min(GROUND,y+h)-a;if(z<=0)continue;
    let x=MID+shift(m?m.lead:lead);
    if(k===s.here){if(!s.leads){box(EDGE,a,W-EDGE,z,OPEN);continue}const p=MID+shift(s.leads[0]),q=MID+shift(s.leads[1]),l=Math.min(p,q),r=Math.max(p,q);box(EDGE,a,l-EDGE,z,OWN[1]);box(r,a,W-r,z,OWN[2]);box(l,a,r-l,z,OPEN);continue}
    box(EDGE,a,x-EDGE,z,t[1]);box(x,a,W-x,z,t[2])}
  for(const[k,v,y,h]of rows.reverse()){                                                  // then the stones, the far ones first
    const m=s.line[k];if(!m&&k!==s.here)continue;if(y<SKY||y+h>GROUND)continue;const past=k<s.here,size=past?h>8?h-6:h>3?3:0:h>8?Math.max(5,(h*5>>3)-4):h>3?3:0,q=size|1;
    if(k===s.here)continue;
    if(m.fork&1)h>8?stone(EDGE+2+(Math.max(7,h>>1)>>1),v,Math.max(7,h>>1)|1,m.c):box(EDGE,v-1,9,3,TONE[m.c].body);                                     // another way was tried here. On the left: it was better for White; on the right: for Black
    if(m.fork&2)h>8?stone(W-3-(Math.max(7,h>>1)>>1),v,Math.max(7,h>>1)|1,m.c):box(W-9,v-1,9,3,TONE[m.c].body);
    if(!size)continue;const x=inside(MID+shift(m.lead),q>>1);
    if(m.pass){if(h>20)mid("PASS",MID,v,3,TONE[m.c].body);continue}
    stone(x,v,q,m.c);if(k===s.here-1)newest(x,v,m.c,5)}
  const at0=v0;for(const w of s.ways)if(!w.on)stone(inside(MID+shift(w.lead??lead),9),at0,19,w.c);
  const w=s.ways.find(w=>w.on);if(w)stone(inside(MID+shift(w.lead??lead),15),at0,19,w.c);
  if(s.next&&!(s.next.busy&&s.tick&16))ring(inside(MID+shift(w?w.lead??lead:lead),15),at0,15,s.next.c,3)}
/* the count: what each of them has. A square is a point of land, a small stone a stone taken */
function tally(s){
  const half=(from,c,step)=>{const q=s.count[c];box(EDGE,step>0?82:378,W-EDGE,step>0?259:259,OWN[c]);let v=from;
    const row=(icon,t)=>{icon(EDGE+17,v);text(t,EDGE+32,v-10,3,TONE[c].body);v+=step*44};
    row((u,z)=>{box(u-6,z-6,13,13,TONE[c].rim);box(u-5,z-5,11,11,TONE[c].body)},String(q.land));row((u,z)=>stone(u,z,19,3-c),String(q.taken));if(c===2)row(()=>0,s.count.komi)};
  half(118,3-s.you,1);half(602,s.you,-1)}

/* ---------------------------------------------------------------- everything together */
function draw(s,land){out.set(land.pix);lines();board(s);strip(s);if(s.plate)plate(s);return out}
/* setting the table: what A will do, in words, on a plate in the middle of the board */
function plate(s){const p=s.plate,h=74+p.lines.length*34,y=360-(h>>1);box(118,y,484,h,TONE[1].body);box(121,y+3,478,h-6,TONE[2].body);mid(p.title,360,y+34,4,TONE[1].body);p.lines.forEach((l,i)=>mid(l,360,y+72+i*34,3,TONE[1].body))}
return{W,H,N,P,out,Land,draw,influence,space,shift,spot,TONE,wide,FONT}})();
if(typeof module!=="undefined")module.exports=Screen;
