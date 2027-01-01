// Plants one fault at a time into a copy of the sources, and sees whether the tests find it. A test that never fails has proven nothing.
// Usage: node tools/faults.mjs program [numbers]       in the chip's program (src/Maze.hs): made-up players look for it, on the emulator of the small machine. Six minutes for all of them
//        node tools/faults.mjs circuits [numbers]      in the circuits around it, and in the joined screen: Verilog is made of every one, and held to the models. Three at a time
//        node tools/faults.mjs sides [numbers]         in the two strips beside the board, as circuits
//        node tools/faults.mjs axioms [numbers]        in the script that fills the strips (design/forks/cells.js): looked for by the test that knows the axioms only and reads the pixels (tools/axioms.py)
import fs from"node:fs";import os from"node:os";import path from"node:path";import{spawn}from"node:child_process";
const HOME=path.dirname(path.dirname(new URL(import.meta.url).pathname)),[what,...only]=process.argv.slice(2),W=fs.mkdtempSync(path.join(os.tmpdir(),"faults"));
const program={
 "height: a half is lost":["(a .<< 4) + (a .<< 1) + (d .>> 1)","(a .<< 4) + (a .<< 1)"],
 "an unread board leads by nothing":["while (b /=. 0 &&. no (known l)) $ do { b =: up b; l =: lead b }","pure ()"],
 "a thought is trusted though it is another's":["when' (up a /=. b) (back 0); when'","when'"],
 "the young one of two equal tries goes straight":["when' (l ==. w &&. b >. m) no'","when' (l ==. w &&. b <. m) no'"],
 "the lanes lie too close":["u =: Next notes + 2; larger v u","u =: Next notes + 1; larger v u"],
 "where ways part the turn does not reach to the front":["reach u =: k; from' (deep u) 0","from' (deep u) 0"],
 "the camera never walks":["t =: end - 10; smaller x t; larger x 10","t =: end; smaller x t"],
 "the camera does not follow a steep way":["t =: d - 432; larger y t","pure ()"],
 "the first turn is off by one":["l =: (0 - c - d) .>> 1; when' (l <. 0)","l =: (2 - c - d) .>> 1; when' (l <. 0)"],
 "what lies in front may hide you":["when' (d >. hereD) (when'","when' (d >. 999) (when'"],
 "a better stone hangs though it is hardly better":["when' (i ==. 0 ||. h - played <. 20) (back 0)","when' (i ==. 0 ||. h - played <. 10) (back 0)"],
 "its number is cut, not rounded":["smaller l 630; l =: l + 5; while","smaller l 630; while"],
 "right goes on to any turn":["when' (hangs [up b] ==. 0) on'","on'"],
 "up and down miss the better stone":["when' (hangs [b] /=. 0) $ do { at =: u - 1; aloft =: 1; back 0 }","pure ()"],
 "you go to the farthest lane":["when' (w >. 0 &&. w <. n) $ do { n =: w; q =: b }","when' (w >. 0) $ do { n =: w; q =: b }"],
 "B and a step do not stop at a better stone":["when' (beside n /=. n) (back k); when' (hangs [line k] /=. 0) (back k)","when' (beside n /=. n) (back k)"],
 "the two sides are changed round":["when' (you ==. 2) (r =: 1 - r)\n          ifElse (r /=. 0)","ifElse (r /=. 0)"],
 "a line has no gap before it":["ifElse (r <. 0) (r =: 0) (r =: r + 1)","when' (r <. 0) (r =: 0)"],
 "what is still to come looks like what is gone":["w =: 2; when' (at <. k) (w =: 3)","w =: 2"],
 "the number stands at the wrong foot":["when' (you ==. 2) (r =: 1 - r)\n      ifElse (r ==. 0)","ifElse (r ==. 0)"],
 "looking ahead shows the land of today":["when' (sees /=. 0) $ do { b =: sees; p =: hand }","pure ()"],
 "looking ahead it does not show its answer":["(cell m =: v + faint + ((3 - next h) .<< 16))","(pure ())"],
 "the ideas are weighed against the worst":["when' (a /=. 0) $ do { value; larger t v }; k =: k + 1","when' (a /=. 0) $ do { value; t =: v }; k =: k + 1"],
 "a stone does not take over the thought":["run (adopt [line at]); asking =: 1","asking =: 1"],
 "the answer that is being read is lost":["when' (askedFor ==. a) (askedFor =: b)","pure ()"],
 "the thought has the wrong colour":["move i =: guess + readOnce + white - (move b .& white)","move i =: guess + readOnce + (move b .& white)"],
 "a thought that comes late is not taken over":["when' (i /=. 0) (run (adopt [i]))","pure ()"],
 "the ring has one page too many":["when' (ring ==. boards) (ring =: 0)","when' (ring ==. second) (ring =: 0)"],
 "it thinks when it is not your turn":["when' (next b /=. you ||. over [b] /=. 0 ||. at >. longest - 3) (back 0)","when' (over [b] /=. 0 ||. at >. longest - 3) (back 0)"],
 "the rules are not where they should be":["run (tell [1, guess]); stand =: -1","run (tell [1, guess])"],
 "the menu counts the tries wrong":["tries =: tries + 1; k =: 0","when' (v /=. 2) (tries =: tries + 1); k =: 0"],
 "the map stays as it was when you change sides":["asking =: 1; aloft =: 0; still =: 0; stale =: 1; dirty =: 1 }","asking =: 1; aloft =: 0; still =: 0; dirty =: 1 }"],
 "from a better stone the corners go elsewhere":["from' (i + 8) 0; hand =: Next (line at)","from' (i + 9) 0; hand =: Next (line at)"]};
