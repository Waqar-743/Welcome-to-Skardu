// Films everything from opening the page to driving, to catch flicker. node tools/web/startup.mjs OUT
// Env: BASE (default http://127.0.0.1:8070), SIZE=1366x768, SHOW=1 (visible window; keep the mouse away)
// Then: python tools/web/startup.py OUT lists the sudden changes.
import { spawn } from 'node:child_process'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path';
const exe = process.env.CHROME || ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '/usr/bin/google-chrome'].find(f => fs.existsSync(f));
const out = process.argv[2] || 'build/startup'; fs.rmSync(out, { recursive: true, force: true }); fs.mkdirSync(out, { recursive: true });
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sar-')), port = 9345, wait = ms => new Promise(r => setTimeout(r, ms));
const p = spawn(exe, [`--user-data-dir=${dir}`, `--remote-debugging-port=${port}`, '--no-first-run', '--no-default-browser-check', '--autoplay-policy=no-user-gesture-required', '--mute-audio', ...(process.env.SHOW ? [] : ['--headless=new']), '--use-angle=d3d11', '--disable-backgrounding-occluded-windows', '--disable-renderer-backgrounding', '--disable-features=CalculateNativeWinOcclusion', `--window-size=${(process.env.SIZE || '1366x768').replace('x', ',')}`, ...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), 'about:blank']);
try {
  let tab; for (let i = 0; i < 40 && !tab; i++) { await wait(500); try { tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'); } catch {} }
  const ws = new WebSocket(tab.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
  let id = 0, n = 0, t0 = 0, mark = 'page'; const on = {}, log = [], film = [];
  const seen = [];
  const cdp = (method, params = {}) => new Promise(r => { on[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
  ws.onmessage = m => {
    const d = JSON.parse(m.data);
    if (d.id) return on[d.id]?.(d);
    if (d.method === 'Runtime.consoleAPICalled') log.push(d.params.args.map(a => a.value).join(' ')), seen.push([Date.now() - t0, log.at(-1)]);
    if (d.method === 'Page.screencastFrame') {
      const t = Math.round(d.params.metadata.timestamp * 1000 - t0), name = `${String(n++).padStart(4, '0')}_${String(t).padStart(6, '0')}_${mark}.jpg`;
      fs.writeFileSync(path.join(out, name), Buffer.from(d.params.data, 'base64')); film.push(name);
      ws.send(JSON.stringify({ id: ++id, method: 'Page.screencastFrameAck', params: { sessionId: d.params.sessionId } }));
    }
  };
  const key = async (code, k, vk) => { await cdp('Input.dispatchKeyEvent', { type: 'rawKeyDown', code, key: k, windowsVirtualKeyCode: vk }); await wait(80); await cdp('Input.dispatchKeyEvent', { type: 'keyUp', code, key: k, windowsVirtualKeyCode: vk }); };
  for (const m of ['Runtime.enable', 'Page.enable', 'Page.bringToFront']) await cdp(m);
  await cdp('Emulation.setFocusEmulationEnabled', { enabled: true });
  await cdp('Page.startScreencast', { format: 'jpeg', quality: 70, maxWidth: 800, maxHeight: 450, everyNthFrame: 1 });
  t0 = Date.now(); await cdp('Page.navigate', { url: `${process.env.BASE || 'http://127.0.0.1:8070'}/index.html?a=perf` });
  while (!log.some(l => l.startsWith('PERF')) && Date.now() - t0 < 540000) await wait(200);
  mark = 'menu'; await wait(5000);
  mark = 'start'; await key('Enter', 'Enter', 13); await wait(14000);
  for (const [t, l] of seen) if (process.env.LOG) console.log(t, l.slice(0, 110));
  console.log(film.length, 'frames,', ((Date.now() - t0) / 1000).toFixed(1), 's'); console.log(log.find(l => /Using Device/.test(l)) || ''); console.log(log.filter(l => /error/i.test(l)).slice(0, 5).join('\n') || 'no errors');
} finally { process.platform === 'win32' ? spawn('taskkill', ['/F', '/T', '/PID', p.pid]) : p.kill('SIGKILL'); await wait(1500); try { fs.rmSync(dir, { recursive: true, force: true }); } catch {} process.exit(0); }
