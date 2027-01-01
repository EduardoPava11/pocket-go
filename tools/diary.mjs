// Holds the save's circuit (src/Diary.hs) to the page's own save (design/forks/save.js). Made-up players play, the power goes while the card is written, bits turn over, and lines turn up that pass their
// check and still cannot be: everything the game asks the diary, and everything the diary has to tell, is written down, and test/diary.cpp plays it to the Verilog.
// Usage: node tools/diary.mjs <the program made from the Verilog> <a folder for the orders> [first player] [how many] [full: the whole file, 16,383 boards]
import{createRequire}from"node:module";import{execFileSync}from"node:child_process";import fs from"node:fs";import path from"node:path";
const home=path.dirname(path.dirname(new URL(import.meta.url).pathname)),require=createRequire(import.meta.url),F=require(home+"/design/forks/forks.js"),G=require(home+"/design/forks/game.js"),S=require(home+"/design/forks/save.js");
const[,,program,folder,from="0",many="40",full]=process.argv,o=[];let seed;const roll=n=>{seed^=seed<<13;seed^=seed>>>17;seed^=seed<<5;return(seed>>>0)%n};
const IMAGE=1,ASK=2,TELL=3,SAME=4,ask={Open:1,Taken:2,Refused:3,Fresh:4,Keep:5,Save:6,Written:7},told={Cover:1,Blank:2,Offer:3,Opened:4,Give:5,Saved:6};
const asks=(k,b=0,w=[0,0,0])=>o.push(ASK,ask[k],b,...w.slice(0,3)),tells=(k,b=0,w=[0,0,0],answer=0)=>o.push(TELL,told[k],b,...w.slice(0,3),answer);
const image=w=>{const l=[];w.forEach((v,i)=>v!==0xffff&&l.push(i,v));o.push(IMAGE,l.length/2);for(const v of l)o.push(v)},same=w=>{let h=2166136261;for(const v of w)h=Math.imul(h^v,16777619);o.push(SAME,h>>>0)};
// the page's diary, and everything it does is written down
class Written extends S.Diary{
  put(b){if(!this.silent)asks("Keep",b,this.line(b));super.put(b)}
  keep(){const n=this.card.gave=[];const r=super.keep();asks("Save");for(const s of n)tells("Give",s,undefined,ask.Written);tells("Saved");if(!this.silent)same(this.quick);return r}
  fresh(game){asks("Fresh");return super.fresh(game)}
}
class Card extends S.Card{write(s,from,luck=()=>roll(65536)){(this.gave??=[]).push(s);super.write(s,from,luck)}}
const pages=new Uint16Array(S.COVER*F.PAGE),play=who=>new G.Play(S.COVER,who,pages);
function open(card){image(card.words);asks("Open");const w=card.words.slice(),good=c=>{const k=c+S.COVER*4;return w[k]>>15&&w[k+1]>>13===2&&w[k+3]===S.check(w[k+2],S.COVER,w[k],w[k+1],w[k+2])},c=[0,S.COPY].find(good);
  if(c===undefined){const some=w.some(v=>v!==0xffff);card.gave=[];if(S.Diary.open(card,S.COVER,pages))throw Error("a game without a cover");for(const s of card.gave)tells("Give",s,undefined,ask.Written);tells("Blank",0,[0,0,+some]);same(card.words);return null}
  tells("Cover",0,[...w.slice(c+S.COVER*4,c+S.COVER*4+3)]);const at=o.length;
  // the last steps of the page's opening (every line once more, the cover, the card) the circuit does by itself, but for the cover: that the game asks for
  let r;const lines=[];class Late extends Written{put(b){if(this.over||b===S.COVER)super.put(b);else{this.silent=true;super.put(b);this.silent=false}}
    keep(){if(!this.over){this.over=true;tells("Opened",this.game.m.count);this.spot=o.length}return super.keep()}}
  r=Late.open(card,S.COVER,pages,(b,k,made)=>{tells("Offer",b,[...w.slice(k,k+3)],made?ask.Taken:ask.Refused)});
  const two=BigInt(r.mended)<<14n|BigInt(r.lost),i=r.diary.spot-7;o[i+3]=Number(two>>32n);o[i+4]=Number(two>>16n&65535n);o[i+5]=Number(two&65535n);return r}
const said=()=>roll(9)?[roll(8191)-4095,roll(256)-128]:[F.UNKNOWN,0];
function step(g){const m=g.m,q=roll(20);if(q<12){for(let i=0;i<30;i++){const p=roll(40)?roll(361):F.PASS;if(g.allowed(p)){const b=g.play(p,[F.YOURS,F.ITS,F.YOURS|F.ITS][roll(3)]);if(b&&roll(6)){const[l,c]=said();if(l!==F.UNKNOWN)m.told(b,l,c)}break}}}
  else if(q<17)m.step(m.at+[-1,1,-9,9][roll(4)]);else if(q<18)g.change();else if(q<19)m.goto(roll(m.count));else m.told(m.here,...(()=>{const[l,c]=said();return l===F.UNKNOWN?[5,1]:[l,c]})())}
