// Holds the game's program (src/Maze.hs) to its model (design/forks/pocket.js). Made-up players press the Pocket's buttons, a made-up network answers, and whenever nothing moves any more, both must show the same:
// the board's 399 places and the two sides beside it, or the 1,024 tiles of the map; the land with either side next, the corners; and every word of the two memory chips that is not only a note of how the map is laid out.
//   node tools/maze.mjs <the program's words> [first player] [how many] [buttons]      the program alone, on a small emulator of the machine "Walker"
//   node tools/maze.mjs <the program made from the Verilog> ...                        the circuit: machine, rules, the network's ear and the memory chips' wires (test/console.cpp)
//   ... [buttons] [boards already in the maze] [network]                               (then it is played in the model alone and put into the memory); and with "network" KataGo itself answers, and every board that it is given must be exactly KataGo's own picture of it (tools/network.py)
//   RING=7 node tools/maze.mjs ...                                                     room for seven thoughts only, so that the oldest make room all the time (the program alone)
import{createRequire}from"node:module";import{execFileSync,spawn}from"node:child_process";import fs from"node:fs";import os from"node:os";import path from"node:path";
const home=path.dirname(path.dirname(new URL(import.meta.url).pathname)),require=createRequire(import.meta.url),F=require(home+"/design/forks/forks.js"),G=require(home+"/design/forks/game.js"),{Pocket,KEYS,surely}=require(home+"/design/forks/pocket.js");
const P=361,N=19,NOTES=16383,RING=F.SECOND+F.BOARDS,s20=v=>v<<12>>12,given=n=>new G.Play(2,{given:n}).board(0).g,NAMED=960,name=Object.fromEntries("count at end you level open given view menu pick hand stand asking askedFor looks frames old holds spent still flash stale dirty moved fire dx dy cameAt cameEnd you_ level_ given_ tries heard aloft ring".split(" ").map((n,i)=>[n,NAMED+i]));

