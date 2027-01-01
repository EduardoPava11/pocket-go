// The words of real screens, as design/forks/cells.js makes them from the recorded games: boards and mazes for tools/display.py. Usage: node tools/pages.mjs
import{createRequire}from"module";const r=createRequire(import.meta.url),D="../design/forks/",G=r(D+"game.js"),Z=r(D+"session.js"),C=r(D+"cells.js"),bytes=s=>new Int8Array(Uint8Array.from(Buffer.from(s,"base64")).buffer);
export function load(n,at,other=0){const g=new G.Play(2048,{you:1,level:6,given:0,open:6}),m=g.m;for(let b=0;b<n;b++){const[up,move,lead,oth,ch,ideas,land,then]=Z[b];if(b){if(m.here!==up)m.goto(up);g.play(move)}m.saw(b,lead,ch,ideas,bytes(land));m.sawOther(b,oth,bytes(then))}
  if(other){m.goto(Z.other.from);g.change();for(let i=0;i<other;i++){const[move,lead,oth,ch,ideas,land,then]=Z.other.boards[i],b=g.play(move);m.saw(b,lead,ch,ideas,bytes(land));m.sawOther(b,oth,bytes(then))}}if(at!==undefined)m.step(at);return g}
const spot=i=>i<0?[31,31]:[i/19|0,i%19+1];
export function maze(g,name){const q=C.maze(g);return{name,places:[...q.c],own:[...q.land],then:[...q.land],you:spot(q.you),when:[31,0],white:g.who.you===2}}
export function board(g,name,hand,ideas=null){const q=C.board(g,ideas),s=g.scene().q;return{name,places:[...q.c],own:[...s.own],then:[...s.then],you:spot(hand),when:[q.when,0],white:g.who.you===2}}
if(process.argv[1].endsWith("pages.mjs")){const at=(...a)=>load(...a),first=at(37,36),i=first.m.ideas(first.m.here);
  process.stdout.write(JSON.stringify([maze(at(37,30),"maze_first_try"),maze(at(243,42),"maze_eleven_tries"),maze(at(592,311),"maze_way_out"),board(at(243,42),"board_at_a_fork",16*19+4),board(first,"board_ideas",i[0],i),board(at(592,undefined,70),"board_other_side",180)]))}
