"use strict";
/* LIVE: the page is served on this Mac by "sh design/forks.sh", with the network behind it: any stone can be played, and the computer answers. Else it holds one recorded session, and only its branches can be followed. */
const LIVE=false;
const $=i=>document.getElementById(i),{Play}=Game,F=Forks,P=361,PAGES=F.BOARDS,num=n=>n.toLocaleString("en"),COLS="ABCDEFGHJKLMNOPQRST",name=i=>i===F.PASS?"a pass":COLS[i%19]+(19-(i/19|0)),count=(n,w,many=w+"s")=>`${num(n)} ${n===1?w:many}`,side=c=>c===1?"Black":"White",clip=(v,a,b)=>v<a?a:v>b?b:v;
const raw=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0)).buffer,bytes=s=>new Int8Array(raw(s));
const CHIP=new Uint16Array((PAGES+1)*F.PAGE),WHO={you:1,level:6,given:0,open:6};               // one memory chip, 16 MB. The recorded session: you begin as Black, against level 6. asked: you have laid a stone or changed sides, and the computer owes an answer
let game,m,diary,card,view="board",hand=180,menu=null,note="",step=0,film=0,power=true,broken=0,wrote=0,again=0,asked=false;const part={...View.ALL};
const cv=$("screen"),cx=cv.getContext("2d"),img=cx.createImageData(800,720),pix=new Uint32Array(img.data.buffer);
const shown=c=>side(part.flip?3-c:c);                                                    // the players may have changed places on the screen

/* the recorded session, put into the memory in the order in which it was played, as far as board n, and saved. After it, if you change sides on board 36, comes the other recording: you are White there, and the computer has Black */
let data=[],other=new Map();                                                             // by a board's number: what the network said about it, and which stone of the other recording comes next
function heard(b,row){const[lead,oth,chance,ideas,land,then]=row.slice(-6);data[b]=row;m.saw(b,lead,chance,ideas,bytes(land));m.sawOther(b,oth,bytes(then))}
function more(b){const[up,move]=SESSION[b];if(b){if(m.here!==up)m.goto(up);if(game.play(move)!==b)throw new Error(`board ${b}`)}heard(b,SESSION[b])}
function start(who){game=new Play(PAGES,who,CHIP);m=game.m;asked=false}
let load=n=>{start(WHO);data=[];other=new Map([[OTHER.from,0]]);for(let b=0;b<n;b++)more(b);card=new Save.Card();diary=new Save.Diary(card,game);power=true;broken=0;menu=null;keep()};
const recorded=()=>LIVE||game.who.you!==2?null:OTHER.boards[other.get(m.here)]??null;
function record(row,hand){const i=other.get(m.here),b=game.play(row[0],hand);other.set(b,i+1);heard(b,row)}
function keep(){game.opens();wrote=diary.keep();if(LIVE)store()}

/* ---------------------------------------------------------------- the buttons of the Pocket: the pad, A, B, X, Y, L, R, Select, Start. The button between Select and Start is the Pocket's own
   One rule for each: the pad moves the corners. A: yes, here. B: back; held, bigger steps. X: the other view. Y held: what the computer would do. L, R: back and on in time. Select: the menu. Start: the other side */
const ways=()=>m.ways(m.here).filter(b=>m.point(b)<P),onto=k=>{m.step(k);rest()},step1=k=>{asked=false;onto(k)};
const stops=()=>{const w=new Set(game.scene().places.map(e=>e.k));for(let k=0;k<m.end;k++)if(m.ways(m.line[k]).length>1)w.add(k);return[...w].sort((a,b)=>a-b)};      // where to stop with B held: at a fork, and before a move that gave away much
function rest(){const p=m.at<m.end?m.point(m.line[m.at+1]):recorded()?.[0]??m.point(m.here);hand=p<P?p:hand<0?180:hand}         // the corners go where the line goes on; at its end they stay on the newest stone
const held=new Set(),big=()=>held.has("b"),likes5=()=>held.has("y")&&view==="board"&&!menu&&m.has(m.here)&&!game.over()?m.ideas(m.here).filter(p=>p<P):null;let used=false,came=null;
function pad(dx,dy){if(menu)return choose(dx,dy);const n=big()?6:1,five=likes5();if(view==="tree"){asked=false;for(let i=0;i<n;i++)game.walk(dx,dy);return rest()}
  if(five){hand=five[clip(five.indexOf(hand)+dx+dy,0,five.length-1)];return}hand=clip((hand/19|0)+dy*n,0,18)*19+clip(hand%19+dx*n,0,18)}