/* the machine, step for step as src/Walker.hs does it, and around it what src/Console.hs gives it: the rules, the network's ear, the screen */
const page=()=>({places:new Uint32Array(399),rows:new Uint8Array(1440),tiles:new Uint32Array(1024)});
export class Machine{
  static rubbish(){const a=new Uint32Array(2*16384*256);for(let i=0;i<a.length;i++)a[i]=Math.random()*2**32;return new Uint16Array(a.buffer)}
  constructor(words,pages){this.code=words;this.r=new Int32Array(32);this.mem=new Int32Array(1024).map(()=>Math.random()*2**20-2**19);this.pages=pages??Machine.rubbish();this.thought=new Set();this.pc=0;this.pile=[];this.next=0;this.steps=0;
    this.ticks=this.slowest=0;this.frame=0;this.buttons=0;this.seen=0;this.shown=page();this.painted=page();this.wait=null;this.scene={you:0,when:0,flags:0,view:0};this.told={you:0,when:0,flags:0,view:0};this.news=[[],[]];this.pair=0;this.land=null;this.told_=0;
    this.answer=null;this.fresh=0;this.ranked=0;this.rest=null;this.g=null;this.refused=0;this.look=0}
  /* until the program has nothing left to do in this round, after it has seen the last picture begin */
  round(){this.rest=null;const f=this.frame,t=this.ticks;for(let n=0;;n++){this.step();if(this.rest&&this.seen===f){this.slowest=Math.max(this.slowest,this.ticks-t);return this.rest}if(n>4e7)throw new Error("it does not come to an end at "+this.pc)}}
  /* a new picture of the screen begins */
  picture(){if(this.wait!==null){if(this.wait)[this.shown,this.painted]=[this.painted,this.shown];this.scene={...this.told};this.wait=null}this.frame=this.frame+1&255}
  step(){const i=this.code[this.pc],op=i>>15,d=i>>10&31,a=i>>5&31,b=i&31,ten=i<<22>>22,r=this.r,after=this.pc+1;this.pc=after;this.steps++;this.ticks+=op>9&&op<14?17:op===24?7:op===14||op===25||op===26?4:3;r[0]=0;let x=r[a],y=r[b];const put=v=>{if(d)r[d]=s20(v)};
    switch(op){
    case 0:put(x+y);break;case 1:put(x-y);break;case 2:put(x&y);break;case 3:put(x|y);break;case 4:put(x+(b<<27>>27));break;case 5:put(x&b);break;case 6:put(x<<b);break;case 7:put(x>>b);break;case 8:put(ten);break;case 9:put(r[d]<<10|i&1023);break;
    case 10:put(this.page(x,b)<<16>>16);break;case 11:this.store(x,b,r[d]);break;case 12:put(this.page(x,this.next)<<16>>16);this.next=this.next+1&511;break;case 13:this.store(x,this.next,r[d]);this.next=this.next+1&511;break;
    case 14:put(this.mem[x+b&1023]);break;case 15:this.mem[x+b&1023]=r[d];break;
    case 16:if(r[d]===0)this.pc=after+ten;break;case 17:if(r[d]!==0)this.pc=after+ten;break;case 18:if(r[d]<0)this.pc=after+ten;break;case 19:if(r[d]>=0)this.pc=after+ten;break;
    case 20:this.pc=i&4095;break;case 21:this.pile.push(after);if(this.pile.length>4)throw new Error("too deep");this.pc=i&4095;break;case 22:this.pc=this.pile.pop();break;
    case 23:if(d===31)this.next=x&511;else this.give(d,x,y);break;case 24:put(this.ask(b,x));break;case 25:put(this.code[x&4095]);break;case 26:put(this.mem[i&1023]);break;case 27:this.mem[i&1023]=(i&1023)===name.ring&&r[d]===F.Memory.ring?0:r[d];break;default:throw new Error("no such step "+op)}}
  // a page that no board and no thought has yet is never read, and nothing is ever written beside a page's own words. The last page of the first chip holds a number for each turn
  page(b,w){if(b===NOTES?w>510:w>436||!(b>=F.SECOND?this.thought.has(b):b>=0&&b<this.mem[name.count]))throw new Error(`page ${b} word ${w} is nobody's, read at ${this.pc}`);return this.pages[b*512+w]}
  store(b,w,v){if(b===NOTES?w>510:w>436||!(b>=F.SECOND?b<RING:!b||b>0&&b<=this.mem[name.count]))throw new Error(`page ${b} word ${w} is nobody's, written at ${this.pc}`);if(b>=F.SECOND)this.thought.add(b);this.pages[b*512+w]=v&65535}
  give(p,a,b){a&=0xfffff;switch(p){
    case 0:this.refused=0;if(a===0){this.g={g:given(b),ko:-1};this.side=b?2:1}else if(a<3){const m=b>>5===31?F.PASS:(b>>5)*N+(b&31),q=G.put(this.g,this.side,m);if(q){this.g=q;this.side=3-this.side}else this.refused=1}else{this.look=a-2;this.fresh=0;this.thinks=this.mem[name.askedFor];this.whose=(this.side===1)===(a===3)}break;
    case 1:this.free();this.painted.places[(a>>5)*21+(a&31)]=b&0xfffff;break;case 2:this.wait=!!a||this.wait===true;break;case 3:this.told.you=a;this.told.when=b;break;case 4:this.told.flags=a;break;
    case 5:for(const[n,v]of[a,b].entries()){this.news[n][2*this.pair]=v<<24>>24;this.news[n][2*this.pair+1]=v<<16>>24}this.pair++;break;case 6:this.news[0][a]=this.news[1][a]=b<<24>>24;break;
    case 7:this.land={own:this.news[0].slice(0,P),then:this.news[1].slice(0,P),from:(a>>5)*N+(a&31)};this.pair=0;this.told_++;break;case 8:this.rank();break;case 9:this.rest={open:a,still:b};break;case 10:this.free();if((a&1023)>719||b>3)throw new Error(`row ${a} of a side, ${b}`);this.painted.rows[(a>>10)*720+(a&1023)]=b;break;
    case 11:this.free();this.painted.tiles[b>>10&1023]=(a&0xfffff)*1024+(b&1023);break;case 12:this.told.view=b*2**18+(a&0x3ffff);break;default:throw new Error("nobody hears "+p)}}
  free(){if(this.wait!==null)throw new Error(`it paints on a page that has not been shown, at ${this.pc}`)}
  // ranking and counting go over the board once, and what they have found stays, also when the network speaks for the other side
  rank(){const{likes,pass,owns}=this.answer,g=this.g.g,five=[...likes.keys()].filter(i=>this.can(i)).sort((i,j)=>likes[j]-likes[i]||i-j).slice(0,5);this.five=five;this.passes=+(!five.length||likes[five[0]]<pass);this.counts=[1,-1].map(w=>{const k=this.whose?w:-w;return owns.reduce((n,o,i)=>n+(g[i]?o*k>0:o*k>256),0)});this.chosen=this.choose(five);this.ranked=1}
  can(i){return!!G.put(this.g,this.side,i)}
  line(y,c){let v=0;const g=this.g.g;for(let x=0;x<N;x++)if(g[y*N+x]===c)v|=1<<x;return v}
  ask(p,x){const A=this.answer;switch(p){
    case 0:this.seen=this.frame;return this.frame;case 1:return this.buttons;case 2:return 1|this.refused<<1;case 3:return this.fresh|this.ranked<<1;case 4:return this.line(x,1);case 5:return this.line(x,2);
    case 6:return this.five[x]??P;case 7:return this.chosen;case 8:return this.passes;
    case 9:return this.counts[x];
    case 10:{const f=x&256?v=>~surely(v):surely,i=2*(x&255);return(f(A.owns[i])&255|(i<360?f(A.owns[i+1])&255:0)<<8)<<16>>16}
    case 11:return A.lead;case 12:return A.win-A.loss;case 13:return surely(x);case 14:return+(this.wait!==null);default:throw new Error("nobody answers "+p)}}
  /* the look of the network is over */
  answered(a){this.answer=a;this.look=0;this.fresh=1;this.ranked=0}
}
/* the same, but it is the circuit: a program made from the Verilog, played through two pipes */
export class Circuit{
  constructor(program){fs.accessSync(program,fs.constants.X_OK);const dir=fs.mkdtempSync(path.join(os.tmpdir(),"maze-")),a=dir+"/in",b=dir+"/out";execFileSync("mkfifo",[a,b]);this.child=spawn(program,[a,b],{stdio:"inherit"});this.to=fs.openSync(a,"w");this.back=fs.openSync(b,"r");this.dir=dir;this.buttons=0;this.wait=null;this.look=0;this.steps=0;this.slowest=0}
  send(...v){fs.writeSync(this.to,Buffer.from(Int32Array.from(v).buffer))}
  hear(bytes){const b=Buffer.alloc(bytes);let n=0;while(n<bytes){const k=fs.readSync(this.back,b,n,bytes-n);if(!k)throw new Error("the circuit has stopped");n+=k}return b}
  after(){const v=new Int32Array(this.hear(16).buffer.slice(0,16));this.rest={open:v[0],still:v[1]};this.wait=v[2]?true:null;this.look=v[3]?v[0]&3||-1:0;return this.rest}
  round(){if(this.rest_){this.rest_=false;return this.rest}this.send(2);return this.after()}
  picture(){this.send(1,this.buttons);this.after();this.rest_=true}
  answered(a){this.send(3,a.pass,a.win,a.loss,a.lead,...a.likes,...a.owns);this.after();this.rest_=true}
  /* what it shows, and the pages of its maze and of its thoughts */
  fetch(n,k){this.send(4,n,k);const words=399+1440+1024+4+722+2,size=4*words+(n+k)*1024,b=this.hear(size),v=new Int32Array(b.buffer.slice(b.byteOffset,b.byteOffset+4*words));let at=0;const take=n=>v.subarray(at,at+=n);this.shown={places:Uint32Array.from(take(399)),rows:Uint8Array.from(take(1440)),tiles:Uint32Array.from(take(1024))};
    const[you,when,flags,view]=take(4);this.scene={you,when,flags,view:view>>>0};this.land={own:[...take(P)],then:[...take(P)],from:take(1)[0]};this.slowest=this.ticks=take(1)[0];
    const all=new Uint16Array(b.buffer.slice(b.byteOffset+4*words,b.byteOffset+size));this.pages=new Uint16Array((F.SECOND+k)*512);this.pages.set(all.subarray(0,n*512));this.pages.set(all.subarray(n*512),F.SECOND*512)}
  given(){this.send(5);return this.hear(22*P+38)}
  end(){try{this.send(0)}catch{}fs.closeSync(this.to);fs.closeSync(this.back);fs.rmSync(this.dir,{recursive:true})}
}
/* until nothing goes on by itself: only the network, or a button */
export function settle(m,most=400){for(let n=0;n<most;n++){const r=m.round();if(r.still===16&&m.wait===null&&r.open<4&&!r.open===!m.look)return n;m.picture()}throw new Error("no rest")}
/* a button that stays down for so many pictures, and how often the pad, L and R go on then: at once, after 17 pictures, then every fourth */
export function hold(m,k,n){m.buttons=KEYS[k];for(let i=0;i<n;i++){m.picture();m.round()}m.buttons=0;m.picture();m.round();return n<18?1:2+(n-18>>2)}
export function press(m,k,held=0){for(const b of[held,held|KEYS[k],held|KEYS[k],held,0].filter((b,i)=>held||i!==0)){m.buttons=b;m.picture();m.round()}}

