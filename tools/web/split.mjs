// node tools/web/split.mjs DIR
import fs from 'node:fs';
import {createHash} from 'node:crypto';

if (process.argv.length !== 3) throw Error('Usage: node tools/web/split.mjs DIR');
process.chdir(process.argv[2]);
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const pack = 'index.pck', page = 'index.html';
const total = fs.statSync(pack).size;
if (!total) throw Error('Empty index.pck');
let html = fs.existsSync(page) && fs.readFileSync(page, 'utf8');
// Upgrade the earlier rally export without re-exporting the game.
if (html && !html.includes("const manifest = ''")) {
  const config = html.match(/const cfg = (\{.*\}), dev =/);
  const head = html.match(/href="icon.png">([\s\S]*?)<style>/);
  if (!config || !head || !html.includes('new Engine(cfg).startGame'))
    throw Error('Export the Web preset with game/web/shell.html first');
  html = fs.readFileSync(new URL('../../game/web/shell.html', import.meta.url), 'utf8')
    .replace('$GODOT_HEAD_INCLUDE', head[1].trim()).replace('$GODOT_URL', 'index.js')
    .replace('$GODOT_CONFIG', config[1]);
}

// Keep the two title baselines identical to the first live menu frame.
if (html) for (const face of ['Plex', 'Naskh']) {
  const font = fs.readFileSync(new URL('../../game/fonts/' + face + '.ttf', import.meta.url));
  const family = face === 'Plex' ? 'IBM Plex Sans' : 'Noto Naskh Arabic';
  html = html.replace('local("' + family + '")', 'url(data:font/ttf;base64,' + font.toString('base64') + ')');
}

const parts = [], buffer = Buffer.allocUnsafe(Math.min(total, 40_000_000));
const fd = fs.openSync(pack, 'r');
for (let pos = 0; pos < total;) {
  const chunk = buffer.subarray(0, total - pos);
  let n = 0;
  while (n < chunk.length) {
    const count = fs.readSync(fd, chunk, n, chunk.length - n);
    if (!count) throw Error('Short read of index.pck');
    n += count;
  }
  const file = `pack-${hash(chunk)}.bin`;
  fs.writeFileSync(file, chunk);
  parts.push({file, size: n});
  pos += n;
}
fs.closeSync(fd);
const json = JSON.stringify({total, parts}) + '\n';
const name = `pack-${hash(json)}.json`;
fs.writeFileSync(name, json);
if (html) fs.writeFileSync(page, html.replace("const manifest = ''", `const manifest = '${name}'`));
fs.unlinkSync(pack);
console.log(name, parts.length, 'parts,', total, 'bytes');
