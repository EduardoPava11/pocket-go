/* One game with all its branches: the rules, and what the screen has to know. Everything it knows about the tree it reads out of the memory ("Forks"). */
"use strict";
const Game=(()=>{
const F=typeof module!=="undefined"?require("./forks.js"):Forks,N=19,P=361;
const beside=Array.from({length:P},(_,i)=>{const x=i%N,y=i/N|0;return[x>0&&i-1,x<18&&i+1,y>0&&i-N,y<18&&i+N].filter(v=>v!==false)});
function group(g,i){const s=[i],seen=new Set(s);let free=0;const air=new Set();for(let k=0;k<s.length;k++)for(const j of beside[s[k]])if(!g[j])air.add(j);else if(g[j]===g[i]&&!seen.has(j)){seen.add(j);s.push(j)}free=air.size;return{s,free}}
/* the board after a move, or null if the rules do not allow it */
function put(b,c,m){if(m===F.PASS)return{g:b.g,ko:-1};if(b.g[m]||m===b.ko)return null;const g=b.g.slice(),gone=[];g[m]=c;for(const j of beside[m])if(g[j]===3-c){const q=group(g,j);if(!q.free){q.s.forEach(k=>g[k]=0);gone.push(...q.s)}}
  const own=group(g,m);return own.free?{g,ko:gone.length===1&&own.s.length===1&&own.free===1?gone[0]:-1}:null}
/* the stones given to Black at the start, on the points of KataGo's own fixed_handicap: the corners, the middles of the sides, the centre */
const given=n=>{const c=[[15,3],[3,15],[3,3],[15,15]],s=[[3,9],[15,9],[9,3],[9,15]],g=new Uint8Array(P);for(const[x,y]of n<2?[]:n<5?c.slice(0,n):[...c,...s.slice(0,(n-4>>1)*2),...(n&1?[[9,9]]:[])])g[y*N+x]=1;return g};
class Play{
  /* who: the side you sit on, Black (1) or White (2), the computer's level, how many stones are given to Black, and the highest level that is open */
  constructor(pages,who={},words){this.who={you:1,level:1,given:0,open:1,...who};this.m=new F.Memory(pages,words);if(this.who.given)this.m.fresh(2);this.boards=[{g:given(this.who.given),ko:-1}]}
  board(b=this.m.here){const w=this.m.words,way=[];let k=b;while(!this.boards[k]){way.push(k);k=w[k*F.PAGE+F.UP]}while(way.length){k=way.pop();const v=w[k*F.PAGE];this.boards[k]=put(this.boards[w[k*F.PAGE+F.UP]],v&F.WHITE?2:1,v&511)}return this.boards[b]}
  next(b=this.m.here){return this.m.words[b*F.PAGE]&F.WHITE?1:2}
  allowed(m){return m===F.PASS||!!put(this.board(),this.next(),m)}
  over(b=this.m.here){const w=this.m.words,u=w[b*F.PAGE+F.UP];return b>0&&u>0&&(w[b*F.PAGE]&511)===F.PASS&&(w[u*F.PAGE]&511)===F.PASS}
  /* THE TWO SEATS. You sit on one side, the computer on the other, and you may change places on any board. No stone moves; only from now on it plays the side that you have left.
     The stones know whose hand laid them. So the computer always gives an answer of its own, also where you sat in its place before */
  get yours(){return this.next()===this.who.you}
  play(m,hand=this.yours?F.YOURS:F.ITS){return this.allowed(m)?this.m.play(m,hand):0}
  change(){this.who.you=3-this.who.you}
  /* is it the computer's turn to play? Where nobody has gone on; or, asked, that is after a stone of yours or a change of places, anywhere */
  due(asked){return!this.yours&&!this.over()&&(!!asked||!this.m.get(this.m.here,F.ON))}
  /* the answer that it has given here before, if there is one: it stays with it */
  answer(b=this.m.here){const m=this.m,on=m.get(b,F.ON);return on&&m.hands(on)&F.ITS?on:m.ways(b).filter(w=>m.hands(w)&F.ITS).pop()??0}
  /* was every stone of your side laid by you, and every other one by the computer? */
  alone(b=this.m.here){for(;b;b=this.m.get(b,F.UP))if(!(this.m.hands(b)&(this.m.by(b)===this.who.you?F.YOURS:F.ITS)))return false;return true}
  /* the game is over on this board, and the side you sit on has won: a way out of the maze. If you have found it alone and without given stones, it opens the next level */
  won(b=this.m.here){const l=this.m.words[b*F.PAGE+F.LEAD]<<16>>16;return this.over(b)&&l!==F.UNKNOWN&&(this.who.you===1?l>0:l<0)}
  opens(){const w=this.who;if(this.won()&&!w.given&&this.alone())w.open=Math.max(w.open,Math.min(9,w.level+1))}
  /* everything beside the board, read from the memory: once along the line, once round the branches of this board */
  scene(){const m=this.m,b=m.here,known=v=>v===F.UNKNOWN?null:v,next=3-m.by(b),lead=known(m.num(b,F.LEAD)),other=known(m.num(b,F.OTHER)),best=known(m.num(b,F.BEST)),list=[];
    let before=m.num(0,F.BEST);for(let k=1;k<=m.end;k++){const a=m.line[k],p=m.gave(a,before);if(p>=20)list.push({b:a,k:k-1,c:m.by(a),p,was:before,ahead:k>m.at});before=m.num(a,F.BEST)}
    const places=list.sort((a,b)=>b.p-a.p||a.k-b.k).slice(0,N).sort((a,b)=>a.k-b.k);for(const e of places)e.others=m.get(e.b,F.BESIDE)===e.b?[]:m.ways(m.line[e.k]).filter(w=>w!==e.b).map(w=>known(m.num(w,F.BEST))).filter(v=>v!==null).sort((a,b)=>e.c===1?b-a:a-b);
    const seen=(()=>{let k=b;while(k&&!m.has(k))k=m.get(k,F.UP);return k})(),read=m.has(seen),both=m.has(seen,F.BOTH),own=read?m.land(seen):new Int8Array(P),then=both?m.land(seen,F.THEN):own,ways=m.ways(b).map(w=>({b:w,at:m.point(w),c:next,p:Math.max(0,m.gave(w,m.num(b,F.BEST))),lead:known(m.num(w,F.BEST))})),v=m.point(b);
    return{places,q:{you:this.who.you,key:[b,seen,read,both].join(),g:this.board().g,own,then,last:v<P?v:-1,next,black:next===1?lead:other,white:next===1?other:lead,lead:best,ways}}}
  /* THE BRANCHING: the board as a maze. From left to right runs the time of the game, and every row is one try, from the empty board to its end. While tries are still the same game, all lines join their rows;
     where they part, the lines between them are missing. A path is a stretch of boards without a fork; the stone that begins it stands at its first point.
       wide   so many columns: 18 and the first, or more if somebody forked more often than that on one way
       tries  the ends, in the order of the branches: a branch lies under the one that was tried before it. If there are fewer than 19, each gets several rows
       out    a try that the side you sit on has won runs out at the right edge. Every other one is a dead end and stops before it: at least one column stays between
       cells  every point that belongs to a path: its board, and Black's chance on it */
  maze(){const m=this.m,known=v=>v===F.UNKNOWN?null:v,lit=new Set(m.line.slice(0,m.at+1)),tries=[],paths=[];
    const path=(from,up)=>{const b=[from];let w;while((w=m.ways(b[b.length-1])).length===1)b.push(w[0]);return{from,b,w,up,after:[],need:0,deep:m.get(b[b.length-1],F.DEEP),end:b[b.length-1],out:!w.length&&this.won(b[b.length-1]),c:from?m.by(from):0,p:from?Math.max(0,m.gave(from)):0,lit:lit.has(from)}};
    const todo=[path(0,null)];while(todo.length){const r=todo.pop();paths.push(r);r.after=r.w.map(k=>path(k,r));if(!r.after.length)tries.push(r);for(let k=r.after.length-1;k>=0;k--)todo.push(r.after[k])}
    for(let i=paths.length-1;i>=0;i--){const r=paths[i];if(!r.after.length)r.need=r.out?0:1;if(r.up)r.up.need=Math.max(r.up.need,r.need+1)}
    const wide=Math.max(N-1,paths[0].need),long=Math.max(N-1,...paths.map(r=>r.deep)),n=tries.length,rows=Math.max(N,n),edge=i=>n>N?i:Math.round(N*i/n);
    tries.forEach((r,i)=>{r.y0=edge(i);r.y1=edge(i+1)-1;r.y=r.y0+(r.y1-r.y0>>1)});for(let i=paths.length-1;i>=0;i--){const r=paths[i];if(r.after.length){r.y0=r.after[0].y0;r.y1=r.after[r.after.length-1].y1}}
    const mine=tries.find(r=>r.b.includes(m.line[m.end]));                                 // the try you are in: the line goes on along the branches taken last
    for(const r of paths){r.x=r.up?r.up.x1+1:0;r.x1=r.out?wide:Math.max(r.x,Math.min(Math.round(wide*r.deep/long),wide-r.need));if(r.after.length)r.y=r.y0<=mine.y&&mine.y<=r.y1?mine.y:r.y0+(r.y1-r.y0>>1)}      // yours is one straight row
    const of=new Map();for(const r of paths)r.b.forEach((b,i)=>of.set(b,[r,r.x+(r.b.length<2?0:Math.round(i/(r.b.length-1)*(r.x1-r.x)))]));
    const at=(r,x)=>r.b[r.x1===r.x?r.b.length-1:Math.round((x-r.x)/(r.x1-r.x)*(r.b.length-1))],cells=[];
    for(const r of tries)for(let y=r.y0;y<=r.y1;y++)for(let q=r;q;q=q.up)for(let x=q.x;x<=q.x1;x++){const b=at(q,x);cells.push({x,y,r:q,b,o:known(m.num(b,F.LEAD))===null?null:m.num(b,F.CHANCE),end:q===r&&x===q.x1})}
    const dear=new Map();for(let k=1;k<=m.end;k++){const b=m.line[k],p=m.gave(b),[,x]=of.get(b);if(p>=20&&(!dear.has(x)||dear.get(x).p<p))dear.set(x,{x,y:mine.y,p,c:m.by(b),b,lit:k<=m.at})}      // and on your row the five moves that gave away most
    const five=[...dear.values()].sort((a,b)=>b.p-a.p||a.x-b.x).slice(0,5),taken=new Set(five.map(e=>e.x));
    return{paths,tries,cells,rows,wide:wide+1,mine,here:{x:of.get(m.here)[1],y:mine.y,c:this.who.you},of,at,stones:[...paths.filter(r=>r.up&&!(r.y===mine.y&&taken.has(r.x))).map(r=>({x:r.x,y:r.y,c:r.c,p:r.p,lit:r.lit,b:r.from})),...five],
      ends:tries.map(r=>({y0:r.y0,y1:r.y1,lead:known(m.num(r.end,F.LEAD)),over:this.over(r.end),out:r.out}))}}
  /* the pad in the branching: one point left or right along your row, or up and down to the next try, at the same time if it has got that far */
  walk(dx,dy){const m=this.m,t=this.maze();if(dx)for(let x=t.here.x+dx;x>=0&&x<=t.mine.x1;x+=dx){let q=t.mine;while(q.x>x)q=q.up;const b=t.at(q,x);if(b!==m.here)return this.stand(t.mine,b)}
    else{const r=t.tries[t.tries.indexOf(t.mine)+dy];if(r)this.to(t,r,t.here.x)}}
  to(t,r,x){let q=r;while(q.x>x)q=q.up;const old=t.of.get(this.m.here);this.stand(r,old[0]===q?this.m.here:t.at(q,Math.min(x,q.x1)))}
  stand(r,b){const m=this.m;m.goto(r.end);m.step(m.get(b,F.DEEP))}                         // on board b, and the line goes on to the end of try r
}
return{Play,put,beside}
})();
if(typeof module!=="undefined")module.exports=Game;