const same=(what,a,b)=>{if(a.length!==b.length)throw new Error(`${what}: ${a.length} for ${b.length}`);for(let i=0;i<b.length;i++)if(a[i]!==b[i])throw new Error(`${what} ${i}: ${a[i]} (0x${(a[i]>>>0).toString(16)}) for ${b[i]} (0x${(b[i]>>>0).toString(16)})`)};
export function compare(m,p,held=0){const w=p.screen(held),at=([r,c])=>r<<5|c;same("corners, and what is shown",[m.scene.you,m.scene.when,m.scene.flags],[at(w.you),992,+w.white|+w.thinks<<1|+!!w.tiles<<2]);
  if(w.tiles){same("how the map is looked at",[m.scene.view],[w.view]);same("tile",m.shown.tiles,w.tiles);return}
  same("place",m.shown.places,w.c);same("row of a side",m.shown.rows,w.rows);same("land",m.land.own,w.land.own);same("land if the other side were next",m.land.then,w.land.then);
  // the news of a board is told once, while you stand on it or on the first board after it: it comes from a stone between the two. While a button is held, you pass many of them
  const of=2*w.land.of+p.m.has(w.land.of,F.BOTH);if(w.land.ahead)same("news from",[m.land.from],[w.land.from]);
  else if(p.told_!==of||p.toldIn!==p.g){const s=[];for(let b=p.m.here;;b=p.m.get(b,F.UP)){const v=p.m.point(b);s.push(v<P?v:180);if(b===w.land.of||!b)break}if(!p.held&&!s.includes(m.land.from))throw new Error(`news from ${m.land.from}, not from ${s}`)}p.told_=of;p.toldIn=p.g}
