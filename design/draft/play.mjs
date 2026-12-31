// Whole games against the draft, through its buttons only, switched off and on again in the middle:   node design/draft/play.mjs [games] [seed] [file to keep them in]
import fs from "fs"; import vm from "vm"; import path from "path"; import {fileURLToPath} from "url";
const here=path.dirname(fileURLToPath(import.meta.url)),src=fs.readFileSync(process.env.PAGE||here+"/draft.html","utf8").split("<script>")[1].split("</script>")[0],url="http://127.0.0.1:"+(process.env.PORT||8783);
const GAMES=+(process.argv[2]||4);let s=+(process.argv[3]||1);const rnd=()=>{s=(s*48271)%2147483647;return s/2147483647},nap=ms=>new Promise(r=>setTimeout(r,ms));
const NAMES=["up","down","left","right","a","b","x","y","l","r","select","start"];let bad=0,good=0;const is=(what,ok,more="")=>{if(ok)good++;else{bad++;if(bad<25)console.log("WRONG:",what,more)}};
async function on(store){                                                 // switch it on, with what was kept
  const el=()=>({textContent:"",className:"",dataset:{},classList:{toggle(){}},getContext:()=>({createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),putImageData(){}})}),els={},M=Object.create(Math);M.random=rnd;const off=[];
  const box={document:{getElementById:i=>els[i]??=el(),querySelectorAll:()=>NAMES.map(k=>({...el(),dataset:{k}}))},addEventListener:(k,f)=>{if(k==="pagehide")off.push(f)},setInterval(){},setTimeout,console,Math:M,localStorage:{getItem:k=>store[k]??null,setItem:(k,v)=>store[k]=v},fetch:(u,o)=>fetch(url+u,o)};
  vm.createContext(box);vm.runInContext(src,box);const js=t=>vm.runInContext(t,box),run=n=>{for(let i=0;i<n;i++)js("frame()")};await nap(120);
  vm.runInContext(`function way(to){const from=hand,w=[[from,null,null]],was=new Set([from]);for(let k=0;k<w.length;k++){if(w[k][0]===to){const o=[];for(let q=w[k];q[1]!==null;q=w[q[1]])o.push(q[2]);hand=from;return o.reverse()}
    for(const b of[0,1])for(const[dx,dy]of[[0,-1],[0,1],[-1,0],[1,0],[-1,-1],[1,-1],[-1,1],[1,1]]){hand=w[k][0];bowl=false;const x=hand%N+dx,y=(hand/N|0)+dy;if(x<0||y<0||x>18||y>18)continue;b?held.add("b"):held.delete("b");pad(dx,dy,false);held.delete("b");if(!was.has(hand)){was.add(hand);w.push([hand,k,[b?"b":0,dx<0?"left":dx?"right":0,dy<0?"up":dy?"down":0].filter(Boolean)])}}}hand=from;return null}`,box);
  const press=(...k)=>{k.forEach(q=>js(`held.add("${q}")`));run(1);k.forEach(q=>js(`held.delete("${q}")`));run(1)};
  const until=async(t,ms=15000)=>{for(let i=0;i<ms/8;i++){run(1);if(js(t))return true;await nap(8)}is("never came: "+t,false,js("JSON.stringify([place,now&&now.cur,now&&now.due,bowl])"));return false};
  return{js,run,press,until,off:()=>off.forEach(f=>f()),store}}
