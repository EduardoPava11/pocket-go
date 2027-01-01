/* WHAT STANDS ON THE SCREEN, as the chip keeps it: 21 x 19 places of one word each. The model that the circuits are held to: the words are made by the program src/Maze.hs, and drawn by src/Display.hs.
   The 19 columns in the middle are the 19 x 19 points, once as the board, once as the menu; the first and the last column are the strips beside them. One grid, one circuit.

     bits 19-18  the ground: 0 the land of this point. 1, 2 and 3 are not used: Black leads, nobody does, White leads
     bits 17-16  what stands here: 0 nothing, 1 a black stone, 2 a white one, 3 a letter
     bits 15-14  0 it is there; 1 it is still to come, you can look through it; 2 the same, fainter
     bits 13-6   its number, 2 to 99, tens and ones; tens 10: a smaller stone without one, by its ones; tens 11: the newest stone; a letter: which one. With nothing there, 1 a star point
     bits 5-4    not used
     bits 3-0    a line goes to the left 8, to the right 4, up 2, down 1 */
"use strict";
const Cells=(()=>{
const F=typeof module!=="undefined"?require("./forks.js"):Forks,N=19,P=361,COLS=21;
const L=8,R=4,U=2,D=1,SEE=1,FAINT=2,TEXT=3,STAR=1,RING=176,SMALL=160,ABC="0123456789ABCDEGHIKLMNOPRSTUVWY";
const word=(ground,what,veil,value,lines)=>ground<<18|what<<16|veil<<14|value<<6|lines,number=n=>(n/10|0)<<4|n%10,at=(col,row)=>row*COLS+col+1,clip=(v,a,b)=>v<a?a:v>b?b:v,known=v=>v!==F.UNKNOWN;
/* tenths of a point as a number on a stone. One point more or less means nothing: there is no number 1 */
const points=p=>{const n=Math.min(99,Math.floor((Math.abs(p)+5)/10));return n<2?0:number(n)};

/* THE SIDES. A strip is a player, you on the left, the computer on the right, and as long as the board has points: two rows of pixels are one point. What a turn costs a player is a line in the other one's colour, cut out of the strip
   right under the last one (src/Sides.hs paints them). The lead is all it takes, in whole points, and half a point is nothing: whatever it falls by, Black has lost, and whatever it rises by, White. So how much deeper one strip is cut
   than the other is the lead. What the start gives one of them, stones or half a point, is the first line. A board that the computer has not looked at yet moves nothing; the next one that it has says it for both.
   then: the page after the idea that lies under the corners; it takes the place of what is still to come. A strip has room for 341 points above the number. If more are gone, both move up, always by a whole row of the board */
const ROWS=720,TALL=341,OWN=1,GONE=2,COME=3,whole=p=>Math.sign(p)*Math.floor((Math.abs(p)+4)/10);
function sides(g,then=0){const m=g.m,rows=new Uint8Array(2*ROWS).fill(OWN),lines=[],deep=[0,0];let lead=0;
  const turn=(b,what)=>{const l=m.num(b,F.LEAD),d=known(l)?whole(l)-lead:0,q=(d<0?1:2)===g.who.you?0:1,n=Math.abs(d);if(n){lines.push([q,deep[q],n,what]);deep[q]+=n;lead+=d}};
  for(let k=0;k<=m.at;k++)turn(m.line[k],GONE);if(then)turn(then,COME);const end=Math.max(...deep),now=lead;
  if(!then)for(let k=m.at+1;k<=m.end;k++)turn(m.line[k],COME);
  const up=19*Math.ceil(Math.max(0,end-TALL)/19);for(const[q,a,n,what]of lines){const y=v=>clip(2*(v-up),0,2*TALL);if(a+n>up)rows.fill(what,q*ROWS+(a<up?0:Math.min(y(a)+1,2*TALL)),q*ROWS+y(a+n))}
  return{rows,lead:now}}
/* the board, and beside it the sides; at the foot of the one who leads stands by how many points. look: while Y is held, the computer's five ideas and how deep it has looked: for each the page of the board after it, or 0; and which of them lies under the corners */
function board(g,look=null){const m=g.m,b=m.here,c=new Uint32Array(COLS*N),q=g.board(),next=g.next(),s=next===1?1:-1,last=m.point(b),star=v=>v===3||v===9||v===15,value=a=>m.num(a,a<F.SECOND?F.BEST:F.LEAD);
  for(let i=0;i<P;i++){const x=i%N,y=i/N|0,o=q.g[i];c[at(x,y)]=word(0,o,0,o?i===last?RING:0:star(x)&&star(y)?STAR:0,(x?L:0)|(x<18?R:0)|(y?U:0)|(y<18?D:0))}
  const put=(p,v,col=next,see=SEE)=>{if(p<P)c[at(p%N,p/N|0)]=c[at(p%N,p/N|0)]&63|word(0,col,see,v,0)};
  // an idea that it has thought through is a stone with what it gives away against the best of them; the others are still small
  if(look){const top=Math.max(...look.pages.filter(a=>a).map(a=>s*value(a)));look.ideas.forEach((p,k)=>put(p,look.pages[k]?points(top-s*value(look.pages[k])):SMALL+k));const a=look.pages[look.on]??0;
    if(a){const p=m.get(a,F.CHOICE);if(p<P&&!q.g[p])put(p,0,3-next,FAINT)}}                                            // the one under the corners: and there the computer would answer
  else for(const k of m.ways(b))put(m.point(k),known(m.num(k,F.BEST))&&known(m.num(b,F.BEST))?points(Math.max(0,m.gave(k,m.num(b,F.BEST)))):0);
  if(last===F.PASS&&!g.over())[..."PASS"].forEach((l,k)=>{const i=at(8+k,9);c[i]=c[i]&63|word(0,TEXT,SEE,ABC.indexOf(l),0)});       // somebody has passed: no stone says so
  const page=look?look.pages[look.on]??0:0,{rows,lead}=sides(g,page),n=Math.min(99,Math.abs(lead)),sure=!page&&known(m.num(b,F.LEAD));       // you can look through the number as long as it is not known, or not so
  if(n>1)c[at(lead>0===(g.who.you===1)?-1:19,18)]=word(0,0,sure?0:SEE,number(n),0);
  return{c,next,rows}}
/* the menu, one letter to a point, over the land. q: which page, and what is picked for a new game; w: how it is now */
function menu(q,w,tries){const c=new Uint32Array(COLS*N),say=(x,y,s,see=0)=>[...s].forEach((l,i)=>{if(l!==" ")c[at(x+i,y)]=word(0,TEXT,see,ABC.indexOf(l),0)});
  if(q.page===1){say(2,4,"PASS");say(2,7,w.you===1?"PLAY WHITE":"PLAY BLACK");say(2,10,"NEW GAME");say(2,16,tries+(tries===1?" TRY":" TRIES"),SEE)}
  else{say(2,4,"YOU");say(2,7,"LEVEL");say(2,10,"HANDICAP");say(2,13,"START");say(2,16,"ENDS THIS GAME",SEE);for(const s of[1,2])c[at(9+s,4)]=word(0,s,q.you===s?0:SEE,0,0);
    for(let l=1;l<10;l++)c[at(9+l,7)]=l<=w.open?word(0,3-q.you,q.level===l?0:SEE,l,0):word(0,0,0,STAR,0);[0,2,3,4,5,6,7,8,9].forEach((n,i)=>c[at(10+i,10)]=word(0,1,q.given===n?0:SEE,n,0))}
  return{c}}
return{menu,whole,COLS,N,ROWS,L,R,U,D,SEE,FAINT,TEXT,STAR,RING,SMALL,ABC,board,sides,points,word,at}
})();
if(typeof module!=="undefined")module.exports=Cells;
