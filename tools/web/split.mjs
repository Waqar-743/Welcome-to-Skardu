// node tools/web/split.mjs DIR
import fs from 'node:fs';
import {createHash} from 'node:crypto';

if (process.argv.length !== 3) throw Error('Usage: node tools/web/split.mjs DIR');
process.chdir(process.argv[2]);
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const page = 'index.html';
let html = fs.readFileSync(page, 'utf8');
if (!html.includes("const manifest = ''") || !html.includes("const mapManifest = ''"))
  throw Error('Export the current Web preset and run game/web/pack.gd before splitting');
const card = JSON.parse(fs.readFileSync('deosai.json', 'utf8'));
if (!card.length || fs.statSync('deosai.pck').size !== card.total) throw Error('Invalid Deosai metadata');

// Keep the two title baselines identical to the first live menu frame.
if (html) for (const face of ['Plex', 'Naskh']) {
  const font = fs.readFileSync(new URL('../../game/fonts/' + face + '.ttf', import.meta.url));
  const family = face === 'Plex' ? 'IBM Plex Sans' : 'Noto Naskh Arabic';
  html = html.replace('local("' + family + '")', 'url(data:font/ttf;base64,' + font.toString('base64') + ')');
}

function split(pack, limit) {
  const total = fs.statSync(pack).size;
  if (!total) throw Error('Empty ' + pack);
  const parts = [], buffer = Buffer.allocUnsafe(Math.min(total, limit));
  const fd = fs.openSync(pack, 'r');
  for (let pos = 0; pos < total;) {
    const chunk = buffer.subarray(0, total - pos);
    let n = 0;
    while (n < chunk.length) {
      const count = fs.readSync(fd, chunk, n, chunk.length - n);
      if (!count) throw Error('Short read of ' + pack);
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
  console.log(pack, name, parts.length, 'parts,', total, 'bytes');
  return name;
}
const main = split('index.pck', 40_000_000);
const map = split('deosai.pck', 10_000_000);
fs.writeFileSync(page, html
  .replace("const manifest = ''", "const manifest = '"+main+"'")
  .replace("const mapManifest = ''", "const mapManifest = '"+map+"'")
  .replace('const mapCard = null', 'const mapCard = '+JSON.stringify(card).replaceAll('<', '\\u003c')));
for (const file of ['index.pck', 'deosai.pck', 'deosai.json']) fs.unlinkSync(file);
