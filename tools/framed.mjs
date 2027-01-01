// The second half of tools/frame.py: what stood on the screen of the whole chip, held to the model of the game (design/forks/pocket.js). The same buttons, and KataGo's own answers to as many looks as the chip has had.
// Usage: node tools/framed.mjs words.json
import{createRequire}from"node:module";import fs from"node:fs";import path from"node:path";import{Network}from"./maze.mjs";
const home=path.dirname(path.dirname(new URL(import.meta.url).pathname)),require=createRequire(import.meta.url),{Pocket,KEYS}=require(home+"/design/forks/pocket.js"),F=require(home+"/design/forks/forks.js");
const{kept,chosen}=JSON.parse(fs.readFileSync(process.argv[2],"utf8")),net=new Network(),P=361;let p,held=0,looks=0,bad=0;
if(!Object.keys(chosen).length)console.log("THE RUN IS NOT OVER: which stones the computer's level chose is written down at its end. After the computer's first stone the words below cannot be right");
const begin=()=>{p=new Pocket(page=>chosen[page]);held=0;p.alone()};begin();      // which of its ideas the computer's level took stands in the chip's memory: that is a matter of chance
const same=(what,a,b)=>{let d=0;for(let i=0;i<b.length;i++)if((a[i]??0)!==b[i]){if(!d)console.log(`  ${what} ${i}: ${a[i]} for ${b[i]}`);d++}bad+=d;return d};
for(const{number,page,done}of kept){
  for(const[k,v]of done){
    if(k==="new"){begin();continue}
    if(k==="look"){p.told(net.ask(p,null));looks++;p.alone()}
    if(k==="keys"){const mod=v&(KEYS.y|KEYS.b);for(const[name,bit]of Object.entries(KEYS))if(v&bit&&!(held&bit)&&name!=="b")p.key(name,mod&~bit);held=v;p.alone()}}
  const w=p.screen(held),at=([r,c])=>r<<5|c;let d=same("corners",[at(page.you),page.white,page.map],[at(w.you),w.white,!!w.tiles]);
  if(w.tiles)d+=same("tile",page.tiles,[...w.tiles])+same("how the map is looked at, but for the arrow",[page.view>>>2],[w.view>>>2]);else d+=same("place",page.c,[...w.c])+same("row of a side",page.rows,[...w.rows]);
  console.log(`picture ${number}: after ${looks} looks of the network ${d} words of the screen are other than the model says`)}
net.end();process.exitCode=bad?1:0;
