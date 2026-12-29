// Real-browser speed test on this computer. node tools/web/bench.mjs [seconds] [extra URL args] ; the server must run on 8060.
// Opens a separate Chrome/Edge window with a throwaway profile, alternates settings, and closes it again.
import { spawn } from 'node:child_process'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path';
const exe = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'].find(f => fs.existsSync(f));
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'bal-')), port = 9333, wait = ms => new Promise(r => setTimeout(r, ms));
const p = spawn(exe, [`--user-data-dir=${dir}`, `--remote-debugging-port=${port}`, '--no-first-run', ...(process.env.HEADLESS ? ['--headless=new', '--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist'] : []), '--disable-backgrounding-occluded-windows', '--disable-renderer-backgrounding', '--disable-background-timer-throttling', '--disable-features=CalculateNativeWinOcclusion', '--no-default-browser-check', '--window-size=1366,768', '--window-position=-2600,0', 'about:blank'], { stdio: 'ignore' });
try {
  let tab; for (let i = 0; i < 40 && !tab; i++) { await wait(500); try { tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'); } catch {} }
  const ws = new WebSocket(tab.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r); let id = 0; const on = {}, log = [];
  ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id) on[d.id]?.(d); else if (d.method === 'Runtime.consoleAPICalled') log.push(d.params.args.map(a => a.value).join(' ')); };
  const cdp = (method, params = {}) => new Promise(r => { on[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
  const js = async e => { const r = (await cdp('Runtime.evaluate', { expression: e, awaitPromise: true, returnByValue: true })).result; return r.exceptionDetails ? JSON.stringify(r.exceptionDetails).slice(0, 400) : r.result.value; };
  await cdp('Runtime.enable'); await cdp('Page.enable'); if (process.env.COMPILE) await cdp('Page.addScriptToEvaluateOnNewDocument', { source: fs.readFileSync(new URL('./compile.js', import.meta.url), 'utf8') }); const t0 = Date.now();
  await cdp('Page.navigate', { url: `http://127.0.0.1:${process.env.PORT || 8060}/index.html?a=perf&a=play&a=time=10` + (process.argv[3] || '') });
  while (!log.some(l => l.startsWith('PERF')) && Date.now() - t0 < (+process.env.LIMIT || 400000)) await wait(300);
  if (process.env.COMPILE) { const c = JSON.parse(await js('JSON.stringify(__c)')); console.log(c.length, 'slow steps, total s', c.reduce((a, b) => a + b[1], 0) / 1000); for (const r of c.sort((a, b) => b[1] - a[1]).slice(0, 40)) console.log(r.join(' | ').slice(0, 420)); }
  if (process.env.DEBUG) console.log(log.slice(-6).join('\n'), await js('document.visibilityState+" "+document.getElementById("msg")?.textContent'));
  console.log(path.basename(exe), 'in the world after', ((Date.now() - t0) / 1000).toFixed(1), 's'); await wait(4000);
  await js(fs.readFileSync(new URL('./probe.js', import.meta.url), 'utf8'));
  if (process.env.EVENTS) for (const e of process.env.EVENTS.split('|')) {      // longest freeze after each GDScript line
    const r = await js(`(async()=>{const n0=window.__c?.length||0;B.t=[];gd(${JSON.stringify(e)});await new Promise(r=>setTimeout(r,9000));const d=B.t.slice(1).map((v,i)=>v-B.t[i]).sort((a,b)=>b-a);return 'longest '+d.slice(0,6).map(v=>v.toFixed(0)).join(' ')+' ms; shader steps '+(window.__c?__c.slice(n0).length+' = '+__c.slice(n0).reduce((a,b)=>a+b[1],0)+' ms':'')})()`);
    console.log(e.slice(0, 70).padEnd(72), r); }
  const plan = JSON.parse(process.env.PLAN || 'null') || { low: [0, 1], medium: [1, 1], medium_soft: [1, 0.7], high: [2, 1] }, out = {};
  for (let i = 0; i < (process.env.ROUNDS || 3); i++) for (const k in plan) (out[k] ??= []).push(await js(`probe(${JSON.stringify(plan[k])},${process.argv[2] || 3})`));
  for (const k in out) console.log(k.padEnd(12), out[k].join('   ')); console.log(log.filter(l => /ERROR|error/.test(l)).slice(0, 5).join('\n'));
  if (process.env.COMPILE) console.log('stubs', await js('JSON.stringify(__stubs)'));
  if (process.env.SHOT) { await js(`gd("main.get_node('/root/World').apply_quality(1)\\nmain.get_tree().root.scaling_3d_scale=1.0")`); await wait(2500); const s = await cdp('Page.captureScreenshot', { format: 'jpeg', quality: 88 }); fs.writeFileSync(process.env.SHOT, Buffer.from(s.result.data, 'base64')); }
} finally { spawn('taskkill', ['/F', '/T', '/PID', p.pid]); await wait(1500); try { fs.rmSync(dir, { recursive: true, force: true }); } catch {} process.exit(0); }