const RECORDED="This page holds one recorded session, so only its stones can be played.";
/* a stone by your hand. Where somebody has gone on already you may also lay one for the computer: what if it had answered there? */
function lay(p){const old=m.ways(m.here).some(b=>m.point(b)===p),row=recorded();if(game.over()){note="The game is over. Go back, and try another stone.";return}
  if(!old&&!game.yours&&!m.get(m.here,F.ON)){note=`${shown(game.next())} is next, and that is the computer.`;return}if(!old&&m.count===PAGES){note="The memory is full: 16,383 boards. No new stone can be kept in this game.";return}
  if(!game.allowed(p)){note="The rules do not allow a stone there.";return}if(!old&&!LIVE&&row?.[0]!==p){note=RECORDED;return}
  if(old||LIVE)game.play(p,F.YOURS);else record(row,F.YOURS);asked=true;rest()}
function change(){game.change();asked=true;const w=game.who,it=shown(3-w.you);note=`<b>You are ${shown(w.you)} now, and the computer is ${it}.</b> No stone has moved. `+(view==="tree"?`This is the same maze, seen from ${shown(w.you)}'s side: a way out is a way that ${shown(w.you)} wins.`:game.over()?"":game.yours?`It is your turn. The computer will answer as ${it}.`:game.answer()||recorded()||LIVE?`It is ${it}'s turn, so the computer plays: watch what it does with ${it}'s stones.`:`The computer would now play ${it}'s stone. This page has recorded that from one board only: Change sides, below.`)}
const KEY={l(){if(big())return step1(stops().filter(k=>k<m.at).pop()??0);step1(m.at-1)},r(){if(big())return step1(stops().find(k=>k>m.at)??m.end);const b=view==="board"&&ways().find(b=>m.point(b)===hand);if(b)m.follow(b);step1(m.at+1)},
  left(){pad(-1,0)},right(){pad(1,0)},up(){pad(0,-1)},down(){pad(0,1)},
  a(){if(menu)take();else if(view==="tree")view="board";else lay(hand)},
  b(){if(menu){if(menu.page)Object.assign(menu,{page:0,pick:3});else menu=null}else if(view==="tree"){if(came){m.goto(came.end);step1(came.at)}view="board"}else{const v=m.point(m.here);if(v<P)hand=v}},
  x(){if(view==="board"){came={at:m.at,end:m.line[m.end]};view="tree"}else view="board"},y(){const five=likes5();if(five)hand=five[0];else if(!m.has(m.here))note="The network is still looking at this board."},
  select(){menu=menu?null:{page:0,pick:0,you:game.who.you,level:game.who.open,given:game.who.given}},
  start(){if(menu?.page){menu.pick=3;take()}else{menu=null;change()}}};
const works=k=>power&&(!menu||["left","right","up","down","a","b","select","start"].includes(k))&&!(k==="y"&&view==="tree");
function act(k){stop();step=0;note="";m.begin();KEY[k]();keep();draw()}
/* pressed and let go. The pad, L and R run while they are held: after 17 pictures, then every fourth, as in the game's circuit. B acts when it is let go, unless it was used to make the steps bigger */
const RUN=new Set(["left","right","up","down","l","r"]),again_={};
function down(k){if(held.has(k)||!works(k))return;held.add(k);used=k!=="b";if(k==="b")draw();else act(k);if(RUN.has(k))again_[k]=setTimeout(function go(){if(!held.has(k)||!works(k))return;act(k);again_[k]=setTimeout(go,67)},283)}
function up(k){clearTimeout(again_[k]);if(!held.delete(k))return;if(k==="b"&&!used&&works(k))act("b");else if(power)draw()}
const loose=()=>[...held].forEach(k=>{used=true;up(k)});

/* the menu, behind Select */
const GIVEN=[0,2,3,4,5,6,7,8,9],tries=()=>game.maze().tries.length;
function rows(){const q=menu,c=3-q.you;return q.page?[[3,"YOU",[[10,1,null,q.you===1],[11,2,null,q.you===2]]],[6,"LEVEL",[1,2,3,4,5,6,7,8,9].map(i=>[9+i,c,i,q.level===i])],[9,"HANDICAP",GIVEN.map((n,i)=>[10+i,1,n,q.given===n])],[12,"START"],[16,`THE OLD GAME AND ITS ${count(tries(),"TRY","TRIES")} GO`.replace("TRY GO","TRY GOES"),null,3]]
  :[[3,"CONTINUE"],[6,`PLAY ${shown(3-game.who.you).toUpperCase()}`],[9,"PASS"],[12,"NEW GAME"],[15,"SAVED",null,3],[16,`${count(m.count,"BOARD","BOARDS")}  ${count(tries(),"TRY","TRIES")}`.replaceAll(",",""),null,3]]}