/* the words of the maze, and of the thoughts. What nobody has read yet is rubbish, and point 361 stands alone in its word */
export function pagesSame(m,p){const a=m.pages,b=p.words,one=(q,known)=>{for(let w=0;w<437;w++)if(known(w)){const only=w===212||w===436?255:65535;if((a[q*512+w]^b[q*512+w])&only)throw new Error(`page ${q} word ${w}: ${a[q*512+w]} for ${b[q*512+w]}`)}},land=w=>w>=F.LAND&&w<213;
  for(let q=0;q<p.m.count;q++){const f=p.m.get(q,F.MOVE),read=f&F.READ,lead=p.m.num(q,F.LEAD)!==F.UNKNOWN;one(q,w=>w<F.CHANCE||w===F.CHANCE&&lead||read&&(w>=F.IDEAS&&w<=F.NEXT||w>=F.AHEAD&&w<F.AHEAD+5||land(w))||w>=F.THEN&&f&F.BOTH)}
  for(let i=p.m.began??0;i!==p.m.turn;i=(i+1)%F.Memory.ring)one(F.SECOND+i,w=>[F.MOVE,F.UP,F.LEAD,F.CHANCE].includes(w)||w>=F.IDEAS&&w<=F.NEXT||land(w))}

const clip=(v,a,b)=>v<a?a:v>b?b:v;
/* a made-up network: its leads wander along the game, and now and then it passes. To the same question it always gives the same answer. It is fond of a few points, as a real one is: so the same stone is thought of on many boards */
const FOND=[60,66,72,174,180,186,288,294,300,41,79,281,319,23,337,100];
export function answers(roll,rare=5){const z=s=>{let v=0;for(let i=0;i<6;i++)v+=roll(1000)/1000-.5;return v*s};let game=null,said;
  return(p,much)=>{if(game!==p.g){game=p.g;said=new Map()}const q=p.asked,key=q?[q.b,p.looks,q.v].join():Symbol();if(said.has(key))return said.get(key);
    const up=!q?F.UNKNOWN:p.looks===3?p.m.num(q.b,F.LEAD):q.b?p.m.num(p.m.get(q.b,F.UP),F.LEAD):F.UNKNOWN,black=!q||(p.g.next(q.b)===1)===(p.looks===1);let l=(up===F.UNKNOWN?z(120):up)+z(much);if(!roll(9))l=z(700);if(!roll(60))l=z(60000);
    l=Math.round(clip(black?l:-l,-32768,32767));const d=Math.round(clip(l*.9+z(60),-1200,1200)),a=roll(3)?300:2500,A={pass:roll(rare)?-20000:20000,likes:Int32Array.from({length:P},()=>roll(roll(20)?4000:40)-2000),owns:Int32Array.from({length:P},()=>Math.round(clip(z(a)+(roll(4)?0:(roll(2)*2-1)*256),-32768,32767))),win:d>>1,loss:(d>>1)-d,lead:l};
    if(roll(3))for(const i of FOND)A.likes[i]+=roll(4000);said.set(key,A);return A}}

