/* THE MEMORY OF THE FORKS, word by word as one of the Pocket's two idle memory chips would hold it (16 MB each). There is one game at a time, and this chip is its whole maze; the other chip stays free.
   A board is a page of 512 words of 16 bits, 1 KB. The board's number is the page's address: board 1000, word 3 lies at 1000 x 512 + 3. There are 16,384 pages; the last one stays empty, for the last line of the save is its cover.
   Nothing is ever thrown away, and a new board always takes the next free page. So a try is a run of pages one after the other; only its first page points back into another run.

     word 0       MOVE    the point that was played (0 to 360, 361 a pass, 511 the empty board), its colour, which of its two lands have been read, and whose hand laid the stone: yours, the computer's, or both at different times
     word 1       UP      the board before
     word 2       BESIDE  another branch from the same board: the branches of a fork stand in a ring, in the order they were tried
     word 3       ON      the branch that was taken last from here; 0: nobody has gone on from here
     word 4       DEEP    how many moves were played before it
     word 5       LEAD    Black's lead in tenths of a point, as the network sees it with the side to move next
     word 6       OTHER   the same if the other side were next: the difference is what this move is worth
     word 7       BEST    Black's lead with the best that is known from here on: what the network believes, or a branch that turned out better
     word 8       CHANCE  Black's chance to win with the side to move next, from -128 (none) to 127 (certain): the colour of this board in the branching
     words 9-13   IDEAS   the five points the network likes best, one in a word
     words 16-25          how the maze is laid out, on the page of every way's first board: src/Maze.hs writes them down anew whenever it needs them. This model does without
     words 32-212 LAND    whose land, 361 numbers of 8 bits, two in a word: the colours of the board, with the side to move next
     256-436      THEN    the same if the other side were next. Where the two differ, the colour swings between them: there the next move decides

   The stones are not in here. They follow from the moves, and only the rules make a board: so no broken word can ever put a stone where none was played.
   In the chip itself only the line stays: which board stands at every step from the start through yours to its end. L and R walk along it. */
