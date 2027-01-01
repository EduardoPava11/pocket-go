// One file that opens by itself: the page with its three scripts put inside. node make.mjs [folder for the four pictures]
import fs from "fs";import path from "path";import{createRequire}from"module";const here=path.dirname(new URL(import.meta.url).pathname),need=createRequire(import.meta.url);
const page=fs.readFileSync(`${here}/page.html`,"utf8").replace(/<script src="([^"]+)"><\/script>/g,(_,f)=>`<script>\n${fs.readFileSync(path.join(here,f),"utf8").replace(/<\/script/g,"<\\/script")}</script>\n`);
fs.writeFileSync(`${here}/index.html`,page);console.log("index.html",Math.round(page.length/1024),"KB");
