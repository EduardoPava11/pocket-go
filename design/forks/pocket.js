/* THE WHOLE GAME BEHIND THE POCKET'S BUTTONS, with the network's answers from outside. It is what the program in the chip (src/Maze.hs) is held to: after the same buttons and the same answers, both must show
   the same 399 places and the same two sides, or the same 1,024 tiles of the map, the same land, the same corners, and hold the same maze and the same thoughts, word for word (tools/maze.mjs).

   ONE RULE FOR EACH BUTTON. The pad moves you. A: yes, here. B: back; held, bigger steps. X: the other view. Y: a hint. L and R: back and on in time. Select: the menu. Start: the other seat.
     on the board   pad: the corners, six points with B held; with Y held, through the five moves the computer likes.  A: a stone, or along a way that is there.  B: to the newest stone
                    L: a move back.  R: a move on, and along the way under the corners.  With B held: to the last turn where it pays to fork or somebody did, to the next one.
                    Y held: you look ahead. The computer's five ideas with what each of them gives away, and the board as it would be after the one under the corners: whose land, who leads, and where it would answer
     on the map     pad: right and left along your way to the next turn where something was decided, up and down to the same turn of another try, or onto a better stone that nobody has tried.  A or X: to the board of the place
                    where you stand; from a better stone the corners go to its point, and A lays it.  B: back to where you came from.  L and R: one turn.  Y: the next better stone

   WHILE YOU THINK, THE COMPUTER THINKS AHEAD. First it reads the board you stand on, for either side. Then the boards after its five ideas, then its own answer to each. All of that stays in the second memory chip. So when you
   play one of them, the answer and the colours are there at once, and no board is ever read twice. */