function choose(dx,dy){const q=menu;q.pick=clip(q.pick+dy,0,3);if(!q.page||!dx)return;
  if(q.pick===0)q.you=dx<0?1:2;if(q.pick===1)q.level=clip(q.level+dx,1,game.who.open);if(q.pick===2)q.given=GIVEN[clip(GIVEN.indexOf(q.given)+dx,0,8)]}
function take(){const q=menu;if(q.page){if(q.pick<3){q.pick++;return}menu=null;if(LIVE)fresh({you:q.you,level:q.level,given:q.given,open:game.who.open});else note="On the Pocket the new game would begin now, and the old one would be gone. This page keeps its recorded session.";return}
  if(q.pick===3){Object.assign(q,{page:1,pick:3});return}menu=null;if(q.pick===1)change();if(q.pick===2){view="board";lay(F.PASS)}}

/* the computer's turn. It stays with the answer it has given on this board before; else it thinks, or here on the page the recording knows it */
let soon=0;
function answer(){clearTimeout(soon);if(!power||menu||film||view==="tree"||!game.due(asked))return;const a=game.answer(),row=recorded(),g=game,go=(ms,f)=>{soon=setTimeout(()=>{if(g!==game||!power)return;m.begin();f();asked=false;rest();keep();draw()},ms)};
  if(a)go(450,()=>{m.follow(a);m.step(m.at+1)});else if(row)go(700,()=>record(row,F.ITS));else if(LIVE)think()}

/* off: every word of the memory is rubbish, as after a real switch-on. On: the game comes back from the bytes of the card */
const ON=' <button data-do="power">Switch on</button>',calm=()=>matchMedia("(prefers-reduced-motion:reduce)").matches,show=()=>cv.scrollIntoView({block:"center",behavior:calm()?"auto":"smooth"});
function off(){menu=came=null;asked=false;loose();for(let i=0,s=Math.random()*1e9|1;i<CHIP.length;i++){s^=s<<13;s^=s>>>17;s^=s<<5;CHIP[i]=s}power=false;clearTimeout(again);clearTimeout(soon);note||="Off. Every word of the memory is rubbish now. Only the card knows the game."+ON}
function on(){card=new Save.Card(card.words);const q=Save.Diary.open(card,PAGES,CHIP);({game,diary}=q);m=game.m;power=true;rest();const t=tries();
  note=`<b>${count(q.boards,"board")} and ${count(t,"try","tries")} are back from the card.</b> ${broken===1?`${count(q.mended,"line")} of the first copy ${q.mended===1?"was":"were"} broken and came from the second. `:broken===2?"The second copy was broken, the first one was whole. It is mended. ":""}You stand where you stood. The network looks at this board again, that takes it 1.6 seconds.`;broken=0;if(LIVE)store()}
function switch_(){stop();step=0;note="";m.begin();power?off():on();draw();show()}
/* the battery is pulled while the line of this board is being written: at one of the sectors that belong to it, by chance */
function pull(){if(!power)return;stop();step=0;menu=null;m.begin();const S=Save,all=[m.here*4>>8,S.COVER*4>>8];for(const s of all){diary.dirty.add(s);diary.dirty.add(s+S.COPY/S.SECTOR)}const cut=Math.random()*all.length*2|0;card.cut=cut;diary.keep();
  broken=cut<all.length?1:2;note=`The battery is out. The game was just writing to copy ${broken} of its diary, and 64 lines there are rubbish now. The memory is empty.`+ON;off();draw();show()}
/* after a new start the colours of a board are not there until the network has looked at it again: 0.8 seconds for each side */
function look(){clearTimeout(again);if(LIVE||!power||film||m.has(m.here,F.BOTH))return;const b=m.here,z=data[b]?.slice(-6);if(z)again=setTimeout(()=>{m.begin();if(m.has(b))m.sawOther(b,z[1],bytes(z[5]));else m.saw(b,z[0],z[2],z[3],bytes(z[4]));draw()},810)}

