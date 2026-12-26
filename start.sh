#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
: "${OPENCODE_WEB_DIR:=/home/runner/work/_temp/omgithub-web}"
PORT="${PORT:-3000}"
DIST="$PROJECT_DIR/dist"
run() { /usr/bin/time -p "$@"; }

run npm install --no-audit --no-fund
run npm run build
run mkdir -p "$OPENCODE_WEB_DIR"
run node -e 'const fs=require("node:fs");const path=require("node:path");const project=process.argv[1],directory=process.argv[2],output=process.argv[3];fs.writeFileSync(output,JSON.stringify({project,directory:path.resolve(directory)}))' "$PROJECT_DIR" "$DIST" "$OPENCODE_WEB_DIR/deployment-output.json"

export PORT DIST
run node --input-type=module -e '
import { createServer } from "node:http";
import { readFileSync, statSync } from "node:fs";
import { resolve, extname, join } from "node:path";
const root=resolve(process.env.DIST), mime={".html":"text/html; charset=utf-8",".js":"text/javascript; charset=utf-8",".css":"text/css; charset=utf-8",".svg":"image/svg+xml",".png":"image/png",".jpg":"image/jpeg"};
createServer((req,res)=>{try{const url=new URL(req.url,"http://localhost"),path=resolve(root,"."+decodeURIComponent(url.pathname));if(path!==root&&!path.startsWith(root+"/")){res.writeHead(403);return res.end("Forbidden")}const file=statSync(path).isDirectory()?join(path,"index.html"):path;res.writeHead(200,{"Content-Type":mime[extname(file)]||"application/octet-stream","Cache-Control":"no-store"});res.end(req.method==="HEAD"?undefined:readFileSync(file))}catch{res.writeHead(404,{"Content-Type":"text/plain"});res.end("Not found")}}).listen(Number(process.env.PORT),"0.0.0.0",()=>console.log(`Static game ready on port ${process.env.PORT}`));
'