"use strict";
const Forks=(()=>{
const PAGE=512,MOVE=0,UP=1,BESIDE=2,ON=3,DEEP=4,LEAD=5,OTHER=6,BEST=7,CHANCE=8,IDEAS=9,LAND=32,THEN=256,USED=376,PASS=361,START=511,WHITE=512,READ=1024,BOTH=2048,YOURS=4096,ITS=8192,UNKNOWN=-32768,STEPS=512,BOARDS=16383;
class Memory{
  constructor(pages=BOARDS,words=new Uint16Array(pages*PAGE)){this.words=words;this.pages=pages;this.line=new Uint16Array(STEPS);this.news=new Set();this.fresh()}      // news: boards with something new to be saved
  get(b,f){this.reads++;return this.words[b*PAGE+f]}
  put(b,f,v){this.writes++;this.wrote.push(b*PAGE+f);this.words[b*PAGE+f]=v}
  num(b,f){return this.get(b,f)<<16>>16}
  begin(){this.reads=this.writes=0;this.wrote=[]}                                          // a new button: count what it reads and writes
  page(b,move,up,beside,deep){[[MOVE,move],[UP,up],[BESIDE,beside],[ON,0],[DEEP,deep],[LEAD,UNKNOWN],[OTHER,UNKNOWN],[BEST,UNKNOWN]].forEach(([f,v])=>this.put(b,f,v))}
  fresh(first=1){this.begin();this.count=1;this.at=this.end=0;this.line[0]=0;this.page(0,START|(first===1?WHITE:0),0,0,0)}     // before the first board it was White's turn, so to say: Black begins. With stones given to Black, White does
  get here(){return this.line[this.at]}
  by(b){return this.get(b,MOVE)&WHITE?2:1}                                                 // the colour of the move that made this board
  hands(b){return this.get(b,MOVE)&(YOURS|ITS)}
  point(b){return this.get(b,MOVE)&511}
  /* the branches that go on from a board, in the order they were tried. The ring only goes up, but for the step from its last branch back to its first */
  ways(b){const on=this.get(b,ON);if(!on)return[];let k=on,n;while((n=this.get(k,BESIDE))>k)k=n;const w=[n];while((k=this.get(w[w.length-1],BESIDE))!==n)w.push(k);return w}
  lay(b){let k=this.at;while(b){this.line[++k]=b;b=k<STEPS-1?this.get(b,ON):0}this.end=k}  // the line from here on: always the branch taken last
  follow(b){if(this.get(this.here,ON)!==b)this.put(this.here,ON,b);this.lay(b)}
  /* a stone, laid by this hand. If somebody has played it here before, the line takes that branch; else it is a new board, on the next free page. Says the board */
  play(m,hand=0){const w=this.ways(this.here),old=w.find(b=>this.point(b)===m);if(old){this.follow(old);this.at++;const v=this.get(old,MOVE);if((v|hand)!==v){this.put(old,MOVE,v|hand);this.news.add(old)}return old}
    if(this.count===this.pages||this.at===STEPS-1)return 0;
    const b=this.count++,c=3-this.by(this.here);this.page(b,m|(c===2?WHITE:0)|hand,this.here,w.length?w[0]:b,this.at+1);if(w.length)this.put(w[w.length-1],BESIDE,b);
    this.put(this.here,ON,b);this.line[++this.at]=b;this.end=this.at;return b}
  step(k){this.at=Math.max(0,Math.min(this.end,k))}                                        // L, R, or a jump to a stone beside the board
  /* any board of the whole tree: up from it to the line, and every board on the way learns which branch leads down */
  goto(b){let k=b;while(k){const u=this.get(k,UP);if(this.get(u,ON)!==k)this.put(u,ON,k);k=u}const d=this.get(b,DEEP);this.at=0;this.lay(this.get(0,ON));this.at=d}
  /* the network has read a board: the lead and the chance, then the ideas and whose land. After a new start only the first two are known, from the save, until it has read the board again */
  told(b,lead,chance){lead=lead===UNKNOWN?lead:Math.max(-4095,Math.min(4095,lead));this.news.add(b);this.put(b,LEAD,lead);this.put(b,CHANCE,chance);this.climb(b)}
  saw(b,lead,chance,ideas,land){for(let i=0;i<5;i++)this.put(b,IDEAS+i,ideas[i]??PASS);
    this.spread(b,LAND,land);this.put(b,MOVE,this.get(b,MOVE)|READ);this.told(b,lead,chance)}
  sawOther(b,lead,land){this.put(b,OTHER,Math.max(-4095,Math.min(4095,lead)));this.spread(b,THEN,land);this.put(b,MOVE,this.get(b,MOVE)|BOTH)}
  has(b,what=READ){return!!(this.get(b,MOVE)&what)}
  spread(b,f,land){for(let i=0;i<361;i+=2)this.put(b,f+(i>>1),land[i]&255|(i<360?land[i+1]&255:0)<<8)}
  /* the best that is known from a board on: the one who moves there takes the best for himself. If that changes, it may change for the board before too, and so on up */
  best(b){const up=this.by(b)===2?Math.max:Math.min,all=[this.num(b,LEAD),...this.ways(b).map(w=>this.num(w,BEST))].filter(v=>v!==UNKNOWN);return all.length?up(...all):UNKNOWN}
  climb(b){for(;;){const v=this.best(b);if(v===this.num(b,BEST))return;this.put(b,BEST,v);if(!b)return;b=this.get(b,UP)}}
  land(b,f=LAND){const o=new Int8Array(361);for(let i=0;i<361;i+=2){const w=this.get(b,f+(i>>1));o[i]=w&255;if(i<360)o[i+1]=w>>8}return o}
  ideas(b){return[0,1,2,3,4].map(i=>this.get(b,IDEAS+i))}
  /* what a move gave away, in tenths of a point: against the best that is known from the board before. Never less than nothing */
  gave(b,before=this.num(this.get(b,UP),BEST)){const v=this.num(b,BEST);return v===UNKNOWN||before===UNKNOWN?UNKNOWN:this.by(b)===1?before-v:v-before}
}
return{Memory,PAGE,MOVE,UP,BESIDE,ON,DEEP,LEAD,OTHER,BEST,IDEAS,CHANCE,LAND,THEN,USED,PASS,START,WHITE,READ,BOTH,YOURS,ITS,UNKNOWN,STEPS,BOARDS}
})();
if(typeof module!=="undefined")module.exports=Forks;