// which circuit, in which file, and what becomes what
const circuits={
 "the thoughts are heard from the maze's chip":["Console","Pages","if testBit (page s) 14 then b else a","if testBit (page s) 14 then a else a"],
 "the address goes away too early":["Console","Pages","takeAddress = t <= 2","takeAddress = t <= 3"],
 "the chip is read before its word stands":["Console","Pages","tick s == 12 then Just","tick s == 8 then Just"],
 "both strips are one":["Console","Console","Display.cut = Just (unpack (low a), unpack (low v))","Display.cut = Just ((0, snd (unpack (low a) :: (Bit, Unsigned 10))), unpack (low v))"],
 "a tile does not say that you are on it":["Console","Console","unpack (pack a ++# slice d9 d0 v)","unpack (pack a ++# slice d9 d2 v ++# 0)"],
 "the map's first number loses a digit":["Console","Console","view = unpack (slice d11 d0 v ++# slice d17 d0 a)","view = unpack (slice d7 d0 v ++# 0 ++# slice d17 d0 a)"],
 "the board is shown when the map should be":["Console","Console","onMap = testBit a 2","onMap = testBit a 1"],
 "the game paints while the last page still waits":["Console","Console","bundle (buttons, showing, choice, sure')","bundle (buttons, pure False, choice, sure')"],
 "the views change before the page does":["Screens","Screens","mux (onMap <$> now) mountains plain","mux (onMap <$> told) mountains plain"],
 "the map is looked at anew before its page is there":["Screens","Screens","(view <$> now)","(view <$> told)"],
 "the map is painted on the page that is being shown":["Screens","Hill","(bitCoerce (complement p, a), pack t)","(bitCoerce (p, a), pack t)"],
 "the map is a tick behind the board":["Screens","Screens","hill on beam page (view <$> now) (tile <$> paint)","(\\m -> register 0 m) (hill on beam page (view <$> now) (tile <$> paint))"]};
// the two strips
const sides={
 "both edges breathe":["Display","Sides","if breath && r then grey else own","if breath then grey else own"],
 "the edge never breathes":["Display","Sides","if breath && r then grey else own","own"],
 "a row that tells nothing is painted":["Display","Sides","not on' || a == 0 = Nothing","not on' = Nothing"],
 "the rows are written into the page that is shown":["Display","Sides","(bitCoerce (complement p, w) :: Unsigned 12, a)","(bitCoerce (p, w) :: Unsigned 12, a)"],
 "the strips change places":["Display","Sides","if whiteYou /= r then","if whiteYou == r then"],
 "the grey of what is to come a little lighter":["Display","Sides","grey = 99","grey = 100"],
 "a faint digit a little darker":["Display","Sides","{ 1 -> 42; 2 -> 71;","{ 1 -> 42; 2 -> 70;"],
 "a digit's edge a little lighter":["Display","Sides","2 -> -91;","2 -> -90;"],
 "what is to come is not drawn":["Display","Sides","2 -> -15; 3 -> grey;","2 -> -15; 3 -> own;"],
 "the computer's rows on both sides":["Display","Sides","boolToBit (x >= 400)","boolToBit (x >= 0)"],
 "the strip ends where its edge begins":["Display","Display","Sides.Spot (wall b || col b == 0 || col b == 20)","Sides.Spot (col b == 0 || col b == 20)"],
 "the lines cut the edge":["Display","Display","(x b >= 400) (wall b)","(x b >= 400) False"],
 "the number is never faint":["Display","Display","(written t, veil (p3 t) /= 0)","(written t, False)"]};
const axioms={
 "half a point counts as a whole one":["(Math.abs(p)+4)/10", "(Math.abs(p)+5)/10"],
 "a cost goes to the wrong player":["(d<0?1:2)===g.who.you", "(d<0?2:1)===g.who.you"],
 "no gap between two lines":["Math.min(y(a)+1,2*TALL)", "Math.min(y(a),2*TALL)"],
 "the last turn counts as still to come":["for(let k=0;k<=m.at;k++)turn(m.line[k],GONE)", "for(let k=0;k<m.at;k++)turn(m.line[k],GONE);turn(m.line[m.at],COME)"],
 "the number is the lead at the end of the try":["return{rows,lead:now}", "return{rows,lead}"],
 "every line one row too long":["q*ROWS+y(a+n))", "q*ROWS+y(a+n)+1)"],
 "the height is shared among the turns":["const y=v=>clip(2*(v-up),0,2*TALL)", "const y=v=>clip(2*Math.round((v-up)*100/(100+m.end)),0,2*TALL)"],
 "the number stands with the one who is behind":["lead>0===(g.who.you===1)?-1:19", "lead>0===(g.who.you===1)?19:-1"]};