/* ---------------------------------------------------------------- what the page says */
const TINT=c=>c==="Black"?["Orange","blue or violet","azure"]:["Azure","amber or lime","orange"];
function words(s){if(note)return note;const q=s.q,flip=part.flip?-1:1,leads=l=>{const n=View.points(Math.abs(l));return n?`${shown(l>0?1:2)} leads by ${n}.`:"The game is even."};
  if(menu)return menu.page?`One game at a time: a new one takes the place of the old one, with all its tries. ${game.who.open<9?`Levels up to ${game.who.open} are open, the small dots are still closed. A level only says how well the computer plays. Beat it alone, without given stones, and the next one opens.`:"All levels are open."}`:"Select opens the menu, and Select closes it. There is nothing to save by hand: the game writes every stone to the card.";
  if(likes5())return`<b>What the computer would play here as ${shown(q.next)}.</b> The larger the stone, the more it likes it. The pad goes from one to the next, and A lays it. A number: that one has been tried, and gave away so many points.`;
  if(!LIVE&&view==="board"&&other.get(m.here)===OTHER.boards.length){const a=m.num(OTHER.from,F.LEAD),z=q.lead,n=v=>View.points(Math.abs(v));return`<b>${OTHER.boards.length} moves later.</b> ${shown(1)} was ${n(a)} points behind when you changed sides. The computer has made that into ${n(z)} points ${z>0?"ahead":"behind"}. L goes back through it: see what it did with these stones. Or press Start, and you are ${shown(1)} again. Out of 20 such games the computer was ahead again in 15 after 100 moves.`}
  if(view==="tree"){const t=game.maze(),won=t.tries.filter(r=>r.out).length,[lost,ahead,way]=TINT(shown(game.who.you));return`<b>${count(m.count,"board")}, ${count(t.tries.length,"try","tries")}. You are ${shown(game.who.you)}.</b> The game runs from left to right, and every row is one try. ${t.tries.length<2?"Nobody has forked yet, so the whole square is one path.":`${lost} ends are dead ends. Where it is ${ahead}, ${shown(game.who.you)} was still ahead: go back there.`} ${won?`The ${way} row that runs out on the right is the way that beats the computer.`:`There is no way out for ${shown(game.who.you)} yet.`}`}
  let o=game.over()?`<b>The game is over.</b> `:`<b>Move ${m.at+1}, ${shown(q.next)} to play: ${game.yours?"your turn":"the computer's turn"}.</b> `;if(q.lead!==null)o+=(game.over()?`${shown(q.lead>0?1:2)} won by ${View.points(Math.abs(q.lead))}.`:leads(q.lead))+" ";
  const w=q.ways.filter(w=>w.lead!==null),lost=w.filter(w=>View.points(w.p)>1).map(w=>`${name(w.at)} gave away ${View.points(w.p)}`),good=w.filter(w=>View.points(w.p)<2).map(w=>name(w.at)),list=a=>a.length<2?a.join(""):`${a.slice(0,-1).join(", ")} and ${a[a.length-1]}`;
  if(q.ways.length>1)o+=`A fork with ${q.ways.length} branches. ${lost.length?list(lost)+". ":""}${good.length?`${list(good)} gave away nothing.`:"The best move is not among them."}`;else if(w.length)o+=`The stone that was played here, ${name(w[0].at)}, gave away ${lost.length?View.points(w[0].p):"nothing"}.`;
  else if(!game.over()&&s.places.length)o+=`On the left: ${s.places.length===1?"the move":`the ${s.places.length} moves`} that gave away most on the way here.`;
  return o}

/* ---------------------------------------------------------------- the memory: the first 1,280 pages, the whole chip as a bar, the page of this board, and its line in the save */
const ACROSS=64,DOWN=20,CELL=12,chip=$("chip"),kx=chip.getContext("2d"),css=c=>`rgb(${c&255},${c>>8&255},${c>>16&255})`,first=()=>Math.max(0,Math.floor((m.count-1)/ACROSS)-DOWN+1)*ACROSS;
function field(){const D=devicePixelRatio>1.5?2:1;chip.width=768*D;chip.height=272*D;chip.style.aspectRatio="768/272";kx.setTransform(D,0,0,D,0,0);kx.fillStyle="#0e0e0e";kx.fillRect(0,0,768,272)}
function rubbish(){field();for(let i=0;i<ACROSS*DOWN;i++){kx.fillStyle=css(View.shine(CHIP[i*F.PAGE+F.CHANCE]<<24>>24));kx.fillRect(i%ACROSS*CELL,(i/ACROSS|0)*CELL,11,11)}kx.fillStyle="#7f7f7f";kx.fillRect(0,252,768,16);
  $("used").textContent="Rubbish in every page";$("limit").textContent="";for(const i of["ringhead","ring","did","pagehead","page"])$(i).textContent=""}
