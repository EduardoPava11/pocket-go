// The words of real screens, as design/forks/cells.js makes them from the recorded games: boards and the menu for tools/display.py. Usage: node tools/pages.mjs
import{createRequire}from"module";const r=createRequire(import.meta.url),D="../design/forks/",G=r(D+"game.js"),Z=r(D+"session.js"),C=r(D+"cells.js"),bytes=s=>new Int8Array(Uint8Array.from(Buffer.from(s,"base64")).buffer);
export function load(n,at,other=0){const g=new G.Play(2048,{you:1,level:6,given:0,open:6}),m=g.m;for(let b=0;b<n;b++){const[up,move,lead,oth,ch,ideas,land,then]=Z[b];if(b){if(m.here!==up)m.goto(up);g.play(move)}m.saw(b,lead,ch,ideas,bytes(land));m.sawOther(b,oth,bytes(then))}
  if(other){m.goto(Z.other.from);g.change();for(let i=0;i<other;i++){const[move,lead,oth,ch,ideas,land,then]=Z.other.boards[i],b=g.play(move);m.saw(b,lead,ch,ideas,bytes(land));m.sawOther(b,oth,bytes(then))}}if(at!==undefined)m.step(at);return g}
const spot=i=>i<0?[31,31]:[i/19|0,i%19+1];
/* look: Y is held, and the corners are on this one of the five ideas. What the recorded game has gone on to is known, as if it had been read ahead */
export function board(g,name,hand,look=-1){const m=g.m,s=g.scene().q,ideas=m.ideas(m.here),pages=ideas.map(p=>m.ways(m.here).find(w=>m.point(w)===p)??0),q=C.board(g,look<0?null:{ideas,pages,on:look}),a=look<0?0:pages[look],own=a?[...m.land(a)]:[...s.own];
  return{name,places:[...q.c],own,then:a?own:[...s.then],you:spot(look<0?hand:ideas[look]),when:[31,0],white:g.who.you===2,rows:[...q.rows]}}
export function menu(g,name,page=1){const s=g.scene().q,q=C.menu({page,you:2,level:4,given:0},g.who,g.m.tries());return{name,places:[...q.c],own:[...s.own],then:[...s.then],you:[page===1?7:4,2],when:[31,0],white:g.who.you===2}}
/* for tools/axioms.py: boards of the recorded tries, from both seats, and what the game itself knows of them; each with the next turn of its try, another board, and the same board with one thing changed: the owner of a point, the price of a
   turn, the place of the corners */
function axioms(n=36){const g=load(592),m=g.m,F=r(D+"forks.js"),ends=[];for(let b=1;b<592;b++)if(!m.ways(b).length)ends.push(b);let seed=7;const any=k=>{seed=(seed*1103515245+12345)%2147483648;return(seed>>8)%k};
  const shot=(end,turn,change)=>{m.goto(end);m.step(turn);const p=m.point(m.here),q=board(g,"",p<361?p:180),leads=[];for(let k=0;k<=m.end;k++)leads.push(m.num(m.line[k],F.LEAD));
    return{...q,facts:{leads,at:m.at,you:g.who.you,stones:[...g.board().g]},changed:change}};
  return Array.from({length:n},(_,i)=>{const end=i%3?591:ends[any(ends.length)];m.goto(end);const t=i%6===1?m.end-1-any(80):any(m.end),v=any(361),a=shot(end,t,v),b=shot(end,t+1),other=shot(ends[any(ends.length)],any(28)),land={...a,own:a.own.map((l,k)=>k===v?l>0?l-90:l+90:l)};
    m.goto(end);const k=m.line[any(t+1)],old=m.num(k,F.LEAD);m.put(k,F.LEAD,old+(any(2)?60:-60));const price=shot(end,t);m.put(k,F.LEAD,old);const h=any(361),hand={...a,you:spot(h)};if(i%2)g.change();return[a,b,other,land,price,hand]})}
if(process.argv[2]==="axioms")process.stdout.write(JSON.stringify(axioms()));
else if(process.argv[1].endsWith("pages.mjs")){const at=(...a)=>load(...a),fork=at(243,42),other=at(592,undefined,70),late=at(592,200),k=fork.m.ideas(fork.m.here).findIndex(p=>fork.m.ways(fork.m.here).some(w=>fork.m.point(w)===p));
  process.stdout.write(JSON.stringify([board(fork,"board_at_a_fork",16*19+4),board(fork,"board_looking_ahead",0,Math.max(0,k)),board(other,"board_other_side",180),board(late,"board_on_a_stone",late.m.point(late.m.here)),menu(fork,"menu"),menu(fork,"menu_new_game",2)]))}