// a line with a right check that still cannot be: the maze or the diary itself has to refuse it. And the breaks that chance brings too seldom: a true line with a bit that no line has; and one with another
// lead, that passes its check, among others that do not: there only the other copy knows
function lie(w,n,lines){const c=roll(2)*S.COPY,b=roll(Math.min(lines+2,S.COVER)),k=c+b*4,true3=[...w.slice(k,k+3)],q=roll(8);if(q>4){const v=true3.map((x,i)=>q===7&&i===0||q===6&&i===2?x|0x8000:q===5&&i===2?x^64:x);v.forEach((x,i)=>w[k+i]=x);w[k+3]=S.check(n,b,...v);if(q===5)w[c+(b^1)*4+3]^=5;return}
  const v=[[roll(16384),roll(65536),roll(32768)],[Math.max(0,b-1-roll(3)),roll(512),1<<13|4096],[b,roll(361),1<<13|4096],[Math.max(0,b-1),362+roll(149),1<<13],[Math.max(0,b-1),roll(361),4096]][q];
  if(roll(2))w[k+3]=S.check(n,b,...v);v.forEach((x,i)=>w[k+i]=x)}
const did={players:0,cuts:0,blank:0,lies:0,bits:0,boards:0,mended:0,lost:0};
for(let p=+from;p<+from+ +many;p++){seed=p*7919+13;did.players++;let g=play({you:1+roll(2),level:1+roll(9),given:roll(4)?0:2+roll(8),open:9}),card=new Card(),d=new Written(card,g,1);
  if(!roll(4))card.words.forEach((_,i)=>card.words[i]=roll(65536));                                      // a card with rubbish instead of a file
  let r=open(card);if(r)throw Error("rubbish was read as a game");did.blank++;d.silent=false;d.keep();
  for(let life=0;life<3;life++){const steps=10+roll(life?90:240);for(let i=0;i<steps;i++){step(g);if(!roll(3))d.keep()}
    if(!roll(4)){g=play({you:1+roll(2),level:1+roll(9),open:9});d.fresh(g)}
    const w=card.words;if(roll(3)){step(g);step(g);card.cut=roll(4);d.keep();did.cuts++}
    const n=d.number;for(let i=roll(3)?0:1+roll(6);i;i--){w[roll(roll(3)?g.m.count*4:S.COPY)+roll(2)*S.COPY]^=1<<roll(16);did.bits++}
    for(let i=roll(3)?0:1+roll(4);i;i--){lie(w,n,g.m.count);did.lies++}
    if(!roll(12))for(const c of[0,S.COPY].slice(0,1+roll(2)))w[c+S.COVER*4+roll(4)]^=1<<roll(16);        // the cover
    const next=new Card(w);r=open(next);card=next;
    if(!r){did.blank++;g=play({open:9});d=new Written(card,g,1);d.keep();continue}
    g=r.game;d=r.diary;did.mended+=r.mended;did.lost+=r.lost;did.boards=Math.max(did.boards,g.m.count)}}
if(full){seed=99;const g=play({open:9}),card=new Card(),d=new Written(card,g,1);open(card);d.silent=true;while(g.m.count<S.COVER){const at=g.m.count;for(let i=0;i<40&&g.m.count===at;i++){const p=roll(361);if(g.allowed(p))g.play(p,F.YOURS)}if(g.m.count===at||g.m.at>220)g.m.goto(roll(g.m.count));}
  // nobody waits for the 16,383 questions: the file is made here, and the circuit opens it, once as it is, once with a broken last line, once with a line broken in both copies
  for(let b=0;b<S.COVER;b++)S.Diary.prototype.put.call(d,b);S.Diary.prototype.put.call(d,S.COVER);card.words.set(d.quick);
  for(const hurt of[[],[S.COVER*4-3],[S.COVER*4-3,S.COPY+S.COVER*4-3],[9000*4,S.COPY+9000*4+2]]){const w=d.quick.slice();hurt.forEach(i=>w[i]^=1);const r=open(new Card(w));did.boards=Math.max(did.boards,r.game.m.count);did.lost+=r.lost;did.mended+=r.mended}}
const file=path.join(folder,`diary_${from}${full?"_full":""}.bin`);fs.writeFileSync(file,Uint32Array.from(o));
let out;try{out=execFileSync(program,[file],{encoding:"utf8"})}catch(e){out=e.stdout||String(e)}fs.rmSync(file,{force:true});
console.log(JSON.stringify(did).replace(/"/g,"")+"\n"+out.trim());