function memory(q){const w=m.words,at=(b,f)=>w[b*F.PAGE+f]<<16>>16,line=new Set(m.line.slice(0,m.end+1)),base=first();field();
  for(let i=0;i<ACROSS*DOWN;i++){const b=base+i,x=i%ACROSS*CELL,y=(i/ACROSS|0)*CELL;if(b>=m.count){kx.fillStyle="#1f1f1f";kx.fillRect(x,y+4,11,3);continue}kx.fillStyle=css(View.shine(at(b,F.LEAD)===F.UNKNOWN?0:at(b,F.CHANCE)));const wide=line.has(b);kx.fillRect(x,y+(wide?0:3),b+1<m.count&&at(b+1,F.UP)===b?12:9,wide?11:5)}
  const box=(b,c)=>{const i=b-base;if(i<0||i>=ACROSS*DOWN)return;kx.strokeStyle=c;kx.lineWidth=2;kx.strokeRect(i%ACROSS*CELL-1,(i/ACROSS|0)*CELL-1,13,13)};for(const e of q.ways)box(e.b,"#ababab");box(m.here,"#fff");
  const wall=(1024-base)/ACROSS*CELL;if(wall>0&&wall<=DOWN*CELL){kx.fillStyle="#fff";kx.fillRect(0,wall-1.5,768,2)}
  kx.fillStyle="#1f1f1f";kx.fillRect(0,252,768,16);kx.fillStyle="#f1f1f1";kx.fillRect(0,252,Math.max(1,768*m.count/PAGES),16);kx.fillRect(768*1024/PAGES,248,2,24);
  $("used").textContent=`${num(m.count)} pages used of ${num(PAGES)}`;$("limit").textContent="White line: today's limit, 1,024";
  const b=m.here,W=q.ways.map(e=>e.b);$("ringhead").textContent=W.length>1?`This fork, a ring of ${W.length} pages`:W.length?"One way on from here":"Nobody has gone on from here";
  $("ring").textContent=W.length>1?`${W.join(" → ")} → ${W[0]}. Each page names the next branch, the last one the first. Page ${b} names the branch that was taken last: ${at(b,F.ON)}.`:W.length?`Page ${b} names it: ${W[0]}.`:`Page ${b} says 0. The next stone gets page ${num(m.count)}.`;
  const v=w[b*F.PAGE],pts=l=>l===F.UNKNOWN?"not read yet":(l>0?"Black ":l<0?"White ":"")+(Math.abs(l)/10).toFixed(1),marks=new Set(m.wrote.filter(a=>(a/F.PAGE|0)===b).map(a=>a%F.PAGE)),known=at(b,F.LEAD)!==F.UNKNOWN,has=!!(v&F.READ),both=!!(v&F.BOTH),hit=(a,z)=>{for(let i=a;i<=z;i++)if(marks.has(i))return true;return false};
  $("pagehead").textContent=`Page ${num(b)}, from address ${num(b*F.PAGE)}`;
  $("page").innerHTML=[["0",0,0,"the move, and whose hand laid it",(v&511)===F.START?"the first board":`${side(v&F.WHITE?2:1)}, ${name(v&511)}, ${v&F.YOURS?v&F.ITS?"both":"yours":"the computer's"}`],["1",1,1,"the board before",b?at(b,F.UP):"none"],["2",2,2,"the next branch of the same fork",b&&at(b,F.BESIDE)!==b?at(b,F.BESIDE):"it is the only one"],["3",3,3,"the branch taken last from here",at(b,F.ON)||"none yet"],["4",4,4,"moves before it",at(b,F.DEEP)],
    ["5",5,5,"the lead, with the side to move next",pts(at(b,F.LEAD))],["6",6,6,"the lead, if the other side were next",both?pts(at(b,F.OTHER)):"not read yet"],["7",7,7,"the lead with the best that is known",pts(at(b,F.BEST))],["8 to 10",8,10,"the five ideas",has?m.ideas(b).map(i=>i===F.PASS?"pass":name(i)).join(" "):"not read yet"],["11",11,11,"Black's chance to win",known?`${chance(at(b,F.CHANCE))} of 100`:"not read yet"],
    ["16 to 196",16,196,`whose land, if ${side(q.next)} moves next`,has?"361 numbers":"not read yet"],["256 to 436",256,436,`whose land, if ${side(3-q.next)} does`,both?"361 numbers":"not read yet"],["the rest",500,500,"free",`${F.PAGE-F.USED} words`]]
    .map(([a,x,y,t,h])=>`<tr${hit(x,y)?' class="wrote"':""}><td>${a}</td><td>${t}</td><td>${h}</td></tr>`).join("")}
