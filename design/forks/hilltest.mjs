// Walks over the map of the game (hill.js) on the recorded games, from both seats, with every button on every turn. Usage: node design/forks/hilltest.mjs
import{createRequire}from"module";import{load}from"../../tools/hills.mjs";const r=createRequire(import.meta.url),H=r("./hill.js"),F=r("./forks.js");let bad=0;const fail=(...w)=>{if(bad++<12)console.log("WRONG:",...w)},key=q=>q.b+","+q.k;
/* how much of the number on each stone of your way no other tile covers. What does not belong to your way cannot hide them ("near" in src/Hill.hs) */
const inside=(x,y)=>{const k=x<32?x:63-x;return y>=0&&y<160&&k>=31-2*y},spots=[];for(let y=3;y<19;y+=3)for(let x=20;x<44;x+=3)spots.push([x,y]);
function look(h){const me=h.me,all=[...h.cells.values()].filter(q=>q.k<0&&Math.abs(q.u-me.u)<=12).map(q=>({q,c:h.floor(q)[0],d:h.floor(q)[1],z:H.up(h.lead(q.b)),near:h.near(q,me)})),out=[];
  for(const a of all){if(a.q.side||!a.q.b||!h.line.has(a.q.b))continue;const over=all.filter(b=>b.d>a.d&&b.d-a.d<14&&Math.abs(b.c-a.c)<=1&&(!a.near||b.near)).map(b=>[32*(b.c-a.c),16*(a.d-b.d)-a.z+b.z]);
    out.push([a.q,spots.filter(([x,y])=>!over.some(([c,z])=>x-c>=0&&x-c<64&&inside(x-c,y+z))).length/spots.length])}return out}
for(const[n,you,steep]of[[37,1],[243,1],[592,1],[592,2],[243,1,7],[592,2,11]]){const g=load(n,undefined,you),m=g.m;
  // the recorded games are even ones. With stones given the lead falls and jumps much more: here it goes from one end of the ruler to the other within so many turns
  if(steep)for(let b=0;b<n;b++)m.put(b,F.LEAD,Math.round(700*Math.cos(3.1416*m.get(b,F.DEEP)/steep))&0xffff);
  let on=null,twice=0,seen=0,half=0,least=1,mine=1,steps=0;const stand=q=>{on=H.stand(g,q)},turn=b=>m.get(b,F.DEEP);
  const put=H.Hill.prototype.put,build=()=>{H.Hill.prototype.put=function(u,v,q){if(this.cells.has(u*4096+v+2048))twice++;put.call(this,u,v,q)};const h=new H.Hill(g,on);H.Hill.prototype.put=put;return h};
  const plan=h=>[...h.cells].map(([at,q])=>at+":"+key(q)+(q.side?"s":"")).sort().join(" ");stand({b:0,k:-1});const first=build(),same=plan(first),lanes=Math.max(...[...first.cells.values()].map(q=>q.v))+1;
  // a board lies on its turn. The best stone goes straight on, and a board where ways part reaches as far as they lie, without a gap
  for(let b=0;b<n;b++){const q=first.cell(b);if(!q){fail("no tile for",b);continue}if(q.u!==turn(b))fail("not on its turn",b,q.u);const kids=first.kids(b);if(!kids.length)continue;if(first.cell(kids[0]).v!==q.v)fail("the best stone does not go straight on at",b);
    const far=Math.max(...kids.map(k=>first.cell(k)?.v??0));for(let v=q.v+1;v<=far;v++){const s=first.cells.get(q.u*4096+v+2048);if(!s||s.b!==b||!s.side)fail("a gap beside",b,"in lane",v)}}
  const todo=[{b:0,k:-1}],been=new Set(["0,-1"]),hung=new Set(),visit=t=>{steps++;if(!been.has(key(t))){been.add(key(t));todo.push(t)}};
  while(todo.length){const p=todo.pop();stand(p);const h=build(),me=h.me;if(!me){fail("no tile at",p);continue}if(plan(h)!==same)fail("the map is another one, seen from",p);for(const q of h.cells.values())if(q.k>=0&&h.line.has(q.b))hung.add(key(q));
    const shown=[...h.cells.values()].filter(q=>q.k<0||h.line.has(q.b)).map(q=>h.floor(q)+"");if(new Set(shown).size!==shown.length)fail("two things on one place of the screen, seen from",p);
    for(const[q,part]of look(h)){seen++;least=Math.min(least,part);if(part<.6)half++;if(q===me)mine=Math.min(mine,part)}
    // one arrow, and the number that the circuit counts out for the stone over it is its turn. And the arrow stands on the screen
    const q=h.tiles(),here=[...q.tiles].map((w,i)=>w&2?i:-1).filter(i=>i>=0),c=here[0]>>5,d=2*(here[0]&31)+(c&1);if(here.length!==1)fail(here.length,"arrows at",p);else if(q.first+(c+d>>1)!==turn(p.b))fail("wrong number at",p,q.first+(c+d>>1));
    const at=h.spot(me),x=400+at[0]-h.eye[0],y=208+at[1]-h.eye[1];if(x<64||x>736||y<40||y>656)fail("you stand off the screen at",p,x,y);
    // the pad: there and back again. Better stones hang only on the way that you are on: so the way back can lead over one that was not there before, and from another way it leads to the stone that the better one hangs behind. Right and left stop only where something was decided, and never jump over such a turn
    for(const[dx,dy]of[[1,0],[-1,0],[0,-1],[0,1]]){const t=h.go(dx,dy);if(!t)continue;stand(t);const a=new H.Hill(g,on);if(!a.me){fail("no tile after",p,dx,dy);stand(p);continue}let back=a.go(-dx,-dy);if(dy){if(p.k<0&&back?.k>=0){stand(back);back=new H.Hill(g,on).go(0,-dy)}if(!back||key(back)!==key(p)&&!(p.k>=0&&back.b===h.kids(p.b)[0]))fail("up and down do not match at",p,t,back)}
      if(dx&&p.k<0){if(h.decided(p.b)&&(!back||key(back)!==key(p)))fail("right and left do not match at",p,t,back);for(let u=turn(p.b)+dx;u!==turn(t.b);u+=dx){const b=m.line[u],o=m.get(b,F.UP);if(m.ways(o).length>1||[...hung].some(k=>k.startsWith(o+",")))fail("jumped over turn",u,"from",p)}}
      stand(p);visit(t)}
    // L and R: one turn
    if(p.k<0)for(const s of[-1,1]){const u=turn(p.b)+s;if(u>=0&&u<=m.end)visit({b:m.line[u],k:-1})}}
  for(let b=0;b<n;b++)if(!been.has(b+",-1"))fail("no button leads to",b);for(const k of hung)if(!been.has(k))fail("no button leads to the better stone",k);
  if(twice)fail(twice,"tiles on top of another");if(mine<1)fail("your own number is hidden",mine);if(!steep&&(least<.45||half>.02*seen))fail("hidden numbers:",half,"of",seen,"and one",least);
  console.log(`${n} boards, you are ${you===1?"Black":"White"}${steep?", a steep game":""}: ${lanes} lanes, ${been.size} places, ${hung.size} of them better stones that nobody tried, ${steps} ways between them; your own number is always free, and of ${half} of ${seen} others less than 60 of 100 can be seen`)}
console.log(bad?"FAIL":"PASS");process.exit(bad?1:0);
