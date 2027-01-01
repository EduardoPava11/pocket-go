/* THE WHOLE GAME BEHIND THE POCKET'S BUTTONS, with the network's answers from outside. It is what the program in the chip (src/Maze.hs) is held to: after the same buttons and the same answers, both must show
   the same 399 places, the same land, the same corners, and hold the same maze, word for word (tools/maze.mjs).

   ONE RULE FOR EACH BUTTON. The pad moves the corners. A: yes, here. B: back; held, bigger steps. X: the other view. Y: a hint. L and R: back and on in time. Select: the menu. Start: the other seat.
     on the board   pad: the corners, six points with B held; with Y held, through the five moves the computer likes.  A: a stone, or along a way that is there.  B: to the newest stone
                    L: a move back.  R: a move on, and along the way under the corners.  With B held: to the last fork or door, to the next one.  Y held: what the computer would play here
     in the maze    pad: left and right along your way, up and down to the next try.  A or X: to the board of the place where you stand.  B: back to where you came from.  L and R: one move.  Y: the next door */
"use strict";
const Pocket=(()=>{
const node=typeof module!=="undefined",F=node?require("./forks.js"):Forks,G=node?require("./game.js"):Game,C=node?require("./cells.js"):Cells,N=19,P=361,LAST=510;
const KEYS={up:1,down:2,left:4,right:8,a:16,b:32,x:64,y:128,l:256,r:512,select:16384,start:32768},GIVEN=[0,2,3,4,5,6,7,8,9],clip=(v,a,b)=>v<a?a:v>b?b:v;
/* from a number of the network to a level, 127 surely to -128 surely not: 256 is three to one */
const SURE=Array.from({length:256},(_,i)=>Math.round(127*Math.tanh((8*i+4)*Math.atanh(.5)/256))),surely=v=>{const a=v<0?~v:v,s=SURE[a>2047?255:a>>3];return v<0?~s:s};
class Pocket_{
  /* choose: which point the computer's level takes (or the pass); it is asked when the stone is laid */
  constructor(choose){this.choose=choose;this.open=1;this.looks=0;this.words=new Uint16Array((F.BOARDS+1)*F.PAGE);this.fresh({you:1,level:1,given:0})}
  fresh(q){this.g=new G.Play(F.BOARDS,{you:q.you,level:q.level,given:q.given,open:this.open},this.words);this.m=this.g.m;this.view=0;this.menu=null;this.hand=180;this.asking=false;this.stand=this.ranked=this.askedFor=-1;this.came=null}
  get here(){return this.m.here}
  rest(){const m=this.m,p=m.at<m.end?m.point(m.line[m.at+1]):m.point(m.here);if(p<P)this.hand=p}                      // the corners go where the line goes on; at its end they stay on the newest stone
  step(k){this.m.step(k);this.asking=false;this.rest()}
  swap(){this.g.change();this.asking=true}
  /* the ideas that can be looked at with Y */
  ideas(){const m=this.m;return m.has(m.here)&&!this.g.over()?m.ideas(m.here).filter(p=>p<P):[]}
  /* a stone by your hand. Where somebody has gone on already you may also lay one for the computer. False: it cannot be laid, and the corners blink */
  stone(p){const g=this.g,m=this.m,old=m.ways(m.here).some(b=>m.point(b)===p);if(g.over())return false;
    if(!old){if(!g.yours&&!m.get(m.here,F.ON)||m.count===F.BOARDS||m.at===LAST)return false;this.stand=m.here;if(!g.allowed(p))return false}
    g.play(p,F.YOURS);if(!old)this.stand=m.here;this.asking=true;this.rest();return true}
  key(k,held=0){const g=this.g,m=this.m,big=!!(held&KEYS.b),q=this.menu,dx=k==="left"?-1:k==="right"?1:0,dy=k==="up"?-1:k==="down"?1:0;
    if(q){if(k==="select")this.menu=null;else if(k==="start"){if(q.page===2)this.fresh(q);else{this.menu=null;this.swap()}}else if(k==="b"){if(q.page===2)Object.assign(q,{page:1,pick:3});else this.menu=null}
      else if(dy)q.pick=clip(q.pick+dy,0,3);
      else if(dx&&q.page===2){if(q.pick===0)q.you=dx<0?1:2;if(q.pick===1)q.level=clip(q.level+dx,1,this.open);if(q.pick===2)q.given=GIVEN[clip(GIVEN.indexOf(q.given)+dx,0,8)]}
      else if(k==="a"){if(q.page===2){if(q.pick===3)this.fresh(q);else q.pick++}else if(q.pick===3)Object.assign(q,{page:2});else{this.menu=null;if(q.pick===1)this.swap();if(q.pick===2){this.view=0;this.stone(F.PASS)}}}
      return}
    if(k==="select")this.menu={page:1,pick:0,you:g.who.you,level:this.open,given:g.who.given};
    else if(k==="start")this.swap();
    else if(k==="x"){if(this.view)this.view=0;else{this.view=1;this.came={at:m.at,end:m.line[m.end]}}}
    else if(k==="a"){if(this.view)this.view=0;else this.stone(this.hand)}
    else if(k==="b"){if(this.view){m.goto(this.came.end);this.view=0;this.step(this.came.at)}else{const p=m.point(m.here);if(p<P)this.hand=p}}
    else if(k==="l")this.step(big?this.stops().filter(i=>i<m.at).pop()??0:m.at-1);
    else if(k==="r"){if(big)return this.step(this.stops().find(i=>i>m.at)??m.end);const b=!this.view&&m.ways(m.here).find(b=>m.point(b)===this.hand);if(b)m.follow(b);this.step(m.at+1)}
    else if(k==="y"){if(this.view)this.door();else{const i=this.ideas();if(i.length)this.hand=i[0]}}
    else if(this.view){for(let i=0;i<(big?6:1);i++)this.walk(dx,dy);this.asking=false;this.rest()}
    else{const five=held&KEYS.y?this.ideas():[],n=big?6:1;if(five.length)this.hand=five[clip(five.indexOf(this.hand)+dx+dy,0,five.length-1)];
      else if(!(held&KEYS.y&&m.has(m.here)&&!g.over()))this.hand=clip((this.hand/N|0)+dy*n,0,18)*N+clip(this.hand%N+dx*n,0,18)}}
  /* where B with L or R stops: at a fork, and at a door */
  stops(){const m=this.m,d=C.layout(this.g).doors,s=[];for(let k=0;k<=m.end;k++)if(m.ways(m.line[k]).length>1||d.has(m.line[k]))s.push(k);return s}
  /* the board of a way in a column */
  static on(r,x){const w=r.x1-r.x,a=r.b.length-1;return r.b[w?C.share(x-r.x,a,w):a]}
  walk(dx,dy){const m=this.m,t=C.layout(this.g),b=m.here,cover=(r,x)=>{while(r.x>x)r=r.up;return r};
    if(dx){for(let x=t.here.x+dx;x>=0&&x<=t.mine.x1;x+=dx){const n=Pocket_.on(cover(t.mine,x),x);if(n!==b)return m.step(m.get(n,F.DEEP))}return}
    const r=t.tries[t.tries.indexOf(t.mine)+dy];if(!r)return;const x=Math.min(t.here.x,r.x1),q=cover(r,x);let up=r;while(up&&!up.b.includes(b))up=up.up;m.goto(r.end);m.step(m.get(up?b:Pocket_.on(q,x),F.DEEP))}
  /* to the next door, in the order of the tries, and after the last one to the first */
  door(){const m=this.m,t=C.layout(this.g),n=t.paths.length,i=t.paths.findIndex(r=>r.b.includes(m.here));for(let k=1;k<=n;k++){const d=t.paths[(i+k)%n].b.find(b=>t.doors.has(b)&&b!==m.here);if(d!==undefined){m.goto(d);break}}this.asking=false;this.rest()}

  /* is it the computer's turn to play */
  due(){const g=this.g,m=this.m;return!this.view&&!this.menu&&g.due(this.asking)&&!((m.count===F.BOARDS||m.at===LAST)&&!g.answer())}
  /* everything that goes by itself, until nothing is left to do or only the network can go on. It says which board the network has to read now: n is 2 if as if the other side were next */
  alone(){const g=this.g,m=this.m;for(;;){const b=m.here;if(this.due()){const a=g.answer();if(a){m.follow(a);this.step(m.at+1);continue}
        if(this.ranked===b){this.stand=b;const p=this.pass?F.PASS:this.choose(this);if(!g.play(p,F.ITS))throw new Error(`the computer's move ${p} is not allowed`);this.stand=m.here;this.step(m.at);continue}
        if(!this.looks)this.look(1)}
      else if(!this.looks){if(!m.has(b))this.look(1);else if(!m.has(b,F.BOTH)&&!g.over())this.look(2)}
      if(!this.view&&!this.menu)this.stand=m.here;return}}
  look(n){this.stand=this.askedFor=this.m.here;this.looks=n}
  /* the network's answer: how much it likes a pass and each of the points, whose every point is, win, loss and lead, all for the side it was told is next */
  told({pass,likes,owns,win,loss,lead}){const g=this.g,m=this.m,b=this.askedFor,n=this.looks;this.looks=0;if(b<0||n===1&&this.stand!==b)return;
    const black=(g.next(b)===1)===(n===1),s=black?1:-1,land=Array.from(owns,v=>black?surely(v):~surely(v));let d=clip(win-loss,-512,511)*s,l=lead*s;
    if(n===2)return m.sawOther(b,clip(l,-4095,4095),land);
    const q=g.board(b),five=[...likes.keys()].filter(i=>!!G.put(q,g.next(b),i)).sort((i,j)=>likes[j]-likes[i]||i-j).slice(0,5);this.pass=!five.length||likes[five[0]]<pass;
    if(g.over(b)){let v=-g.who.given;owns.forEach((o,i)=>{const x=black?o:-o;v+=q.g[i]?Math.sign(x):x>256?1:x<-256?-1:0});for(let k=b;k;k=m.get(k,F.UP))if(m.point(k)<P)v+=m.by(k)===1?-1:1;l=10*v-(g.who.given?5:65)}
    m.saw(b,clip(l,-4095,4095),surely((d<<2)-(d>>2)-(d>>3)),five,land);this.ranked=b;const w=g.who;if(g.won(b)&&!w.given&&g.alone(b))this.open=w.open=Math.max(this.open,Math.min(9,w.level+1))}

  /* what the screen is told: the 399 places, where you are and where that is in the strip, whose land with either side next, and where its news comes from */
  screen(held=0){const g=this.g,m=this.m,white=g.who.you===2,spot=i=>[i/N|0,i%N+1];
    if(this.menu)return{c:C.menu(this.menu,g.who.you?{...g.who,open:this.open}:{},m.count,C.layout(g).tries.length).c,you:[3*(this.menu.pick+1),1],when:[31,0],white,thinks:false,land:null};
    if(this.view){const q=C.maze(g);return{c:q.c,you:spot(q.you),when:[31,0],white,thinks:false,land:{own:[...q.land],then:[...q.land],from:q.you}}}
    const five=held&KEYS.y&&m.has(m.here)&&!g.over()?m.ideas(m.here):null,q=C.board(g,five);let b=m.here;while(b&&!m.has(b))b=m.get(b,F.UP);
    const own=m.has(b)?[...m.land(b)]:Array(P).fill(0),p=m.point(m.here);return{c:q.c,you:spot(this.hand),when:[q.when,0],white,thinks:this.due(),land:{own,then:m.has(b,F.BOTH)?[...m.land(b,F.THEN)]:own,from:p<P?p:180,of:b}}}
}
return{Pocket:Pocket_,KEYS,GIVEN,surely}
})();
if(typeof module!=="undefined")module.exports=Pocket;