/* KataGo itself. It is told how the board came about, and what the circuit has shown; it says whether that is right, and what it thinks */
export class Network{
  constructor(){const dir=fs.mkdtempSync(path.join(os.tmpdir(),"network-")),a=dir+"/in",b=dir+"/out";execFileSync("mkfifo",[a,b]);this.child=spawn("python3",[home+"/tools/network.py",a,b],{stdio:"inherit"});this.to=fs.openSync(a,"w");this.back=fs.openSync(b,"r");this.dir=dir;this.asked=0}
  ask(p,given){const m=p.m,line=[];for(let k=p.asked.b;k;k=m.get(k,F.UP))line.unshift(m.point(k));if(p.looks===3)line.push(p.asked.v);const q=Buffer.from(JSON.stringify({line,given:p.g.who.given,other:p.looks===2,alone:!given}));const n=Buffer.alloc(4);n.writeInt32LE(q.length);fs.writeSync(this.to,Buffer.concat([n,q,given??Buffer.alloc(0)]));
    const r=Buffer.alloc(1454);let k=0;while(k<r.length){const i=fs.readSync(this.back,r,k,r.length-k);if(!i)throw new Error("the network has stopped");k+=i}this.asked++;const v=new Int16Array(r.buffer.slice(r.byteOffset,r.byteOffset+1454));
    if(v[0])throw new Error(`the network was not given the board of ${line.length} moves as KataGo sees it: ${v[0]} numbers are other`);return{pass:v[1],likes:Int32Array.from(v.subarray(2,363)),owns:Int32Array.from(v.subarray(363,724)),win:v[724],loss:v[725],lead:v[726]}}
  end(){fs.closeSync(this.to);fs.closeSync(this.back);fs.rmSync(this.dir,{recursive:true})}
}

/* a big maze, played in the model alone and then put into the machine's memory: far more boards than anybody plays in a test */
export function grown(p,roll,boards,long){const g=p.g,m=p.m;let lead=0,left=0;while(m.count<boards){
    if(!left){const b=roll(m.count);m.goto(b);m.step(m.get(b,F.DEEP));left=roll(8)?1+roll(long>>2):long;lead=m.num(b,F.LEAD);if(lead===F.UNKNOWN)lead=0}
    left--;if(m.at>=long||g.over()){left=0;continue}const v=roll(50)?roll(P):F.PASS;if(!g.allowed(v))continue;const n=m.count,b=g.play(v,[F.YOURS,F.ITS,F.YOURS|F.ITS][roll(3)]);if(!b)break;if(b!==n)continue;
    if(roll(12)){lead=clip(lead+roll(81)-40,-900,900);m.told(b,lead,clip(Math.round(lead*.4),-128,127))}if(m.get(b,F.UP)&&g.over(b)&&m.num(b,F.LEAD)===F.UNKNOWN&&roll(3))m.told(b,roll(400)-200,0);
    // on some boards of yours the network has been, and the computer has read on from there: so better stones hang on the map
    if(!roll(5)&&g.next(b)===g.who.you&&!g.over(b)){if(lead!==m.num(b,F.LEAD))continue;const land=SOME[roll(SOME.length)],five=[];while(five.length<5){const v=roll(4)?FOND[roll(FOND.length)]:roll(P);if(!roll(40))break;if(!five.includes(v)&&g.allowed(v))five.push(v)}m.saw(b,lead,clip(lead>>2,-128,127),five,land,five[0]??F.PASS);
      for(let k=0;k<five.length;k++)if(roll(3)){const c=g.next(b),q=G.put(g.board(b),c,five[k]),then=five.filter(v=>G.put(q,3-c,v));m.think(b,F.AHEAD+k,five[k],clip(lead+roll(161)-80,-900,900),0,then,land,then[roll(5)]??F.PASS)}}}}