const list={program,circuits,sides,axioms}[what]??process.exit(console.log("program, circuits, sides or axioms?")||1),names=Object.keys(list).filter((n,i)=>!only.length||only.includes(String(i)));let missed=0,at=0;
const run=(cmd,args,env={})=>new Promise(done=>{const c=spawn(cmd,args,{cwd:HOME,env:{...process.env,...env}});let s="";c.stdout.on("data",d=>s+=d);c.stderr.on("data",d=>s+=d);c.on("close",k=>done([k,s]))});
const no=(why,name,more="")=>{console.log(`${why}: ${name}${more&&"\n"+more}`);missed++};
// a copy of the project with one thing changed
function plant(name,file,a,b){const dir=`${W}/${Object.keys(list).indexOf(name)}`,where=file.includes(".")?file:`src/${file}.hs`,text=fs.readFileSync(`${HOME}/${where}`,"utf8"),n=text.split(a).length-1;if(n!==1){no(`NOT PLANTED (found ${n} times)`,name);return null}
  fs.mkdirSync(dir);fs.cpSync(HOME+"/src",dir+"/src",{recursive:true});for(const f of fs.readdirSync(HOME))if(f.startsWith(".ghc.environment")||f.startsWith("cabal.project")||f==="verilog.sh"||f==="pocket-go.cabal")fs.copyFileSync(`${HOME}/${f}`,`${dir}/${f}`);
  for(const d of["dist-newstyle","bin","test"])fs.symlinkSync(`${HOME}/${d}`,`${dir}/${d}`);for(const d of["tools","design/forks"])fs.cpSync(`${HOME}/${d}`,`${dir}/${d}`,{recursive:true});fs.writeFileSync(`${dir}/${where}`,text.replace(a,()=>b));return dir}
const PLAYERS=[["0","30","200"],["200","30","200"],["3000","6","120","600"],["5000","6","120","600"],["7000","40","200"],["9000","12","150","1500"]];
async function inProgram(name){const dir=plant(name,"Maze",...list[name]);if(!dir)return;const[k,out]=await run("sh",[HOME+"/tools/words.sh",dir,`${dir}/words`]);if(k)return no("DOES NOT TRANSLATE",name,out.slice(0,400));
  // the second time there is room for seven thoughts only, so that old ones are written over
  for(const args of PLAYERS){const[k]=await run("node",["tools/maze.mjs",`${dir}/words`,...args],args[0]==="200"?{RING:"7"}:{});if(k)return console.log(`found: ${name} (${args.join(" ")})`)}no("NOT FOUND",name)}
async function inCircuit(name){const[top,file,a,b]=list[name],dir=plant(name,file,a,b);if(!dir)return;let k,out;for(let i=0;i<4;i++){fs.rmSync(dir+"/v",{recursive:true,force:true});[k,out]=await run("sh",[dir+"/verilog.sh",top],{OUT:dir+"/v"});if(!k||!/Relocation target|Abort trap/.test(out))break}      // GHC on this Mac now and then falls over
  if(k)return no("DOES NOT TRANSLATE",name,out.slice(-900));
  const[f,said]=top==="Screens"?await run("python3",["tools/screens.py"],{SCREENS_V:dir+"/v/Screens.topEntity",JOBS:"3"}):top==="Display"?await run("python3",["tools/display.py"],{DISPLAY_V:dir+"/v/Display.topEntity",SEEDS:"3"}):await run("sh",["tools/maze.sh","quick"],{V:dir+"/v"}),last=said.trim().split("\n").filter(l=>l.trim()).slice(-2).join(" / ").slice(0,200);
  if(f&&/FAIL/.test(said))console.log(`found: ${name} (${last})`);else no(f?"BROKE OFF":"NOT FOUND",name,last)}
async function inScript(name){const dir=plant(name,"design/forks/cells.js",...list[name]);if(!dir)return;const[f,said]=await run("python3",[dir+"/tools/axioms.py"],{DISPLAY_V:process.env.DISPLAY_V||HOME+"/verilog/Display.topEntity",JOBS:"2"});if(f&&/FAIL/.test(said))console.log(`found: ${name}`);else no(f?"BROKE OFF":"NOT FOUND",name,said.slice(-300))}
await Promise.all(Array.from({length:what==="program"?9:3},async()=>{while(at<names.length)await(what==="program"?inProgram:what==="axioms"?inScript:inCircuit)(names[at++])}));fs.rmSync(W,{recursive:true,force:true});console.log(missed?`${missed} missed FAIL`:`all ${names.length} planted faults found PASS`);process.exitCode=missed?1:0;
