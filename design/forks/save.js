/* THE SAVE: a diary of the one game, byte for byte as it lies on the card. One line of 8 bytes for every stone that was ever tried, in the order in which they were played: line 87 is board 87, line 0 the first board.
   Nothing is ever taken back, so a new stone is one more line. The lines before it stay as they are. The very last line is the cover; so there is room for 16,383 boards.

     a line     word 0   the board before it (14 bits), and the lowest bit of Black's chance to win
                word 1   the point (9 bits; 361 a pass, 511 the first board), and the other seven bits of the chance
                word 2   Black's lead in tenths of a point (13 bits; -4096: the network has not read it yet), and whose hand laid the stone: yours (1 bit), the computer's (1 bit)
                word 3   the check: a sum over the number of the game, the number of the line, and the three words
     the cover  word 0   the board you stand on, and the top bit: this is the cover
                word 1   the side you sit on (1 bit), the level (4), stones given (4), the highest open level (4), the kind of diary (3)
                word 2   the number of the game: a new game gets the next one, so the lines of an old game no longer pass their check
                word 3   the check

   The file holds the diary twice, 128 KB and 128 KB: together the size of the Pocket's quick memory, which holds it ready at any moment. The two copies are never written at the same time: first one, then the other.
   Whatever a power cut breaks, it breaks in one copy. When the game is switched on, every line that does not pass its check is read from the other copy. A broken line can pass by luck, one in 65,536. So:
   of every block of 64 lines, first the copy is asked in which nothing is broken; and a line that asks for a point that does not exist, for a stone that the rules do not allow or that is there already, or for one that nobody laid, is refused.
   What is not in here, because it can be had again: the stones (the rules make them from the moves), the order of the branches (the order of the lines), and the colours of a board (the network reads it again: 1.6 s). */