"use strict";
const Pocket=(()=>{
const node=typeof module!=="undefined",F=node?require("./forks.js"):Forks,G=node?require("./game.js"):Game,C=node?require("./cells.js"):Cells,H=node?require("./hill.js"):Hill,N=19,P=361,LAST=510;
const KEYS={up:1,down:2,left:4,right:8,a:16,b:32,x:64,y:128,l:256,r:512,select:16384,start:32768},GIVEN=[0,2,3,4,5,6,7,8,9],clip=(v,a,b)=>v<a?a:v>b?b:v;
/* from a number of the network to a level, 127 surely to -128 surely not: 256 is three to one */
const SURE=Array.from({length:256},(_,i)=>Math.round(127*Math.tanh((8*i+4)*Math.atanh(.5)/256))),surely=v=>{const a=v<0?~v:v,s=SURE[a>2047?255:a>>3];return v<0?~s:s};
class Pocket_{
  /* choose: which point the computer's level takes on a board that has just been read; its page is given */
  constructor(choose){this.choose=choose;this.open=1;this.looks=0;this.words=new Uint16Array(2*F.SECOND*F.PAGE);this.fresh({you:1,level:1,given:0})}
  fresh(q){this.g=new G.Play(F.BOARDS,{you:q.you,level:q.level,given:q.given,open:this.open},this.words);this.m=this.g.m;this.view=0;this.menu=null;this.hand=180;this.asking=false;this.asked=null;this.came=null;this.aloft=false}
  get here(){return this.m.here}
  rest(){const m=this.m,p=m.at<m.end?m.point(m.line[m.at+1]):m.point(m.here);if(p<P)this.hand=p}                      // the corners go where the line goes on; at its end they stay on the newest stone
  step(k){this.m.step(k);this.asking=false;this.rest()}
  swap(){this.g.change();this.asking=true;this.aloft=false}
  /* the map. aloft: you stand on the better stone that hangs beside the next turn. If another stone has turned out to be better, you stand on that one; if none is left, on the ground */
  map(){const i=this.aloft?new H.Hill(this.g).hangs(this.here):null;this.aloft=!!i;return new H.Hill(this.g,i?i.k:null)}
  leave(){const i=this.aloft&&new H.Hill(this.g).hangs(this.here);if(i)this.hand=this.m.ideas(this.here)[i.k];this.aloft=false;this.view=0}
  /* a stone by your hand. Where somebody has gone on already you may also lay one for the computer. False: it cannot be laid, and the corners blink */
  stone(p){const g=this.g,m=this.m,h=m.here,old=m.ways(h).some(b=>m.point(b)===p);if(g.over())return false;
    if(!old&&(!g.yours&&!m.get(h,F.ON)||m.count===F.BOARDS||m.at===LAST||!g.allowed(p)))return false;
    this.lay(p,F.YOURS);this.asking=true;this.rest();return true}
  /* a stone. If the computer has thought of it before, the new board is known at once; and if the network reads what follows from that thought right now, it reads it for this board */
  lay(p,hand){const g=this.g,m=this.m,h=m.here;if(!g.play(p,hand))throw new Error(`${p} is not allowed`);const b=m.here;if(m.has(b)||!m.has(h))return;
    const a=[F.NEXT,0,1,2,3,4].map(k=>m.ahead(h,k===F.NEXT?k:F.AHEAD+k,p)).find(a=>a);if(a){m.adopt(b,a);if(this.asked?.b===a)this.asked.b=b}}
  key(k,held=0){const g=this.g,m=this.m,big=!!(held&KEYS.b),q=this.menu,dx=k==="left"?-1:k==="right"?1:0,dy=k==="up"?-1:k==="down"?1:0;
    if(q){if(k==="select")this.menu=null;else if(k==="start"){if(q.page===2)this.fresh(q);else{this.menu=null;this.swap()}}else if(k==="b"){if(q.page===2)Object.assign(q,{page:1,pick:2});else this.menu=null}
      else if(dy)q.pick=clip(q.pick+dy,0,q.page+1);
      else if(dx&&q.page===2){if(q.pick===0)q.you=dx<0?1:2;if(q.pick===1)q.level=clip(q.level+dx,1,this.open);if(q.pick===2)q.given=GIVEN[clip(GIVEN.indexOf(q.given)+dx,0,8)]}
      else if(k==="a"){if(q.page===2){if(q.pick===3)this.fresh(q);else q.pick++}else if(q.pick===2)Object.assign(q,{page:2,pick:3});else{this.menu=null;if(q.pick===1)this.swap();else{this.view=0;this.aloft=false;this.stone(F.PASS)}}}
      return}
    if(k==="select")this.menu={page:1,pick:0,you:g.who.you,level:this.open,given:g.who.given};
    else if(k==="start")this.swap();
    else if(this.view&&(k==="x"||k==="a"))this.leave();
    else if(k==="x"){this.view=1;this.came={at:m.at,end:m.line[m.end]}}
    else if(k==="a")this.stone(this.hand);
    else if(this.aloft&&(k==="l"||k==="r")){if(k==="l")this.aloft=false;this.step(m.at)}
    else if(k==="b"){if(this.view){m.goto(this.came.end);this.view=0;this.aloft=false;this.step(this.came.at)}else{const p=m.point(m.here);if(p<P)this.hand=p}}
    else if(k==="l")this.step(big?this.stops().filter(i=>i<m.at).pop()??0:m.at-1);
    else if(k==="r"){if(big)return this.step(this.stops().find(i=>i>m.at)??m.end);const b=!this.view&&m.ways(m.here).find(b=>m.point(b)===this.hand);if(b)m.follow(b);this.step(m.at+1)}
    else if(k==="y"){if(this.view)this.better();else if(m.has(m.here)&&!g.over()){const v=m.get(m.here,F.IDEAS);if(v<P)this.hand=v}}
    else if(this.view){for(let i=0;i<(big?6:1);i++){const q=this.map().go(dx,dy);if(q)this.aloft=H.stand(g,q)!==null}this.asking=false;this.rest()}
    else if(held&KEYS.y&&m.has(m.here)&&!g.over()){const five=m.ideas(m.here).filter(p=>p<P);if(five.length)this.hand=five[clip(five.indexOf(this.hand)+dx+dy,0,five.length-1)]}
    else{const n=big?6:1;this.hand=clip((this.hand/N|0)+dy*n,0,18)*N+clip(this.hand%N+dx*n,0,18)}}
  /* where B with L or R stops: where somebody has forked, and where a better stone hangs */
  stops(){const m=this.m,h=new H.Hill(this.g),s=[];for(let k=0;k<=m.end;k++)if(m.ways(m.line[k]).length>1||h.hangs(m.line[k]))s.push(k);return s}
  /* to the next better stone along your way, and after the last one to the first */
  better(){const m=this.m,h=new H.Hill(this.g),n=m.end+1;for(let k=this.aloft?1:0;k<=n;k++){const i=(m.at+k)%n;if(h.hangs(m.line[i])){m.step(i);this.aloft=true;break}}this.asking=false;this.rest()}

  /* is it the computer's turn to play */
  due(){const g=this.g,m=this.m;return!this.view&&!this.menu&&g.due(this.asking)&&!((m.count===F.BOARDS||m.at===LAST)&&!g.answer())}
  /* everything that goes by itself, until nothing is left to do or only the network can go on. once: one step of it, for after each the chip waits for a quarter of a second */
  alone(once=false){const g=this.g,m=this.m;for(;;){const b=m.here;if(this.due()){const a=g.answer();if(a){m.follow(a);this.step(m.at+1);if(once)return;continue}
        if(m.has(b)){this.lay(m.get(b,F.CHOICE),F.ITS);this.step(m.at);if(once)return;continue}
        if(!this.looks)this.look(1,b)}
      else if(!this.looks){if(!m.has(b))this.look(1,b);else if(!m.has(b,F.BOTH)&&!g.over())this.look(2,b);else this.ponder()}
      return}}
  /* the network reads a board: 1 the one you stand on, 2 the same as if the other side were next, 3 the one after the stone v on board b, which will keep the thought at link */
  look(n,b,link,v){this.looks=n;this.asked={b,link,v}}
  /* this idea has been tried, and the board after it is read */
  way(v){const m=this.m;return m.ways(m.here).find(w=>m.point(w)===v&&m.has(w))??0}
  /* your turn: what has the computer not thought through yet? The boards after its five ideas, then the boards after its own answers */
  ponder(){const g=this.g,m=this.m,b=m.here;if(!g.yours||g.over()||m.at>LAST-3)return;const five=m.ideas(b).map((v,k)=>[F.AHEAD+k,v]).filter(([,v])=>v<P&&!this.way(v));
    for(const[link,v]of five)if(!m.ahead(b,link,v))return this.look(3,b,link,v);
    for(const[link,v]of five){const a=m.ahead(b,link,v),c=m.get(a,F.CHOICE);if(!m.ahead(a,F.NEXT,c))return this.look(3,a,F.NEXT,c)}}
  /* the network's answer: how much it likes a pass and each of the points, whose every point is, win, loss and lead, all for the side it was told is next */
  told({pass,likes,owns,win,loss,lead}){const g=this.g,m=this.m,n=this.looks,ask=this.asked;this.looks=0;if(!ask)return;
    // the five ideas need the rules, and those can only go to a board of your line, and one or two stones beyond it. If you have gone elsewhere, it will be read another time
    const b=ask.b,base=b<F.SECOND?b:m.get(b,F.UP),d=m.get(base,F.DEEP);if(n!==2&&!(d<=m.end&&m.line[d]===base))return;
    let q=g.board(base),c=g.next(base);const go=v=>{q=G.put(q,c,v);c=3-c};if(n===3){if(b!==base)go(m.point(b));go(ask.v)}
    const black=(c===1)===(n!==2),s=black?1:-1,land=Array.from(owns,v=>black?surely(v):~surely(v));let w=clip(win-loss,-512,511)*s,l=lead*s;
    if(n===2)return m.sawOther(b,clip(l,-4095,4095),land);
    const five=[...likes.keys()].filter(i=>!!G.put(q,c,i)).sort((i,j)=>likes[j]-likes[i]||i-j).slice(0,5),chance=surely((w<<2)-(w>>2)-(w>>3)),choice=!five.length||likes[five[0]]<pass?F.PASS:this.choose(n===3?F.SECOND+m.turn:b);
    if(n===3)return void m.think(b,ask.link,ask.v,clip(l,-4095,4095),chance,five,land,choice);
    if(g.over(b)){let v=-g.who.given;owns.forEach((o,i)=>{const x=black?o:-o;v+=q.g[i]?Math.sign(x):x>256?1:x<-256?-1:0});for(let k=b;k;k=m.get(k,F.UP))if(m.point(k)<P)v+=m.by(k)===1?-1:1;l=10*v-(g.who.given?5:65)}
    m.saw(b,clip(l,-4095,4095),chance,five,land,choice);const o=g.who;if(g.won(b)&&!o.given&&g.alone(b))this.open=o.open=Math.max(this.open,Math.min(9,o.level+1))}

  /* Y is held: the five ideas, for each the page of the board after it if that is known, and which one lies under the corners */
  sees(){const m=this.m,b=m.here,ideas=m.ideas(b);return{ideas,pages:ideas.map((v,k)=>v<P?this.way(v)||m.ahead(b,F.AHEAD+k,v):0),on:ideas.indexOf(this.hand)}}
  /* what the screen is told. The board: the 399 places, the rows of the two sides, where you are, whose land with either side next, and where its news comes from. The map: its tiles, and how they are looked at */
  screen(held=0){const g=this.g,m=this.m,white=g.who.you===2,spot=i=>[i/N|0,i%N+1],none=[31,0];
    if(this.view&&!this.menu){const q=this.map().tiles();return{tiles:q.tiles,view:H.view(q),you:none,white,thinks:false}}
    // whose land: of the board after the idea, else of this one, or of the last one before it that has been read
    const look=!this.menu&&held&KEYS.y&&m.has(m.here)&&!g.over()?this.sees():null,a=look?.pages[look.on]??0;let b=m.here;while(b&&!m.has(b))b=m.get(b,F.UP);if(a)b=a;
    const own=m.has(b)?[...m.land(b)]:Array(P).fill(0),p=a?this.hand:m.point(m.here),land={own,then:m.has(b,F.BOTH)?[...m.land(b,F.THEN)]:own,from:p<P?p:180,of:b,ahead:!!a};
    if(this.menu)return{c:C.menu(this.menu,{...g.who,open:this.open},m.tries()).c,rows:new Uint8Array(2*C.ROWS),you:[3*this.menu.pick+4,2],white,thinks:false,land};
    const q=C.board(g,look);return{c:q.c,rows:q.rows,you:spot(this.hand),white,thinks:this.due(),land}}
}
return{Pocket:Pocket_,KEYS,GIVEN,surely}
})();
if(typeof module!=="undefined")module.exports=Pocket;