const chance=l=>Math.round((clip(l,-127,127)+127)/2.54),hex=v=>v.toString(16).padStart(4,"0").toUpperCase();
function saved(){const b=m.here,at=b=>[...diary.quick.subarray(b*4,b*4+4)],w=at(b),o=game.who,lead=w[2]<<19>>19;$("linehead").textContent=b?`Line ${num(b)}, the stone you stand on`:"Line 0, the first board";$("line").textContent=w.map(hex).join(" ");$("cover").textContent=at(Save.COVER).map(hex).join(" ");
  $("lineis").textContent=`${b?`The board before it is ${num(w[0]&16383)}. ${side(m.by(b))} played ${name(w[1]&511)}, laid by ${w[2]&8192?w[2]&16384?"both of you":"you":"the computer"}. `:""}${lead===-4096?"The network has not read it yet":`${lead>0?"Black":"White"} leads by ${(Math.abs(lead)/10).toFixed(1)}, and Black wins ${chance(((w[1]>>9)<<1|w[0]>>14&1)<<24>>24)} of 100`}. The last four digits are the check.`;
  $("coveris").textContent=`You stand on board ${num(b)}. You are ${side(o.you)} against level ${o.level}, ${o.given?`${o.given} stones given to Black`:"no stones given"}, and levels up to ${o.open} are open. It is game number ${diary.number}. The last four digits are the check.`;
  $("cardis").textContent=`On the card: ${count(m.count,"line")}, twice. The last button wrote ${wrote?`${count(wrote,"block")} of 512 bytes`:"nothing new"}.`}

/* ---------------------------------------------------------------- one picture */
const B=Object.fromEntries([...document.querySelectorAll("#pocket [data-k]")].map(b=>[b.dataset.k,b])),stuck=new Set();
/* what every button does at this moment */
function does(){const you=shown(3-game.who.you),t=view==="tree",f=big(),n="nothing here";
  return menu?{pad:"up, down: choose. Left, right: change it",a:"take it",b:"back",x:n,y:n,lr:n,select:"closes the menu",start:menu.page?"starts the new game":`the other side: you play ${you}`}
  :{pad:f?"six points at a time":likes5()?"from one idea to the next":t?"along your try; up and down to the others":"moves the corners",a:t?"to the board under the corners":"lays a stone",b:f?"held: bigger steps":t?"back to where you were. Held: bigger steps":"corners to the newest stone. Held: bigger steps",x:t?"the board":"the branching",y:t?n:"held: what the computer would play here",lr:f?"to the last or the next fork or mistake":"a move back, a move on",select:"the menu",start:`the other side: you play ${you}`}}
function draw(){for(const b of $("steps").children)b.setAttribute("aria-pressed",String(+b.dataset.s===step));for(const b of document.querySelectorAll("[data-part]"))b.setAttribute("aria-pressed",String(part[b.dataset.part]));for(const k in B){B[k].classList.toggle("on",held.has(k));B[k].setAttribute("aria-disabled",String(!works(k)))}
  $("power").textContent=power?"Switch off":"Switch on";$("pull").disabled=!power;if(!power){pix.set(View.off());cx.putImageData(img,0,0);$("say").innerHTML=note;for(const c of $("does").rows)c.cells[1].textContent="";rubbish();$("lineis").textContent=$("coveris").textContent="";$("cardis").textContent="The lines lie on the card, all of them twice.";return}
  const s=game.scene();pix.set(menu?View.menu({you:game.who.you,pick:menu.pick,rows:rows(),closed:(k,x)=>menu.page===1&&k===1&&x-9>game.who.open},s.places,s.q,part):view==="tree"?View.branching(game.maze(),s.places,part):View.board(s.q,s.places,hand,part,likes5()));const reads=m.reads,writes=m.wrote.length;cx.putImageData(img,0,0);$("say").innerHTML=words(s);memory(s.q);saved();
  $("mazetaken").textContent=`${num(m.count)} KB now, 1 KB for every board`;$("did").innerHTML=step?"":`Since the last button: ${num(reads)} words read, ${writes?`${num(writes)}${m.wrote.some(a=>(a/F.PAGE|0)===m.here)?', <span class="key" style="background:var(--wrote)"></span>marked in the page':""}`:"none"} written.`;
  const d=does();for(const r of $("does").rows){r.cells[1].textContent=d[r.dataset.r];r.classList.toggle("on",held.has(r.dataset.r))}
  look();answer();document.dispatchEvent(new Event("drawn"))}

