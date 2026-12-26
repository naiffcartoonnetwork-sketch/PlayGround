#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to an output directory}"
RUNTIME_DIR="${RUNTIME_DIR:-/home/runner/work/_temp/omgithub-runtime}"
export CAPTURE_URL CAPTURE_DIR RUNTIME_DIR
run() { /usr/bin/time -p "$@"; }
run node --input-type=module <<'NODE'
import { mkdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { createRequire } from 'node:module';
const output=process.env.CAPTURE_DIR, runtime=join(process.env.HOME,'.local/share/omgithub-playwright');
const transient=error=>{throw Object.assign(error,{exitCode:75})};
let browser;
try {
  mkdirSync(output,{recursive:true});
  const require=createRequire(join(runtime,'package.json'));
  const {chromium}=require('playwright');
  const config=JSON.parse(readFileSync(join(runtime,process.platform==='darwin'?'metal.json':'linux.json'),'utf8'));
  if(process.platform==='linux') process.env.DISPLAY ||= ':'+readFileSync(join(runtime,'display'),'utf8').trim();
  browser=await chromium.launch({...config.browser.launchOptions,timeout:30000}).catch(transient);
  for(const [name,width,height] of [['desktop',1280,900],['mobile',390,844]]) {
    const page=await browser.newPage({viewport:{width,height},isMobile:name==='mobile',hasTouch:name==='mobile'}).catch(transient);
    page.setDefaultTimeout(30000);
    const defects=[];
    page.on('pageerror',error=>defects.push(error.message));
    page.on('response',response=>{if(response.status()>=400&&new URL(response.url()).origin===new URL(process.env.CAPTURE_URL).origin) defects.push(`HTTP ${response.status()} ${response.url()}`)});
    const response=await page.goto(process.env.CAPTURE_URL,{waitUntil:'load',timeout:45000}).catch(transient);
    if(!response?.ok()) throw Object.assign(new Error(`HTTP ${response?.status()} loading preview`),{exitCode:!response||[408,429,500,502,503,504].includes(response.status())?75:1});
    await page.locator('body').waitFor({state:'visible'});
    await page.waitForFunction(()=>document.fonts.status==='loaded');
    await page.waitForFunction(()=>document.querySelector('canvas')?.width>0 || document.querySelector('main')?.innerText.trim().length>40 || document.body.innerText.trim().length>40,{timeout:15000}).catch(error=>{throw new Error(`No rendered game content: ${error.message}`)});
    await page.waitForTimeout(1200);
    await page.screenshot({path:join(output,`final-${name}.png`),timeout:30000}).catch(error=>{if(error.name==='TimeoutError'||!browser.isConnected())transient(error);throw error});
    if(defects.length) throw new Error(`Rendering defects: ${defects.join('; ')}`);
    await page.close();
  }
} catch(error) {console.error(error);process.exitCode=error.exitCode||1}
finally {await browser?.close().catch(error=>{console.error(error);process.exitCode||=75})}
NODE