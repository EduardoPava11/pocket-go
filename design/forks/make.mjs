// One file that opens by itself: the page with its scripts put inside. screen.js is the one of the draft.      node design/forks/make.mjs
import fs from "fs";import path from "path";const here=path.dirname(new URL(import.meta.url).pathname),from=f=>path.join(here,f==="screen.js"?"../draft/screen.js":f);
const page=fs.readFileSync(`${here}/page.html`,"utf8").replace(/<script src="([^"]+)"><\/script>/g,(_,f)=>`<script>\n${fs.readFileSync(from(f),"utf8").replace(/<\/script/g,"<\\/script")}</script>\n`);
fs.writeFileSync(`${here}/index.html`,page);console.log("index.html",Math.round(page.length/1024),"KB");