const picture=g=>g.js("(()=>{const w=[0,0,0,0,0];for(const v of pix)w[Math.min(v,4)]++;return w})()"),SEE="JSON.stringify([place,now.cur,now.depth(),level,side,now.level,now.you,now.nodes.length,[...now.board().g].join(''),now.board().took,now.line(),all().map(g=>g&&[g.name,g.ended,g.given,g.nodes.length,g.marks.map(m=>[m.at,m.was,m.done])])])";
let store={},kept=[],switched=0,presses=0,stones=0,slow=0;let g=await on(store);
for(let k=0;k<GAMES;k++){
  const white=k%2;g.js(`place="board";open=9`);g.press("start");const line=n=>{for(let q=0;q<9&&g.js("row")!==n;q++)g.press("down")},turn=(what,to)=>{for(let q=0;q<20&&g.js(what)!==to;q++)g.press(g.js(what)<to?"right":"left")};
  line(1);if(g.js("side")!==1+white)g.press("right");line(2);const lv=1+Math.floor(rnd()*9);turn("level",lv);line(3);const gv=process.env.GIVEN?+process.env.GIVEN:[0,0,2,3,4,5,6,7,8,9][Math.floor(rnd()*10)];turn("given",gv);
  g.press("a");if(g.js("sure"))g.press("a");is("a new game",g.js("[place,now.nodes.length<=2,now.you,now.level,now.given].join()")===["board",true,1+white,lv,gv].join(),g.js("[place,now.nodes.length,now.you,now.level,now.given].join()"));
  if(rnd()<.7){g.off();g=await on(store);switched++}                         // off before the first stone, too
  for(let m=0;m<420;m++){
    if(!await g.until("(now.over()&&now.ended)||(now.mover()===now.you&&!!seen()&&!now.due&&!now.over())"))break;if(g.js("now.ended"))break;
    const c=picture(g);is("four shades only",c[4]===0&&c.reduce((a,b)=>a+b)===576000);
    if(rnd()<.04){const a=g.js(SEE);g.off();const h=await on(store);await h.until("!!seen()");const b=h.js(SEE);is("switched off and on: the same game",a===b,"\n   "+a.slice(0,150)+"\n   "+b.slice(0,150));g=h;switched++}
    if(rnd()<.05&&g.js("now.depth()")>4){const at=g.js("now.cur"),b=g.js("[...now.board().g].join('')");const n=1+Math.floor(rnd()*4);for(let q=0;q<n;q++)g.press("l");for(let q=0;q<n;q++)g.press("r");is("back and on again: the same board",g.js("now.cur")===at&&g.js("[...now.board().g].join('')")===b);await g.until("!!seen()&&!now.due")}
    const to=g.js(`(()=>{const a=seen();if(a.passes)return PASS;const l=now.level;now.level=4;const m=choose(a);now.level=l;return m})()`),d=g.js("now.depth()");
    if(to===-1){for(let q=0;q<19&&!g.js("bowl");q++)g.press("right")}else{const w=g.js(`way(${to})`);is("a way there",!!w);if(!w)break;for(const q of w)g.press(...q);presses+=w.length;stones++;is("on the point",g.js("hand")===to)}
    const t=Date.now();g.press("a");is("the stone is played",g.js("now.depth()")>=d+1);await g.until(`now.depth()>=${d+2}||now.over()`);slow=Math.max(slow,Date.now()-t)}
  is("the game ends and is counted",g.js("now.ended&&['WON','LOST'].includes(now.name)"));const n=picture(g);is("four shades at the end",n[4]===0);
  kept.push(JSON.parse(g.js("JSON.stringify({you:now.you,level:now.level,given:now.given,name:now.name,margin:result(now),moves:now.path().map(i=>[now.nodes[i].c,now.nodes[i].m]),board:[...now.board().g].join(''),took:now.board().took,marks:now.marks.length})")));
  const e=kept.at(-1);console.log(`game ${k+1}: you ${e.you===1?"black":"white"}, level ${e.level}, ${e.given} stones given, ${e.moves.length} moves, ${e.name.toLowerCase()}, black by ${e.margin}, ${e.marks} mistakes kept`);if(process.argv[4])fs.writeFileSync(process.argv[4],JSON.stringify(kept))}
/* the tightest moment: you are White, and it goes off before the computer's first stone, or just after */
for(const early of[true,false]){g.js(`menu();row=1;side=2;given=0;open=9;level=5`);g.press("a");if(g.js("sure"))g.press("a");if(!early)await g.until("now.depth()===1");g.off();g=await on(store);is("White, off before the first stone: the computer still begins",await g.until("now.depth()===1&&now.mover()===2&&now.you===2&&place==='board'",6000));switched++}
/* then a player who presses anything */
const N0=+(process.env.WILD||30000);let told=0;const down=new Set();for(let i=0;i<N0;i++){const k=NAMES[Math.floor(rnd()*12)];if(down.has(k)||down.size>2||rnd()<.5){const q=[...down][Math.floor(rnd()*down.size)];if(q){down.delete(q);g.js(`held.delete("${q}")`)}}else{down.add(k);g.js(`held.add("${k}")`)}
  try{g.run(1)}catch(e){is("wild presses",false,e.message);told++;if(told>5)break}
  if(i%50===0)await nap(4);if(i%500===0){const c=picture(g);is("wild: four shades only",c[4]===0);is("wild: the cursor is on the board",g.js("hand>=0&&hand<361&&row>=0&&row<5&&level>=1&&level<=open&&open<=9&&given!==1&&given>=0&&given<10"));is("wild: two games and at most twelve pieces",g.js("games().length<=2&&spare.length<=12&&all().includes(now)"));is("wild: every game can be played from its start",g.js("all().filter(Boolean).every(q=>q.nodes.every((n,i)=>!i||put(q.board(n.p),n.c,n.m)!==null))"))}
  if(i%700===699){for(const q of down)g.js(`held.delete("${q}")`);down.clear();g.run(2);g.off();const a=g.js("kept()"),h=await on(store);is("wild: switched off and on, the same games",a===h.js("kept()"));g=h;switched++}}
console.log(`${kept.length} whole games, ${stones} stones, ${(presses/stones).toFixed(2)} presses to a point, ${switched} times switched off and on, ${N0} wild sixtieths of a second, longest answer ${slow} ms; both games and the mistakes: ${Math.round(store["go-two"].length/1024)} KB as the draft writes it, ${JSON.parse(store["go-two"]).book.filter(Boolean).map(q=>q.nodes.length).join(" and ")} boards`);
console.log(`${good} right, ${bad} wrong`);console.log(bad?"FAIL":"PASS");process.exit(bad?1:0);
