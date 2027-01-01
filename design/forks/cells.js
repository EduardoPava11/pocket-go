/* WHAT STANDS ON THE SCREEN, as the chip keeps it: 21 x 19 places of one word each. The model that the circuits are held to: the words are made by the program src/Maze.hs, and drawn by src/Display.hs.
   The 19 columns in the middle are the 19 x 19 points, once as the board, once as the maze, once as the menu; the first and the last column are the strips beside them. One grid, one circuit.

     bits 19-18  the ground: 0 the land of this point, 1 Black leads, 2 nobody does, 3 White leads
     bits 17-16  what stands here: 0 nothing, 1 a black stone, 2 a white one, 3 a letter
     bits 15-14  0 it is there; 1 it is still to come, you can look through it; 2 the same, fainter
     bits 13-6   its number, 2 to 99, tens and ones; tens 10: a smaller stone without one, by its ones; tens 11: the newest stone. With nothing there, 1 a star point, 2 nobody has been here yet
     bits 5-4    your way is strong: the lines to the left and right, the lines up and down
     bits 3-0    a line goes to the left 8, to the right 4, up 2, down 1 */
"use strict";
const Cells=(()=>{
const F=typeof module!=="undefined"?require("./forks.js"):Forks,N=19,P=361,COLS=21;
const L=8,R=4,U=2,D=1,SEE=1,FAINT=2,TEXT=3,STAR=1,FOG=2,RING=176,SMALL=160,EVEN=2,ACROSS=2,ALONG=1;
/* a of c parts of b, to the nearest: the only sum of this kind that the chip knows */
const share=(a,b,c)=>Math.floor((a*b+(c>>1))/c);
const word=(ground,what,veil,value,strong,lines)=>ground<<18|what<<16|veil<<14|value<<6|strong<<4|lines,number=n=>(n/10|0)<<4|n%10,at=(col,row)=>row*COLS+col+1,clip=(v,a,b)=>v<a?a:v>b?b:v,known=v=>v!==F.UNKNOWN;
/* tenths of a point as a number on a stone. One point more or less means nothing: there is no number 1 */
const points=p=>{const n=Math.min(99,Math.floor((Math.abs(p)+5)/10));return n<2?0:number(n)},who=l=>!known(l)||!points(l)?EVEN:l>0?1:3;
/* the ruler on the right: the middle is an even game, up is Black's. The lines stand for 0, 3, 7, 12, 18, 25, 33, 42, 52 and 63 points */
const RULER=[14,49,94,149,214,289,374,469,574],ruler=l=>{const k=RULER.filter(t=>Math.abs(l)>=t).length;return l>0?9-k:9+k};

/* THE MAZE. A try is a row, from the empty board on the left to where it ended. Where tries part, there is a fork: the first one goes straight on, the others go down from it, and between them stands a wall.
   Yours is one straight row. A way has at least one column; else the columns are the time of the game. A try that your side has won leaves the maze on the right.
   Every try ends in a stone: whose it is says who leads there, its number by how much. These stones shine along the lines, as stones do on the board.
   A DOOR is the last board on a lost way where you still had a chance and it was your turn: one in four, or what you had when the game began. Behind it the way out can still lie */
function layout(g){const m=g.m,you=g.who.you,s=you===1?1:-1,paths=[],tries=[],path=(from,up)=>{const b=[from];let w;while((w=m.ways(b[b.length-1])).length===1)b.push(w[0]);const end=b[b.length-1];return{b,w,up,after:[],need:0,end,deep:m.get(end,F.DEEP),out:!w.length&&g.won(end)}};
  const todo=[path(0,null)];while(todo.length){const r=todo.pop();paths.push(r);r.after=r.w.map(k=>path(k,r));if(!r.after.length)tries.push(r);for(let k=r.after.length-1;k>=0;k--)todo.push(r.after[k])}
  const chance=b=>s*m.num(b,F.CHANCE),floor=known(m.num(0,F.LEAD))?Math.min(-64,chance(0)):-64,open=b=>known(m.num(b,F.LEAD))&&chance(b)>=floor,doors=new Set();
  for(let i=paths.length-1;i>=0;i--){const r=paths[i];let door=false;let hope=r.after.some(q=>q.hope);
    for(let k=r.b.length-1;k>=0;k--){const b=r.b[k],leaf=k===r.b.length-1&&!r.after.length,mine=g.next(b)===you;if(leaf)hope=open(b)||!known(m.num(b,F.LEAD));else if(mine&&open(b)&&!hope){doors.add(b);hope=door=true}}
    r.hope=hope;r.min=!r.after.length&&door&&r.up?2:1;if(!r.after.length)r.need=r.out?0:1;if(r.up)r.up.need=Math.max(r.up.need,r.need+r.min)}
  const n=tries.length,wide=Math.max(18,paths[0].need),long=Math.max(18,...tries.map(r=>r.deep)),rows=Math.max(N,n);
  tries.forEach((r,i)=>{r.y=n<2?9:n>N?i:share(i,18,n-1)});const mine=tries.find(r=>r.b.includes(m.line[m.end]));for(let q=mine;q;q=q.up)q.lit=true;
  for(let i=paths.length-1;i>=0;i--){const r=paths[i];if(r.after.length)r.y=r.lit?mine.y:r.after[0].y}
  const of=new Map();for(const r of paths){r.x=r.up?r.up.x1+1:0;r.x1=r.out?wide:clip(share(r.deep,wide,long),r.x+r.min-1,wide-r.need);const a=r.b.length-1,w=r.x1-r.x;r.b.forEach((b,i)=>of.set(b,[r,r.x+(a?share(i,w,a):0)]))}
  const at=b=>{const[r,x]=of.get(b);return!r.after.length&&x===r.x1&&x>r.x?x-1:x};                                            // the last place of a try is for its stone
  return{paths,tries,mine,of,wide,you,rows,doors,at,here:{x:of.get(m.here)[1],y:mine.y}}}
/* so many points more could be had on this board than any stone has brought that was tried */
const hidden=(g,b)=>{const m=g.m,s=g.next(b)===1?1:-1,best=m.num(b,F.BEST);let top=null;for(const k of m.ways(b)){const v=m.num(k,F.BEST);if(known(v))top=top===null?s*v:Math.max(top,s*v)}return top===null||!known(best)?0:Math.max(0,s*best-top)};

function maze(g,t=layout(g)){const m=g.m,c=new Uint32Array(COLS*N),land=new Int8Array(P),lines=new Uint8Array(P),stone=new Uint32Array(P),own=new Uint8Array(P),strong=new Uint8Array(P);
  const ox=clip(t.here.x-9,0,t.wide-18),oy=clip(t.here.y-9,0,t.rows-N),cell=(x,y,f)=>{x-=ox;y-=oy;if(x>=0&&x<N&&y>=0&&y<N)f(y*N+x)},chance=b=>known(m.num(b,F.LEAD))?m.num(b,F.CHANCE):0;
  for(const r of t.paths){const last=r.b.length-1,w=r.x1-r.x;for(let x=r.x;x<=r.x1;x++){const b=r.b[w?share(x-r.x,last,w):last];cell(x,r.y,i=>{own[i]=1;land[i]=chance(b);lines[i]|=L|(x<r.x1||r.out?R:0);if(r.lit&&x<t.here.x)strong[i]=ACROSS})}
    if(r.after.length){const ys=r.after.map(q=>q.y),a=Math.min(r.y,...ys),z=Math.max(r.y,...ys);for(let y=a;y<=z;y++)cell(r.x1,y,i=>{own[i]=1;land[i]=chance(r.end);if(y>a)lines[i]|=U;if(y<z)lines[i]|=D;if(ys.includes(y))lines[i]|=R})}
    for(const b of r.b)if(t.doors.has(b))cell(t.at(b),r.y,i=>{stone[i]=word(0,t.you,SEE,points(hidden(g,b)),0,0)});
    const l=m.num(r.end,F.LEAD);if(!r.after.length&&known(l))cell(r.x1,r.y,i=>{stone[i]=word(0,l>0?1:2,0,points(l),0,0)})}
  for(let i=0;i<P;i++)c[at(i%N,i/N|0)]=own[i]?stone[i]|strong[i]<<4|lines[i]:word(0,0,0,FOG,0,0);
  for(let y=0;y<N;y++){c[at(-1,y)]=word(EVEN,0,0,0,0,0);c[at(19,y)]=word(EVEN,0,0,0,0,0)}if(ox===0)c[at(-1,t.mine.y-oy)]=word(EVEN,0,0,0,t.here.x?ACROSS:0,L|R);
  if(ox===t.wide-18)for(const r of t.tries)if(r.out&&r.y>=oy&&r.y<oy+N)c[at(19,r.y-oy)]=word(EVEN,0,0,0,r===t.mine&&t.here.x===t.wide?ACROSS:0,L|R);
  return{c,land,you:t.here.x-ox+(t.here.y-oy)*N,t,ox,oy}}
/* the strip on the left: your own corridor, from the start on top to its end: where you are, where it forks, and the door. The ground says who was leading */
function corridor(g,t,c){const m=g.m,w=t.wide,to=x=>share(x,18,w),end=to(t.mine.x1),here=to(t.here.x);for(let y=0;y<N;y++)c[at(-1,y)]=word(EVEN,0,0,y<=end?0:FOG,y<here?ALONG:0,y<=end?(y?U:0)|(y<end?D:0):0);
  for(let k=0;k<=m.end;k++){const b=m.line[k],i=at(-1,to(t.of.get(b)[1])),l=m.num(b,F.LEAD);if(known(l))c[i]=c[i]&0x3ffff|who(l)<<18;if(m.ways(b).length>1)c[i]|=R;if(t.doors.has(b))c[i]|=word(0,t.you,SEE,points(hidden(g,b)),0,0)}
  return here}
/* the board, and beside it on the right two stones on the ruler: how the game stands if Black has the next move, and if White has it. The room between them is what this move is worth */
function board(g,ideas=null,t=layout(g)){const m=g.m,b=m.here,c=new Uint32Array(COLS*N),q=g.board(),next=g.next(),last=m.point(b),star=v=>v===3||v===9||v===15;
  for(let i=0;i<P;i++){const x=i%N,y=i/N|0,s=q.g[i];c[at(x,y)]=word(0,s,0,s?i===last?RING:0:star(x)&&star(y)?STAR:0,0,(x?L:0)|(x<18?R:0)|(y?U:0)|(y<18?D:0))}
  const put=(p,v)=>{if(p<P)c[at(p%N,p/N|0)]=c[at(p%N,p/N|0)]&63|word(0,next,SEE,v,0,0)};if(ideas)ideas.forEach((p,k)=>put(p,SMALL+k));
  for(const k of m.ways(b))if(!ideas||ideas.includes(m.point(k)))put(m.point(k),known(m.num(k,F.BEST))&&known(m.num(b,F.BEST))?points(Math.max(0,m.gave(k,m.num(b,F.BEST)))):0);
  if(last===F.PASS&&!g.over())[[8,25],[9,10],[10,28],[11,28]].forEach(([x,l])=>{const i=at(x,9);c[i]=c[i]&63|word(0,TEXT,SEE,l,0,0)});                 // somebody has passed: no stone says so
  for(let y=0;y<N;y++)c[at(19,y)]=word(y<9?1:y>9?3:2,0,0,0,0,(y?U:0)|(y<18?D:0)|(y===9?L|R:0));let a=b;while(a&&!known(m.num(a,F.LEAD)))a=m.get(a,F.UP);const one=m.num(a,F.LEAD),two=m.num(a,F.OTHER);
  const mark=(col,l,see,avoid)=>{let y=ruler(l);if(y===avoid)y=col===1?y?y-1:1:y<18?y+1:17;c[at(19,y)]|=word(0,col,see,points(l),0,0);return y};if(known(one)){if(g.over()&&a===b)mark(one>0?1:2,one,0,-1);else{const y=mark(next,one,SEE,-1);if(known(two)&&a===b)mark(3-next,two,FAINT,y)}}
  const when=corridor(g,t,c);return{c,when,t,next}}
/* the menu, one letter to a point. q: which page, and what is picked for a new game; w: how it is now */
const code=c=>c>="0"&&c<="9"?c.charCodeAt(0)-48:c.charCodeAt(0)-55;
function menu(q,w,boards,tries){const c=new Uint32Array(COLS*N).fill(word(EVEN,0,0,0,0,0)),say=(x,y,s,see=0)=>[...s].forEach((l,i)=>{if(l!==" ")c[at(x+i,y)]=word(EVEN,TEXT,see,code(l),0,0)});
  if(q.page===1){say(1,3,"CONTINUE");say(1,6,w.you===1?"PLAY WHITE":"PLAY BLACK");say(1,9,"PASS");say(1,12,"NEW GAME");say(1,16,boards+" BOARDS",SEE);say(1,17,tries+(tries===1?" TRY":" TRIES"),SEE)}
  else{say(1,3,"YOU");say(1,6,"LEVEL");say(1,9,"HANDICAP");say(1,12,"START");say(1,16,"THE OLD GAME GOES",SEE);for(const s of[1,2])c[at(9+s,3)]=word(EVEN,s,q.you===s?0:SEE,0,0,0);
    for(let l=1;l<10;l++)c[at(9+l,6)]=l<=w.open?word(EVEN,3-q.you,q.level===l?0:SEE,l,0,0):word(EVEN,0,0,STAR,0,0);[0,2,3,4,5,6,7,8,9].forEach((n,i)=>c[at(10+i,9)]=word(EVEN,1,q.given===n?0:SEE,n,0,0))}
  return{c}}
return{share,menu,COLS,N,L,R,U,D,SEE,FAINT,TEXT,STAR,FOG,RING,SMALL,EVEN,layout,maze,board,hidden,points,ruler,word,at}
})();
if(typeof module!=="undefined")module.exports=Cells;