/* ---------------------------------------------------------------- steps through the session, and a film of it */
const STEPS=[["17 points behind",37,36],["Go back",37,32],["Try another stone",45,32],["The maze after 11 tries",243,42,true],["The way out",592,311,true],["Change sides",37,36,false,change],["70 moves later",37,36,false,()=>{game.change();for(let r;r=recorded();)record(r);rest()}]];
const stop=()=>{if(film){clearTimeout(film);film=0}};
function go(k){stop();loose();const[,n,at,t,f]=STEPS[k-1];load(n);m.step(at);view=t?"tree":"board";came=null;rest();note="";m.begin();f?.();keep();step=k;draw()}
function grow(){stop();loose();load(1);view="tree";came=null;note="";step=8;let b=1;const still=calm(),t0=performance.now(),next=()=>{const to=still?SESSION.length:Math.min(SESSION.length,1+Math.ceil((performance.now()-t0)/14000*SESSION.length));while(b<to)more(b++);rest();m.begin();film=b<SESSION.length?setTimeout(next,30):0;if(!film)keep();draw()};film=setTimeout(next,0)}
$("steps").innerHTML=STEPS.map(([t],i)=>`<button data-s="${i+1}"><b>${i+1}.</b> ${t}</button>`).join("")+`<button data-s="8">Watch the maze grow</button>`;
$("steps").onclick=e=>{const b=e.target.closest("button");if(!b)return;if(e.detail)b.blur();+b.dataset.s===8?grow():go(+b.dataset.s)};$("pull").onclick=pull;$("power").onclick=switch_;
document.addEventListener("click",e=>{if(e.target.closest("[data-do=power]"))return switch_();const s=e.target.closest("[data-size]");if(s){const big=$("play").classList.toggle("big");s.setAttribute("aria-pressed",String(big));$(big?"pocket":"play").scrollIntoView({block:"start",behavior:calm()?"auto":"smooth"});return}const b=e.target.closest("[data-part]");if(!b||!power)return;part[b.dataset.part]=!part[b.dataset.part];draw()});
/* a finger presses and lets go, and two fingers can do that together. A mouse has only one: with it Y stays down until the next click on it, and so does B after a long press */
for(const k in B){const b=B[k];let t=0;b.onpointerdown=e=>{if(e.button)return;e.preventDefault();if(stuck.delete(k)){up(k);return}b.setPointerCapture(e.pointerId);t=performance.now();down(k)};
  b.onpointerup=b.onpointercancel=e=>{if(!t)return;const long=performance.now()-t>300;t=0;if(e.pointerType==="mouse"&&held.has(k)&&(k==="y"||k==="b"&&long&&!used)){used=true;stuck.add(k);return}up(k)};
  b.onclick=e=>{if(e.detail)return;if(k!=="y"){down(k);up(k)}else if(stuck.delete(k))up(k);else{down(k);stuck.add(k)}}}
const KEYS={ArrowLeft:"left",ArrowRight:"right",ArrowUp:"up",ArrowDown:"down",a:"a",b:"b",x:"x",y:"y",l:"l",r:"r",s:"select",Enter:"start"},key=e=>KEYS[e.key.length===1?e.key.toLowerCase():e.key];
addEventListener("keydown",e=>{const k=key(e);if(!k||e.metaKey||e.ctrlKey||e.altKey||e.key==="Enter"&&e.target.closest?.("button,a"))return;e.preventDefault();if(!e.repeat)down(k)});addEventListener("keyup",e=>{const k=key(e);if(k&&!stuck.has(k))up(k)});addEventListener("blur",()=>{stuck.clear();loose()});
const point=(e,c,w,h)=>{const r=c.getBoundingClientRect();return[(e.clientX-r.left)*w/r.width,(e.clientY-r.top)*h/r.height]},visit=f=>{stop();step=0;note="";asked=false;m.begin();f();rest();keep();draw()};
cv.onclick=e=>{if(!power)return switch_();if(menu)return;const[x,y]=point(e,cv,800,720);if(x<39){const q=game.scene().places[y/38|0];if(q)visit(()=>m.step(q.k));return}
  if(view==="tree"){const t=game.maze(),i=x>760?-1:0;View.branching(t,game.scene().places,part);const c=View.branching.where(Math.min(x,760),y),r=c&&t.tries.find(r=>r.y0<=c.y&&c.y<=r.y1),w=i&&t.tries.find(r=>{const[a,b]=View.branching.rows(r);return a<=y&&y<b});if(w)visit(()=>game.stand(w,w.end));else if(c)visit(()=>game.stand(r,c.b));return}
  if(x>760)return;const c=Math.round((x-58)/38),r=Math.round((y-18)/38),i=r*19+c;if(c<0||c>18||r<0||r>18)return;hand=i;act("a")};
chip.onclick=e=>{if(!power)return;const[x,y]=point(e,chip,768,272),b=first()+(y/CELL|0)*ACROSS+(x/CELL|0);if(y<DOWN*CELL&&b<m.count)visit(()=>m.goto(b))};

