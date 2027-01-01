
/* One copy of the circuits, in a thread of its own; circuits.js stands before this (build.sh). First it is given the compiled Verilog. Then it paints the lines from "from" up to "to" of a map, or a whole board some pictures later. blind: it only counts these pictures, and another copy paints */
let C;
onmessage=async e=>{const d=e.data,put=(which,words)=>C.HEAPU32.set(words,C._room(which)>>2);let p,n=720;
  if(d.module){C=await makeCircuits({instantiateWasm:(imports,done)=>{WebAssembly.instantiate(d.module,imports).then(i=>done(i,d.module));return{}}});return postMessage({})}
  if(d.tiles){put(0,d.tiles);p=C._paint(d.view,d.from,d.to);n=d.to-d.from}
  else{if(d.places){put(1,d.places);put(2,d.land);put(3,d.rows);C._load(d.scene,d.source)}else if(d.scene)C._look(d.scene);if(d.blind){C._skip(d.pictures);return postMessage({id:d.id})}p=C._later(d.pictures)}
  const out=C.HEAPU32.slice(p>>2,(p>>2)+n*800);postMessage({id:d.id,out},[out.buffer])};