const SOME=[3,50,90].map(n=>Int8Array.from({length:P},(_,i)=>(i*n)%200-100));
export function into(m,p){const q=p.m,v=(k,x)=>m.mem[name[k]]=x;m.pages.set(p.words.subarray(0,q.count*512));for(let i=0;i<F.BOARDS;i++){const a=(F.SECOND+i)*512;if(p.words[a]&F.READ){m.pages.set(p.words.subarray(a,a+512),a);m.thought.add(F.SECOND+i)}}m.mem.set(q.line.subarray(0,q.end+1));
  for(const[k,x]of Object.entries({count:q.count,at:q.at,end:q.end,you:p.g.who.you,level:p.g.who.level,open:p.open,given:p.g.who.given,hand:p.hand,stand:-1,asking:0,askedFor:-1,looks:0,stale:1,dirty:1,heard:-1,aloft:0,ring:q.turn}))v(k,x);p.told_=null;p.asking=false;p.looks=0;p.asked=null}

if(process.argv[1]===new URL(import.meta.url).pathname){
  const[,,words,from="0",many="20",buttons="300",size="0",who=""]=process.argv,net=who==="network"?new Network():null,chip=!words.endsWith(".txt"),few=F.Memory.ring=+(process.env.RING??F.BOARDS),code=chip?null:Int32Array.from(fs.readFileSync(words,"utf8").trim().split("\n"),Number),t0=Date.now(),sum={};let steps=0;
  for(let seed=+from;seed<+from+ +many;seed++){let s=seed*7919+13|1;const roll=n=>{s^=s<<13;s^=s>>>17;s^=s<<5;return(s>>>0)%n},m=chip?new Circuit(words):new Machine(code),p=new Pocket(chip?page=>m.pages[page*512+F.CHOICE]:()=>m.last),made=net?p=>net.ask(p,m.given()):answers(roll,seed%4===3?2:5),much=[20,60,200][seed%3],log=[];
    m.choose=five=>{const a=roll(6)?five[roll(five.length)]:[...Array(P).keys()].filter(i=>m.can(i))[roll(3)];return m.last=a??P};
    let n=0;const count=k=>sum[k]=(sum[k]??0)+1,check=(held=0)=>{settle(m);if(chip)m.fetch(p.m.count+2,p.m.turn+2);p.alone();same("what the network looks at",[m.look],[chip?p.looks:p.looks===3?1:p.looks]);compare(m,p,held);const t=p.view&&!p.menu?m.shown.tiles:null;if(t){count("maps");if(t.some(v=>v%1024>>2))count("with better stones");if(p.aloft)count("on one of them")}else if(held&&p.screen(held).land.ahead)count("looked ahead")};
    // the network has answered. What the computer's level takes then is for the model to hear from the machine
    const said=()=>{const a=made(p,much);m.answered(a);settle(m);if(chip)m.fetch(p.m.count+2,p.m.turn+2);p.told(a);count("answer")};
    const act=(k,held=0)=>{press(m,k,held);if(held===KEYS.y)p.key("y");p.key(k,held)};
    // the corners go to a point by the pad: six points at a time, then one
    const to=i=>{for(const[a,b,u,v]of[[p.hand/N|0,i/N|0,"up","down"],[p.hand%N,i%N,"left","right"]]){let d=b-a;while(d){const big=Math.abs(d)>5;act(d<0?u:v,big?KEYS.b:0);d-=Math.sign(d)*(big?6:1)}}};
    try{check();
      if(+size){said();check();p.m.began=p.m.turn=seed%2||few<F.BOARDS?0:F.BOARDS-1-roll(200);grown(p,roll,+size,[60,300,510][seed%3]);if(roll(2))p.m.turn=p.m.began;      // as if the ring of thoughts had gone round: the next ones take the pages of those that are there
        p.rest();into(m,p);check()}
      for(;n<+buttons;n++){
        if(m.look&&roll(8)){said();log.push("answer");check();continue}
        const q=roll(100);let k,held=0;
        // a pass through the menu, most often after the computer's; and a new game, with other choices
        if(!p.menu&&(q===99||!roll(3)&&p.m.point(p.m.here)===F.PASS&&!p.g.over()&&p.g.yours)){for(const k of["select","a"])act(k);log.push("pass");count("pass");check();continue}
        if(!p.menu&&(q===98&&!roll(3)||p.g.over()&&!roll(6))&&(!+size||!roll(8))){for(const k of["select","down","down","a","up"])act(k);for(let i=roll(9);i--;)act(["left","right","right","right","up","down"][roll(6)]);while(p.menu.pick<3)act("down");act("a");log.push("new game");count("new game");check();continue}
        if(q<30&&!p.view&&!p.menu){const five=p.m.has(p.m.here)?p.m.ideas(p.m.here).filter(v=>v<P):[],i=five.length&&roll(3)?five[roll(five.length)]:roll(P);log.push("to "+i);to(i);k="a"}
        else if(p.menu)k=["down","down","up","a","a","left","right","b","select","start"][roll(10)];
        else k=["l","l","l","l","r","r","up","down","left","right","up","down","b","x","x","y","select","start","a"][roll(19)];
        // held down: after the first step it stands still long enough for the network to be asked
        if(!p.menu&&["l","r","up","down","left","right"].includes(k)&&!roll(6)){const n=1+roll(40),often=hold(m,k,n);log.push(`${k} held for ${n}`);count("held");p.key(k);if(often>1)p.alone(true);for(let i=1;i<often;i++)p.key(k);p.held=true;check();p.held=false;continue}
        if(!p.menu&&k!=="b"&&k!=="y"&&roll(4)===0)held=KEYS.b;else if(!p.menu&&!p.view&&k!=="y"&&roll(4)===0)held=KEYS.y;
        const name=(held===KEYS.b?"B+":held===KEYS.y?"Y+":"")+k;log.push(name);count(name);act(k,held);check();
        if(!p.view&&!p.menu&&roll(4)===0){m.buttons=KEYS.y;m.picture();m.round();p.key("y");log.push("y shown");count("y shown");check(KEYS.y);
          for(let i=roll(5);i--;){if(m.look&&roll(3)){said();log.push("answer")}else{const k=["left","right","right","down"][roll(4)];m.buttons=KEYS.y|KEYS[k];m.picture();m.round();m.buttons=KEYS.y;m.picture();m.round();p.key(k,KEYS.y);log.push(k)}check(KEYS.y)}m.buttons=0;m.picture();m.round()}       // the five ideas, as long as Y is held
        if(n%50===49)pagesSame(m,p)}
      pagesSame(m,p);count("players");if(net)sum.network=net.asked;sum.boards=(sum.boards??0)+p.m.count;sum.over=(sum.over??0)+[...Array(p.m.count).keys()].filter(b=>p.g.over(b)).length;sum.open=Math.max(sum.open??0,p.open);sum.longest=Math.max(sum.longest??0,p.m.end);sum.given=(sum.given??0)+(p.g.who.given>0);sum.slowest=Math.max(sum.slowest??0,m.slowest);steps+=m.steps
    }catch(e){if(process.env.LOOK){if(!m.mem)m.mem=[];const w=b=>`${b}: move ${p.m.point(b)}${p.m.by(b)===1?"b":"w"} up ${p.m.get(b,1)} on ${p.m.get(b,3)} beside ${p.m.get(b,2)} deep ${p.m.get(b,4)} lead ${p.m.num(b,5)} chance ${p.m.num(b,8)} best ${p.m.num(b,7)} hands ${p.m.hands(b)>>12}`;console.log({you:p.g.who,view:p.view,menu:p.menu,at:p.m.at,end:p.m.end,here:p.m.here,hand:p.hand,looks:p.looks,asked:p.asked,due:p.due(),over:p.g.over()});for(let b=0;b<Math.min(p.m.count,60);b++)console.log(w(b));console.log("machine",Object.entries(name).map(([k,i])=>k+" "+m.mem[i]).join(", "),"line",[...m.mem.slice(0,m.mem[962]+1)].join(" "))}
      console.log(`player ${seed}, button ${n}: ${log.slice(-12).join(", ")}\n  ${e.stack.split("\n").slice(0,4).join("\n  ")}`);process.exitCode=1;break}finally{if(chip)m.end()}}
  net?.end();console.log(JSON.stringify(sum),`${(steps/1e6).toFixed(0)} million steps, the longest round ${(sum.slowest*13.47e-6).toFixed(1)} ms, ${((Date.now()-t0)/1000).toFixed(1)} s`,process.exitCode?"FAIL":"PASS")}
