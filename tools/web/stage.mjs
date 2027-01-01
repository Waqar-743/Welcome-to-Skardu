// Copy only the files used by the non-threaded Web export.
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import {join} from 'node:path';

const src = 'build/web', dst = process.argv[2];
const files = new Set(fs.readdirSync(src));
for (const name of files) {
  if (!['index.pck','deosai.pck'].includes(name) && fs.lstatSync(join(src, name)).size > 95_000_000)
    throw Error(`${name} exceeds 95 MB`);
}
function stage(name, size) {
  const path = join(dst, name);
  if (!fs.existsSync(path)) {
    if (!files.has(name) || !fs.lstatSync(join(src, name)).isFile()) throw Error('Missing ' + name);
    fs.copyFileSync(join(src, name), path);
  }
  const bytes = fs.statSync(path).size;
  if (!bytes || bytes > 95_000_000 || (size !== undefined && bytes !== size))
    throw Error(`Invalid size for ${name}: ${bytes} bytes`);
  return path;
}
async function hashed(name, ext, size) {
  if (!/^pack-[a-f0-9]{64}\.(bin|json)$/.test(name) || !name.endsWith(ext))
    throw Error('Invalid pack filename');
  const path = stage(name, size), hash = createHash('sha256');
  for await (const chunk of fs.createReadStream(path)) hash.update(chunk);
  if (name !== `pack-${hash.digest('hex')}.${ext}`) throw Error('Bad hash for ' + name);
  return path;
}
const html = fs.readFileSync(stage('index.html'), 'utf8');
const manifest = html.match(/const manifest = '([^']+)'/);
const config = html.match(/const cfg = (\{.*\}), dev =/);
if (!manifest || !config || !html.includes('href="credits.html"') || !html.includes('src="index.js"'))
  throw Error('Use the Sarfaranga Rally Web export with the split loader and credits link');
const {fileSizes, executable} = JSON.parse(config[1]);
if (executable !== 'index' || !fileSizes['index.wasm']) throw Error('Invalid Web export configuration');
stage('index.wasm', fileSizes['index.wasm']);
for (const name of ['index.js', 'index.audio.worklet.js', 'index.audio.position.worklet.js',
  'index.icon.png', 'index.apple-touch-icon.png', 'index.png', 'icon.png', 'loading.jpg', 'credits.html']) stage(name);
const map = html.match(/const mapManifest = '([^']+)'/);
const card = html.match(/const mapCard = (\{.*\});/);
if (!map || !card || map[1] === manifest[1]) throw Error('Missing separate Deosai download');
for (const [name, expected] of [[manifest[1], fileSizes['index.pck']], [map[1], JSON.parse(card[1]).total]]) {
  const {parts, total} = JSON.parse(fs.readFileSync(await hashed(name, 'json'), 'utf8'));
  let bytes = 0;
  for (const {file, size} of parts) {
    if (!Number.isInteger(size) || size < 1 || size > 40_000_000) throw Error('Invalid part size');
    await hashed(file, 'bin', size);
    bytes += size;
  }
  if (!bytes || bytes !== total || total !== expected) throw Error('Pack size mismatch');
}