/* the colour space, and what its corners mean */
{const c=$("space"),x=c.getContext("2d"),i=x.createImageData(340,340),p=new Uint32Array(i.data.buffer),S=Screen;for(let v=0;v<340;v++)for(let u=0;u<340;u++)p[v*340+u]=S.space(Math.round(127-v*255/339),Math.round(u*254/339-127));x.putImageData(i,0,0);
  const hue=(o,f)=>`<span class="sw" style="background:${css(S.space(o,f))}"></span>`;$("colours").tBodies[0].innerHTML=[[hue(110,110)+"azure","Black's land, and Black's stones shine on it","Black is ahead, and the tries from here won"],[hue(-110,-110)+"orange","White's land and White's stones","White is ahead, and so it ended"],[hue(110,-110)+"violet","Black's land, though White's stones are nearer","Black was ahead here, but the tries from here were lost: go back to this place"],[hue(-110,110)+"lime","White's land, though Black's stones are nearer","White was ahead here, but the tries from here went to Black"],[hue(0,0)+"grey","nobody's","nobody has been there, or the game is even"]]
    .map(([a,b,c])=>`<tr><td>${a}</td><td data-h="On the board">${b}</td><td data-h="In the branching">${c}</td></tr>`).join("")}

/* ---------------------------------------------------------------- the game goes on: only where the network is behind the page */
const CHANCE=[0,3,2.4,1.94,1.69,1.56,1.44,1.31,1.19,0],SAVE="pocket-go-diary";let busy=false,wrong=0,likes={};
/* the computer: how much the network likes each move, and on a lower level some chance added, as src/Levels.hs does it. It passes when it likes that best */
function reply(a){const T=CHANCE[game.who.level];let best=F.PASS,top=-1e9,one=-1e9;for(const[i,v]of a.like){one=Math.max(one,v);const s=v-T*Math.log(-Math.log(Math.random()));if(s>top){top=s;best=i}}return a.passes>=one?F.PASS:best}
async function think(){if(busy||wrong>3||!power)return;const g=game,mem=m,b=mem.here,theirs=!menu&&view==="board"&&g.due(asked)&&!g.answer(),unread=k=>mem.words[k*F.PAGE+F.LEAD]===(F.UNKNOWN&65535);
  if(theirs&&likes[b]){mem.begin();g.play(reply(likes[b]),F.ITS);asked=false;rest();keep();draw();return}
  const at=!mem.has(b)||theirs?b:[...mem.line.slice(0,mem.end+1)].find(unread);if(at===undefined)return;busy=true;
  try{const moves=[];for(let k=at;k;k=mem.words[k*F.PAGE+F.UP])moves.unshift(mem.words[k*F.PAGE]&511);const r=await fetch("look",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({moves,given:g.who.given})});if(!r.ok)throw 0;const a=await r.json();
    if(g===game&&power){likes[at]=a;if(!mem.has(at)){mem.saw(at,a.lead,a.chance,a.ideas,a.land);mem.sawOther(at,a.other,a.then)}keep()}wrong=0}catch{wrong++}
  busy=false;if(g===game&&power){if(wrong>3)note="The network does not answer any more. Start it again: sh design/forks.sh";draw()}else think()}
/* the card of this page is the browser's own store: the bytes of the save, as they are */
function store(){const a=new Uint8Array(card.words.buffer);let s="";for(let i=0;i<a.length;i+=32768)s+=String.fromCharCode(...a.subarray(i,i+32768));try{localStorage.setItem(SAVE,btoa(s))}catch{note="The browser has no room left to keep the save."}}
function wake(){const s=localStorage.getItem(SAVE);if(!s)return false;card=new Save.Card(new Uint16Array(raw(s)));const q=Save.Diary.open(card,PAGES,CHIP);if(!q){unread=true;return false}({game,diary}=q);m=game.m;rest();if(q.lost)note=`${count(q.lost,"board")} of the save could not be read any more. The game goes on without them.`;return true}
let unread=false;
function fresh(who){likes={};start(who);wrote=diary.fresh(game);view="board";hand=180;store()}
if(LIVE){load=(old=>n=>{old(n);likes={}})(load);$("intro").firstChild.textContent="Go to any board and play any stone, as Black or as White: the computer answers, and every try stays. Start from the recorded session, or take a new game from the menu behind Select.";document.addEventListener("drawn",()=>{if(!film)think()});if(wake())draw();else{go(3);if(unread){note="The save could not be read. A new game begins.";draw()}}}
else{go(4);const h=window.claude?.hot;h?.snapshot?.(()=>power?{n:m.count-[...other.keys()].filter(b=>b!==OTHER.from&&b<m.count).length,here:m.here,view}:null);                  // a newer version of the page came while it was open: stay on the same board
  h?.ready?.(d=>{if(d?.n>1&&d.n<=SESSION.length){load(d.n);m.goto(Math.min(d.here,d.n-1));view=d.view==="tree"?"tree":"board";step=0;rest();m.begin();draw()}})}
