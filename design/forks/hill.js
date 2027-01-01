/* THE MAP OF THE GAME, TURN BY TURN. Out of the memory of the forks: where every turn lies, how high it is and what lies on it. src/Hill.hs paints it, and the program in the chip is to build the same tiles.

   A tile is a turn. The next turn lies beside it, to the right and down. So a game is a way, and its stones lie on it in the order in which they were played, each with its number, as in every record of a game of Go.
   Across lies the same turn of the other tries: where another stone was tried, a way parts from the way. Height is who leads, for you up: a mistake is a step down, and you see at which turn it was.
   A better stone that nobody has tried hangs on glass right over the one that was played, as much higher as it is better. There it pays to part.

   WHERE A WAY LIES. Of the stones that were tried on a board the best one goes straight on, and the others leave to the front, the better ones first. Every way has a lane of its own, the first one that is free on all its
     turns, and the last one that leaves is laid first. So no two ways ever cross, and one number for every turn is enough to lay the whole map: how many lanes are taken there.
     Ways have the even lanes. So behind every stone there is always room for the better one. And everything has its place, wherever you stand: only a stone that is new changes the map. */
"use strict";
const Hill=(()=>{
const F=typeof module!=="undefined"?require("./forks.js"):Forks,P=361,COSTS=20,ROOM=10,LINES=[0,30,70,120,180,250,330,420,520,630];
/* the height of a lead in tenths of a point: 18 pixels for a line of the ruler */
const up=v=>{const a=Math.min(630,Math.abs(v));let i=0;while(i<8&&a>LINES[i+1])i++;const h=Math.floor((i+(a-LINES[i])/(LINES[i+1]-LINES[i]))*18+.5);return v<0?-h:h};
const clip=(v,a,b)=>v<a?a:v>b?b:v,word=q=>((q.solid?1<<19:0)|(q.near?1<<18:0)|(q.high&511)<<9|q.stone<<7|(q.veil?64:0)|q.number)*1024+(q.glass<<2|(q.here?2:0));
class Hill_{
  /* g: the game (game.js). on: the idea that you stand on, if you stand on one; the board that it belongs to is then the one you are on */
  constructor(g,on=null){this.g=g;this.m=g.m;this.you=g.who.you;this.s=this.you===1?1:-1;this.at=g.m.here;this.on=on??-1;this.line=new Set(g.m.line.slice(0,g.m.end+1));this.cells=new Map();
    this.front=new Int16Array(F.STEPS+1).fill(-2);this.way(0,0)}                          // for every turn the last lane that is taken
  lead(b){for(;;){const v=this.m.num(b,F.LEAD);if(v!==F.UNKNOWN)return this.s*v;if(!b)return 0;b=this.m.get(b,F.UP)}}
  turn(b){return this.m.get(b,F.DEEP)}
  /* what was tried on a board, the best for you first */
  kids(b){return this.m.ways(b).sort((a,c)=>this.lead(c)-this.lead(a))}
  put(u,v,q){this.cells.set(u*4096+v+2048,{u,v,k:-1,...q})}
  /* a way from this board on, as long as it goes straight, in the first lane that is free. Then, from its end back to its start, what leaves it. A board where ways part reaches as far to the side as they lie */
  way(b,least){const way=[];for(let x=b;x!==undefined;x=this.kids(x)[0])way.push(x);const v=Math.max(least,...way.map(x=>this.front[this.turn(x)]+2));
    for(const x of way){const u=this.turn(x);this.put(u,v,{b:x});this.front[u]=v}
    for(const x of way.reverse()){const[on,...others]=this.kids(x),u=this.turn(x);for(const q of others){const w=this.way(q,v+2);while(this.front[u]<w)this.put(u,++this.front[u],{b:x,side:true})}if(on!==undefined)this.better(x,on,u+1,v-1)}
    return v}
  /* the best of the computer's ideas that nobody has tried on a board of yours, and where it leads. That is known as soon as the computer has read it ahead */
  idea(b){const m=this.m,tried=m.ways(b).map(w=>m.point(w));let best=null;if(this.g.next(b)!==this.you||!m.has(b))return null;
    m.ideas(b).forEach((p,k)=>{const a=p<P&&!tried.includes(p)?m.ahead(b,F.AHEAD+k,p):0,h=a&&this.s*m.num(a,F.LEAD);if(a&&(!best||h>best.h))best={k,h}});return best}
  /* it hangs on the map if somebody has gone on from there and it is two points better than all that was tried */
  hangs(b){const on=this.kids(b)[0],i=on===undefined?null:this.idea(b);if(!i)return null;const from=this.lead(on);return i.h-from>=COSTS&&up(i.h)-up(from)>=COSTS/2?{...i,from}:null}
  better(b,on,u,v){const i=this.hangs(b);if(i)this.put(u,v,{b,...i})}
  /* what a stone of yours gave away, against the best that is known on the board where you laid it */
  gave(b){const o=this.m.get(b,F.UP),i=this.idea(o),v=this.lead(b);return Math.max(0,this.lead(this.kids(o)[0])-v,i?i.h-v:0)}
  cell(b,k=-1){for(const q of this.cells.values())if(q.b===b&&q.k===k&&!q.side)return q}
  get me(){return this.cell(this.at,this.on)}
  /* the column and the row of a tile on the screen, 32 and 16 pixels each. A better stone has the tile behind the stone that was played: on the screen that is the place right over it, two rows further up. Its glass is so much longer, and stands on that stone */
  floor(q){const u=q.k<0?q.u:q.u-1;return[u-q.v,u+q.v]}
  /* nothing in front hides the stones of the game you are in. But those of them that lie in front of you may not hide you and the arrow */
  near(q,me=this.me){const[a,b]=this.floor(q),[c,d]=this.floor(me);return q===me||!q.side&&this.line.has(q.b)&&!(b>d&&a-c>-2&&a-c<2)}
  /* where the top of a tile lies on the map, in pixels, and the better stone on its glass */
  spot(q){const[c,d]=this.floor(q);return[32*c,16*d-up(q.k<0?this.lead(q.b):q.h)]}
  /* where the camera stands: what it looks at lies at 400, 208 on the screen. That is you, and only near the ends of your way you walk over the screen. So the way always runs from corner to corner.
     However steep a way is, or how far to the side it turns: you never leave the screen */
  get eye(){const m=this.m,me=this.me,[a,b]=this.spot(me),[x,y]=this.spot(this.cell(m.line[Math.min(m.end,Math.max(ROOM,Math.min(me.u,m.end-ROOM)))]));return[clip(x,a-320,a+320),clip(y,b-432,b+152)]}
  /* the 1,024 words of the screen, and how it is looked at. dx, dy: the camera is still so many pixels away. first: the turn that would lie in column 0, row 0 */
  tiles(dx=0,dy=0){const m=this.m,me=this.me,t=new Uint32Array(1024),[x,y]=this.eye,ox=400+dx-x,oy=208+dy-y,c0=Math.ceil(ox/32);let d0=Math.floor((oy+240)/16);d0+=(d0^c0)&1;
    for(const q of this.cells.values()){const[i,j]=this.floor(q),c=c0+i,d=d0+j,line=this.line.has(q.b),here=q===me,near=this.near(q,me);if(c<0||c>26||d<0||d>63||q.k>=0&&!line)continue;
      t[c<<5|d>>1]=word(q.k>=0?{near,high:up(q.from)-32,stone:this.you,veil:true,number:Math.min(63,Math.round((q.h-q.from)/10)),glass:Math.min(255,up(q.h)-up(q.from)+32),here}
        :{solid:true,near,high:up(this.lead(q.b)),stone:!q.side&&q.b&&(line||!m.get(q.b,F.ON))?m.by(q.b):0,veil:line&&q.u>this.turn(this.at),number:0,glass:0,here})}
    return{tiles:t,first:-(c0+d0)/2,across:c0*32-ox,camera:16*d0-oy+16,white:this.you===2}}
  /* was something decided on this turn of your way? Another stone was tried here too, or there is a better one; and the way begins or ends here */
  decided(b){const m=this.m,q=this.cell(b);return!b||!m.get(b,F.ON)||m.get(b,F.BESIDE)!==b||(this.cells.get(q.u*4096+q.v-1+2048)?.k??-1)>=0}
  /* the pad. Right and left: along your way to the next turn where something was decided. Up and down: the same turn on the next way. Says where to: {b, k}, k an idea that nobody has tried, or -1 */
  go(dx,dy){const m=this.m,me=this.me;let to=null;if(dx){if(me.k>=0)return dx<0?{b:me.b,k:-1}:null;for(let u=me.u+dx;u>=0&&u<=m.end;u+=dx)if(this.decided(m.line[u]))return{b:m.line[u],k:-1};return null}
    for(const q of this.cells.values())if(q.u===me.u&&!q.side&&(q.v-me.v)*dy>0&&(q.k<0||this.line.has(q.b))&&(!to||(q.v-to.v)*dy<0))to=q;return to&&{b:to.b,k:to.k}}
}
/* how the map is looked at, in one word: the first turn in three digits, 995 for five turns before the start */
const view=(q,bob=0)=>{const n=(q.first+1000)%1000;return((n/100|0)<<8|(n/10|0)%10<<4|n%10)<<18|q.across<<13|q.camera<<3|(q.white?4:0)|bob};
/* stand on a tile: its board, and the line goes through it. What the chip remembers beyond the end of the line is old. Says the idea that you stand on, or null */
const stand=(g,q)=>{const m=g.m,d=m.get(q.b,F.DEEP);if(d>m.end||m.line[d]!==q.b)m.goto(q.b);m.step(d);return q.k<0?null:q.k};
return{Hill:Hill_,stand,view,up,word,LINES}
})();
if(typeof module!=="undefined")module.exports=Hill;
