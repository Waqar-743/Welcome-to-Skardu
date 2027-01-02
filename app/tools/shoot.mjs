// Pictures and measurements in real Chrome. node tools/shoot.mjs OUT QUERY...
// Each QUERY is the page's query string plus own options after '#': name=x, wait=sec (after ready), size=1366x768, keys=w+space:3,d:1 (real key holds in seconds), every=sec&shots=n, fps=sec, js=expression
import { spawn } from 'node:child_process'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path';
const [out, ...jobs] = process.argv.slice(2); fs.mkdirSync(out, { recursive: true });
import http from 'node:http'; import zlib from 'node:zlib'; import { fileURLToPath } from 'node:url';
// serves dist/ the way GitHub Pages does: text, script and JSON compressed, the rest as it is
const dist = fileURLToPath(new URL('../dist/', import.meta.url)), types = { html: 'text/html', js: 'text/javascript', css: 'text/css', json: 'application/json', wasm: 'application/wasm', webp: 'image/webp', svg: 'image/svg+xml' };
const server = http.createServer((q, r) => { const f = path.join(dist, decodeURIComponent(q.url.split('?')[0])); let b; try { b = fs.readFileSync(f); } catch { r.writeHead(404).end(); return; } const e = f.split('.').pop(), h = { 'content-type': types[e] || 'application/octet-stream' }; if (['html', 'js', 'css', 'json', 'svg', 'wasm'].includes(e)) { b = zlib.gzipSync(b); h['content-encoding'] = 'gzip'; } r.writeHead(200, h).end(b); });
await new Promise(r => server.listen(0, r));
const base = process.env.BASE || `http://127.0.0.1:${server.address().port}/index.html`, wait = ms => new Promise(r => setTimeout(r, ms)), port = 9300 + Math.floor(Math.random() * 600);
const gl = process.env.SOFT ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] : process.platform === 'win32' ? ['--use-angle=d3d11'] : ['--use-gl=angle', '--use-angle=gl-egl'];
const p = spawn(process.env.CHROME || '/usr/bin/google-chrome', [`--user-data-dir=${fs.mkdtempSync(path.join(os.tmpdir(), 'r3-'))}`, `--remote-debugging-port=${port}`, '--no-first-run', '--no-sandbox', '--headless=new', ...gl, '--ignore-gpu-blocklist', '--enable-gpu', '--mute-audio', '--autoplay-policy=no-user-gesture-required', ...(process.env.UNCAP ? ['--disable-gpu-vsync', '--disable-frame-rate-limit'] : []), '--window-size=1366,768', 'about:blank'], { stdio: 'ignore', env: { ...process.env, LD_LIBRARY_PATH: '/usr/lib64-nvidia' } });
let tab; for (let i = 0; i < 80 && !tab; i++) { await wait(300); try { tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'); } catch { } }
const ws = new WebSocket(tab.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0, bytes = 0, log = []; const on = {};
ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id) { on[d.id]?.(d); delete on[d.id]; } else if (d.method === 'Network.loadingFinished') bytes += d.params.encodedDataLength;
  else if (d.method === 'Log.entryAdded' && d.params.entry.level !== 'verbose') log.push(d.params.entry.level + ': ' + d.params.entry.text + ' ' + (d.params.entry.url || ''));
  else if (d.method === 'Runtime.exceptionThrown') log.push('EXCEPTION ' + (d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text));
  else if (d.method === 'Runtime.consoleAPICalled') log.push(d.params.type + ': ' + d.params.args.map(a => a.value ?? a.description).join(' ')); };
const cdp = (method, params = {}) => new Promise(r => { on[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
const js = async e => { const r = (await cdp('Runtime.evaluate', { expression: e, awaitPromise: true, returnByValue: true })).result; return r?.exceptionDetails ? 'JS ERROR ' + (r.exceptionDetails.exception?.description || r.exceptionDetails.text) : r?.result?.value; };
const KEY = { space: ['Space', ' ', 32], enter: ['Enter', 'Enter', 13], esc: ['Escape', 'Escape', 27], up: ['ArrowUp', 'ArrowUp', 38], down: ['ArrowDown', 'ArrowDown', 40], left: ['ArrowLeft', 'ArrowLeft', 37], right: ['ArrowRight', 'ArrowRight', 39], shift: ['ShiftLeft', 'Shift', 16], tab: ['Tab', 'Tab', 9], back: ['Backspace', 'Backspace', 8] };
const key = (k, down) => { const [code, key, vk] = KEY[k] || ['Key' + k.toUpperCase(), k, k.toUpperCase().charCodeAt(0)]; return cdp('Input.dispatchKeyEvent', { type: down ? 'rawKeyDown' : 'keyUp', code, key, windowsVirtualKeyCode: vk }); };
const shot = async n => { const s = await cdp('Page.captureScreenshot', { format: 'jpeg', quality: 88 }); if (s.result?.data) fs.writeFileSync(path.join(out, n + '.jpg'), Buffer.from(s.result.data, 'base64')); };
for (const m of ['Runtime', 'Log', 'Page', 'Network']) await cdp(m + '.enable'); await cdp('Network.setCacheDisabled', { cacheDisabled: true }); await cdp('Emulation.setFocusEmulationEnabled', { enabled: true });
let n = 0;
for (const job of jobs) {
  const [query, extra = ''] = job.split('#'), o = Object.fromEntries(extra.split('&').filter(Boolean).map(x => { const i = x.indexOf('='); return [x.slice(0, i), x.slice(i + 1)]; })), name = o.name || String(++n).padStart(2, '0');
  const [w, h] = (o.size || '1366x768').split('x').map(Number); await cdp('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false });
  log = []; bytes = 0; const t0 = Date.now(); await cdp('Page.navigate', { url: base + '?' + query });
  if (o.film) for (let i = 0; i < +o.film; i++) { const a = Date.now(); await shot(`${name}_f${String(i).padStart(2, '0')}`); await wait(Math.max(0, 300 - Date.now() + a)); }
  let ready = false; while (Date.now() - t0 < (+process.env.PATIENCE || 90) * 1e3 && !(ready = await js('window.rally?.ready===true'))) await wait(100);
  console.log(`== ${name} ?${query}\n   ${ready ? 'ready' : 'NOT READY'} after ${((Date.now() - t0) / 1000).toFixed(1)} s, ${(bytes / 1e6).toFixed(1)} MB`);
  await wait(1000 * (o.wait ?? 1));
  for (const step of (o.keys || '').split(',').filter(Boolean)) { const [ks, sec] = step.split(':'); for (const k of ks.split('+')) await key(k, true); await wait(1000 * (sec || .1)); for (const k of ks.split('+')) await key(k, false); await wait(60); if (o.log) console.log('   ' + step + ' -> ' + await js(fs.readFileSync(o.log, 'utf8'))); }
  const every = +(o.every || 0), count = +(o.shots || 1); for (let i = 0; i < count; i++) { if (i) await wait(every * 1000); await shot(count > 1 ? `${name}_${String(i).padStart(2, '0')}` : name); }
  if (o.file) console.log('   ' + o.file, await js(fs.readFileSync(o.file, 'utf8')));
  if (o.js) console.log('   js', JSON.stringify(await js(o.js)));
  if (o.after) await shot(name + '_after');
  if (o.fps) console.log('   ' + await js(`new Promise(d=>{let n=0,s=performance.now(),l=s,w=0,slow=0;const f=()=>{n++;const t=performance.now(),g=t-l;if(g>w)w=g;if(g>34)slow++;l=t;if(t-s<${+o.fps * 1000})requestAnimationFrame(f);else d((n*1000/(t-s)).toFixed(1)+' fps, worst '+w.toFixed(0)+' ms, '+slow+' frames over 34 ms')};requestAnimationFrame(f)})`));
  console.log('   stats', JSON.stringify(await js('window.rally?.stats?.()'))); for (const l of [...new Set(log)].slice(0, 25)) console.log('   ' + l.slice(0, 1500));
}
ws.close(); p.kill(); process.exit(0);
