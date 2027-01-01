// Plays the browser build in a real Chrome with real key presses. Server on 8070. node tools/web/play.mjs [outdir]
// For an automatic full race use node tools/web/play.mjs [outdir] --race=5,Medium,2
// Env: ARGS="&a=weather=rain"  SECS=40 (seconds of driving)  AUTOPILOT=1 (full lap)  CPU=1  HEADLESS=1
import { spawn } from 'node:child_process'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path';
const exe = process.env.CHROME || ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'].find(f => fs.existsSync(f));
const args = new URLSearchParams(process.env.ARGS || '');
const raceFlag = process.argv.slice(2).find(x => x.startsWith('--race='));
if (raceFlag) args.append('a', raceFlag.slice(2));
const race = args.getAll('a').find(x => x.startsWith('race='));
const out = process.argv.slice(2).find(x => !x.startsWith('--')) || 'build/webplay'; fs.mkdirSync(out, { recursive: true });
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sar-')), port = 9344, wait = ms => new Promise(r => setTimeout(r, ms));
const p = spawn(exe, [`--user-data-dir=${dir}`, `--remote-debugging-port=${port}`, '--no-first-run', '--no-default-browser-check', '--autoplay-policy=no-user-gesture-required', '--mute-audio', '--disable-backgrounding-occluded-windows', '--disable-renderer-backgrounding', '--disable-features=CalculateNativeWinOcclusion', '--window-size=' + (process.env.VIEWPORT || '1366,768'), '--window-position=0,0', ...(process.env.HEADLESS ? ['--headless=new', '--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist'] : []), ...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), 'about:blank'], { stdio: 'ignore' });
try {
  let tab; for (let i = 0; i < 40 && !tab; i++) { await wait(500); try { tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'); } catch {} }
  const ws = new WebSocket(tab.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r); let id = 0; const on = {}, log = [];
  ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id) on[d.id]?.(d); else if (d.method === 'Log.entryAdded') log.push(d.params.entry.level.toUpperCase() + ' browser ' + d.params.entry.text); else if (d.method === 'Runtime.exceptionThrown') log.push('ERROR exception ' + (d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text)); else if (d.method === 'Runtime.consoleAPICalled') log.push(d.params.args.map(a => a.value).join(' ')); };
  const cdp = (method, params = {}) => new Promise(r => { on[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
  const js = async e => (await cdp('Runtime.evaluate', { expression: e, awaitPromise: true, returnByValue: true })).result.result?.value;
  const gd = code => js(`gd(${JSON.stringify(code)})`);
  const shot = async n => { const s = await cdp('Page.captureScreenshot', { format: 'jpeg', quality: 85 }); fs.writeFileSync(path.join(out, n + '.jpg'), Buffer.from(s.result.data, 'base64')); };
  const send = (type, code, key, vk) => cdp('Input.dispatchKeyEvent', { type, code, key, windowsVirtualKeyCode: vk });
  const tap = async (code, key, vk, ms = 90) => { await send('rawKeyDown', code, key, vk); await wait(ms); await send('keyUp', code, key, vk); await wait(300); };
  const frames = async s => js(`new Promise(d=>{const t=[];let l=performance.now(),e=l+${s * 1000};const f=n=>{t.push(n-l);l=n;if(n<e)requestAnimationFrame(f);else{t.shift();const q=[...t].sort((a,b)=>a-b),m=t.reduce((a,b)=>a+b,0);d((1000*t.length/m).toFixed(1)+' fps, median '+q[t.length>>1].toFixed(1)+' ms, p95 '+q[t.length*.95|0].toFixed(1)+', p99 '+q[t.length*.99|0].toFixed(1)+', worst '+q.at(-1).toFixed(0)+', over 100 ms: '+t.filter(x=>x>100).length)}};requestAnimationFrame(f)})`);
  const car = async () => gd('var c=tree.get_first_node_in_group("rally_control").car\nif c==null: return "no car"\nvar l=main.get_node("/root/Track").locate(c.global_position)\nreturn "s=%.0f lateral=%.1f speed=%.0f gear=%d" % [l.s,l.lateral,c.speed_kmh(),c.gear]');
  await cdp('Runtime.enable'); await cdp('Log.enable'); await cdp('Page.enable'); await cdp('Page.bringToFront'); await cdp('Emulation.setFocusEmulationEnabled', { enabled: true });
  if (process.env.TRACE) await cdp('Page.addScriptToEvaluateOnNewDocument', { source: `(()=>{const P=WebGL2RenderingContext.prototype,g=P.getParameter,l=P.linkProgram,ss=P.shaderSource,at=P.attachShader;window.PQ={};window.LK=[];
    P.getParameter=function(x){const t=performance.now(),r=g.call(this,x);const q=PQ[x]||(PQ[x]=[0,0,String(r).slice(0,30)]);q[0]++;q[1]+=performance.now()-t;return r};
    P.shaderSource=function(s,x){s.src=x;return ss.call(this,s,x)};P.attachShader=function(p,s){(p.sh||(p.sh=[])).push(s);return at.call(this,p,s)};
    P.linkProgram=function(p){const x=(p.sh||[]).map(s=>s.src||'').join(' ');LK.push([Math.round(performance.now()),(x.match(/#define [A-Z_0-9]+/g)||[]).slice(0,40).map(d=>d.slice(8)).join(' '),[...new Set(x.match(/\\bm_[a-z_0-9]+/g)||[])].slice(0,9).join(' ')]);return l.call(this,p)}})()` });
  const t0 = Date.now(); await cdp('Page.navigate', { url: `${process.env.BASE || "http://127.0.0.1:8070"}/index.html?a=perf&${args}` });
  while (!log.some(l => l.startsWith('PERF')) && Date.now() - t0 < 180000) await wait(300);
  console.log('running after', ((Date.now() - t0) / 1000).toFixed(1), 's'); if (process.env.MAP_TEST) {
    await (await import('./maps.mjs')).testMaps({gd, js, tap, wait, log, shot, frames, t0});
  } else if (race) {
    const limit = (+process.env.SECS || 120 + 480 * (+race.split(',')[2] || 1)) * 1000;
    const start = Date.now();
    const result = () => log.find(l => l.startsWith('RACE '));
    await shot('race_load');
    while (!result() && Date.now() - start < limit) {
      console.log('race', await frames(10), log.filter(l => l.startsWith('PERF')).at(-1) || '');
      if (process.env.PICS) await shot('race_' + String(Math.round((Date.now() - start) / 1000)).padStart(3, '0'));
    }
    await shot('race_finish');
    console.log(result() || 'RACE timeout');
    if (!result() || result().includes('total=DNF')) process.exitCode = 1;
  } else {
    await wait(3000); await shot('1_menu'); console.log('menu', await frames(4));
    await gd('var r=tree.get_first_node_in_group("rally_control")\nif r.screen!="menu": r.switch("menu")\nr.start()\nreturn 1'); await wait(1500); await shot('2_after_enter'); await wait(9000); await shot('3_start'); console.log(await car());
    if (process.env.AUTOPILOT) await gd('tree.get_first_node_in_group("rally_control").car.autopilot=true\nreturn 1'); else await send('rawKeyDown', 'KeyW', 'w', 87);
    const secs = +process.env.SECS || 40; for (let i = 0; i < secs / 10; i++) { const prof = process.env.PROFILE && i >= 1; if (prof) { await cdp('Profiler.enable'); await cdp('Profiler.setSamplingInterval', { interval: 500 }); await cdp('Profiler.start'); }
      if (prof && i === 1) await wait(10);
      console.log('drive', await frames(10), '|', await car());
      if (prof) { const pr = (await cdp('Profiler.stop')).result.profile, by = {}, name = {}, par = {}; for (const n of pr.nodes) { name[n.id] = n.callFrame.functionName || '(anon)'; for (const c of n.children || []) par[c] = n.id; } let total = 0, run = null, best = [0]; pr.samples.forEach((id, k) => { const d = pr.timeDeltas[k] / 1000, f = name[id]; by[f] = (by[f] || 0) + d; total += d; const g = f; if (run && run.f === g) run.t += d; else { if (run && run.t > best[0]) best = [run.t, run.f, run.id]; run = { f: g, t: d, id }; } });
        const chain = []; for (let q = best[2]; q; q = par[q]) chain.push(name[q]); console.log('  top ms/10s:', Object.entries(by).sort((a, b) => b[1] - a[1]).slice(0, 12).map(([f, t]) => f + ' ' + t.toFixed(0)).join(', ')); console.log('  longest single stay:', best[0].toFixed(0), 'ms in', chain.slice(0, 14).join(' < ')); } await shot('drive' + i); if (i < 3) await tap('KeyC', 'c', 67); }
    if (!process.env.AUTOPILOT) await send('keyUp', 'KeyW', 'w', 87);
    // EXP=file.json: [[name, gdscript], ...] measured one after another, standing still
    if (process.env.EXP) for (const [n, code] of JSON.parse(fs.readFileSync(process.env.EXP))) { const r = await gd(code + '\nreturn 1'); await wait(1500); console.log(n.padEnd(26), r === 1 || r === '1' ? '' : r, await frames(6), Math.round((await gd('return Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)')) / 1000) + 'k'); await shot('exp_' + n.replace(/\W+/g, '_')); }
  }
  if (process.env.TRACE) { console.log('getParameter', await js('JSON.stringify(Object.entries(PQ).sort((a,b)=>b[1][1]-a[1][1]).slice(0,8))')); console.log('links', await js('LK.length')); console.log(await js("LK.slice(-14).map(x=>x.join(' | ')).join('\\n')")); }
  console.log(log.filter(l => l.startsWith('PERF')).slice(-2).join('\n')); console.log('errors:', [...new Set(log.filter(l => /error/i.test(l)))].slice(0, 12).join('\n') || 'none');
} catch (e) {
  console.error(e);
  process.exitCode = 1;
} finally { process.platform === 'win32' ? spawn('taskkill', ['/F', '/T', '/PID', p.pid]) : p.kill('SIGKILL'); await wait(1500); try { fs.rmSync(dir, { recursive: true, force: true }); } catch {} process.exit(process.exitCode || 0); }