"use strict";
const Save=(()=>{
const F=typeof module!=="undefined"?require("./forks.js"):Forks,G=typeof module!=="undefined"?require("./game.js"):Game;
const LINES=16384,COVER=LINES-1,COPY=LINES*4,SIZE=2*COPY,SECTOR=256,KIND=2,NONE=4096;                                // in words of 16 bits. A card writes 512 bytes at a time
const STEP=Array.from({length:256},(_,b)=>{let c=b<<8;for(let i=0;i<8;i++)c=c<<1&0xffff^(c>>15?0x1021:0);return c}),check=(...w)=>{let c=0xffff;for(const v of w)for(const b of[v>>8&255,v&255])c=c<<8&0xffff^STEP[c>>8^b];return c};      // CRC-16, the high bit first
/* the card: it writes whole sectors. cut: after so many sectors the power goes, in the middle of the next one, and what stands in that sector is anybody's guess */
class Card{
  constructor(words=new Uint16Array(SIZE).fill(0xffff)){this.words=words;this.cut=Infinity;this.sectors=0;this.dead=false}
  write(s,from,rubbish=()=>Math.random()*65536){if(this.dead)return;if(this.cut--<=0){for(let i=0;i<SECTOR;i++)this.words[s*SECTOR+i]=i<SECTOR/2&&rubbish()&1?from[s*SECTOR+i]:rubbish();this.dead=true;return}this.words.set(from.subarray(s*SECTOR,(s+1)*SECTOR),s*SECTOR);this.sectors++}}
class Diary{
  constructor(card,game,number=1){this.card=card;this.quick=new Uint16Array(SIZE).fill(0xffff);Object.assign(this,{game,number,lines:0,dirty:new Set()})}
  line(b){const{m,who}=this.game,read=b!==COVER&&m.num(b,F.LEAD)!==F.UNKNOWN,c=read?m.get(b,F.CHANCE)&255:0,w=b!==COVER?[m.get(b,F.UP)|(c&1)<<14,m.get(b,F.MOVE)&511|c>>1<<9,(read?m.get(b,F.LEAD)&8191:NONE)|m.hands(b)<<1]
    :[0x8000|m.here,who.you-1|who.level<<1|who.given<<5|who.open<<9|KIND<<13,this.number];return[...w,check(this.number,b,...w)]}
  /* put a line into the quick memory, in both copies, if it has changed; the card gets the sectors later */
  put(b){const w=this.line(b);for(const c of[0,COPY])if(w.some((v,i)=>this.quick[c+b*4+i]!==v)){this.quick.set(w,c+b*4);this.dirty.add(c+b*4>>8)}}
  /* after a stone, a step, a reading, or a change of places: what is new goes to the card, the first copy, then the second */
  keep(){const m=this.game.m;for(;this.lines<m.count;this.lines++)this.put(this.lines);for(const b of m.news)this.put(b);m.news.clear();this.put(COVER);const s=[...this.dirty].sort((a,b)=>a-b);this.dirty.clear();for(const k of s)this.card.write(k,this.quick);return s.length}
  /* switched on: what does the card hold? If no cover can be read, a new game has to begin. Its lines could not be told from those that are left of an old one, so first these are wiped, and only then
     does the new diary begin. offered: it is told of every line whose board was tried, and whether it could be made */
  static open(card,pages,words,offered=()=>{}){const w=card.words,good=(c,b,n)=>{const k=c+b*4;return w[k]>>15===(b===COVER?1:0)&&(b===COVER||w[k+2]<32768)&&w[k+3]===check(n??w[k+2],b,w[k],w[k+1],w[k+2])&&(b!==COVER||w[k+1]>>13===KIND)};
    const cover=[0,COPY].find(c=>good(c,COVER));if(cover===undefined){const none=new Uint16Array(SIZE).fill(0xffff);for(let s=0;s<SIZE/SECTOR;s++)if(w.subarray(s*SECTOR,(s+1)*SECTOR).some(v=>v!==0xffff))card.write(s,none);return null}
    const v=w.slice(cover+COVER*4,cover+COVER*4+4),n=v[2],who={you:(v[1]&1)+1,level:v[1]>>1&15,given:v[1]>>5&15,open:v[1]>>9&15},game=new G.Play(pages,who,words),m=game.m,d=new this(card,game,n);let mended=0,b=0;
    const hang=k=>{const up=w[k]&0x3fff,at=w[k+1]&511,lead=w[k+2]<<19>>19,hands=w[k+2]>>1&(F.YOURS|F.ITS);if(b?up>=b||at>F.PASS||!hands:at!==F.START)return false;if(b&&m.here!==up)m.goto(up);const made=!b||game.play(at,hands)===b;offered(b,k,made);if(!made)return false;if(lead!==-NONE)m.told(b,lead,((w[k+1]>>9)<<1|w[k]>>14&1)<<24>>24);return true};
    const first=b=>{let one=false,two=false;for(const z=Math.min(b+64,COVER);b<z;b++){const p=good(0,b,n),q=good(COPY,b,n);one||=q&&!p;two||=p&&!q}return one&&!two?[COPY,0]:[0,COPY]};let order;      // which copy to ask first, for 64 lines at a time
    for(;b<Math.min(COVER,m.pages);b++){if(b%64===0)order=first(b);const c=order.find(c=>good(c,b,n)&&hang(c+b*4));if(c===undefined&&b)break;mended+=c>0&&[0,1,2,3].some(i=>w[b*4+i]!==w[c+b*4+i])}
    let lost=0;for(let k=b+1;k<COVER;k++)lost+=good(0,k,n)&&[0,1,2,3].every(i=>w[k*4+i]===w[COPY+k*4+i]);      // whole lines of this game after the end, the same in both copies: then the one between is broken twice, and the screen has to say so
    m.goto(Math.min(v[0]&0x3fff,m.count-1));d.quick.set(w);d.lines=m.count;for(let k=0;k<m.count;k++)d.put(k);d.keep();      // what was broken in one copy is mended at once, from the other
    return{game,diary:d,mended,lost,boards:m.count}}
  /* a new game takes the place of the old one: the next number, and an empty diary. The old lines may stay, they no longer count */
  fresh(game){this.game=game;this.number=this.number+1&0xffff;this.lines=0;return this.keep()}
}
return{Card,Diary,check,LINES,COVER,COPY,SIZE,SECTOR}
})();
if(typeof module!=="undefined")module.exports=Save;
