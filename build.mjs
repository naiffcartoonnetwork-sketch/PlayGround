import { mkdirSync, readFileSync, writeFileSync, cpSync, rmSync } from 'node:fs';
import { resolve, join } from 'node:path';
const root=process.cwd(), out=join(root,'dist');
rmSync(out,{recursive:true,force:true});mkdirSync(out,{recursive:true});
for(const file of ['index.html','game.js','style.css'])writeFileSync(join(out,file),readFileSync(resolve(root,file)));
console.log(`Built static game into ${out}`);
