/** ground.rocks drawn as stones: four shapes in three levels of detail inside one BatchedMesh. A small pool of instances
 *  follows the eye; the footprint of every stone is the collision radius SIM uses. */
import { BatchedMesh, BufferAttribute, BufferGeometry, Color, IcosahedronGeometry, Matrix4, MeshLambertMaterial, Quaternion, Vector3, type Texture } from 'three';
import type { Context } from '../core/context.ts';
import { random, type Quality } from '../core/types.ts';
import type { Rock } from '../map/ground.ts';
import { patch } from './build.ts';

const POOL: Record<Quality, number> = { low: 420, medium: 700, high: 900 };
const REACH: Record<Quality, number> = { low: .6, medium: 1, high: 1.3 };
const CELL = 48;                                   // m
const DETAIL = [4, 2, 1];                          // icosahedron subdivisions per level: 500, 180, 80 triangles
const SHAPES = 4;
const GREY = { sarfaranga: .35, deosai: .82 };         // the scanned rock is brown: how far it is turned to grey on each map

function noise3(seed: number): (x: number, y: number, z: number) => number {
  const rnd = random(seed), table = new Float32Array(512); for (let i = 0; i < 512; i++) table[i] = rnd() * 2 - 1;
  const at = (x: number, y: number, z: number) => table[((x * 73856093) ^ (y * 19349663) ^ (z * 83492791)) & 511]!, ease = (t: number) => t * t * (3 - 2 * t);
  return (x, y, z) => {
    const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), u = ease(x - i), v = ease(y - j), w = ease(z - k), l = (a: number, b: number, t: number) => a + (b - a) * t;
    return l(l(l(at(i, j, k), at(i + 1, j, k), u), l(at(i, j + 1, k), at(i + 1, j + 1, k), u), v), l(l(at(i, j, k + 1), at(i + 1, j, k + 1), u), l(at(i, j + 1, k + 1), at(i + 1, j + 1, k + 1), u), v), w);
  };
}

/** A boulder of footprint radius 1, its base a little under y = 0: a lumpy ball with broken flat faces. */
function stone(shape: number, detail: number, granite: boolean): BufferGeometry {
  const noise = noise3(71 + shape), rnd = random(500 + shape);
  const cuts = Array.from({ length: 7 + shape }, () => ({ n: new Vector3(rnd() * 2 - 1, rnd() * 1.4 - .35, rnd() * 2 - 1).normalize(), d: .62 + rnd() * .3 }));
  const src = new IcosahedronGeometry(1, detail), pos = src.getAttribute('position'), out = new Float32Array(pos.count * 3), v = new Vector3();
  const sculpt = (p: Vector3): Vector3 => {
    const bump = noise(p.x * 1.7, p.y * 1.7, p.z * 1.7) * .22 + noise(p.x * 4.1, p.y * 4.1, p.z * 4.1) * .09 + noise(p.x * 9, p.y * 9, p.z * 9) * .035;
    p.multiplyScalar(1 + bump);
    for (const c of cuts) { const over = p.dot(c.n) - c.d; if (over > 0) p.addScaledVector(c.n, -over * .93); }
    return p;
  };
  for (let i = 0; i < pos.count; i++) sculpt(v.fromBufferAttribute(pos, i)).toArray(out, i * 3);
  // footprint exactly 1, squatter than a ball
  let reach = 0; for (let i = 0; i < pos.count; i++) reach = Math.max(reach, Math.hypot(out[i * 3]!, out[i * 3 + 2]!));
  const k = 1.04 / reach, squash = [.72, .6, .86, .66][shape]!;
  for (let i = 0; i < pos.count; i++) { out[i * 3]! *= k; out[i * 3 + 2]! *= k; out[i * 3 + 1] = out[i * 3 + 1]! * k * squash + .36 * squash; }
  const normal = new Float32Array(pos.count * 3), uv = new Float32Array(pos.count * 2), color = new Float32Array(pos.count * 3);
  const a = new Vector3(), b = new Vector3(), c = new Vector3(), n = new Vector3(), s = new Vector3(), centre = new Vector3(0, .36 * squash, 0);
  for (let t = 0; t < pos.count; t += 3) {
    a.fromArray(out, t * 3); b.fromArray(out, t * 3 + 3); c.fromArray(out, t * 3 + 6); n.crossVectors(s.subVectors(b, a), c.clone().sub(a)).normalize();
    const ax = Math.abs(n.x), ay = Math.abs(n.y), az = Math.abs(n.z);
    for (let j = 0; j < 3; j++) {
      const i = t + j, p = j === 0 ? a : j === 1 ? b : c;
      // mostly flat faces, a little rounded
      s.subVectors(p, centre).normalize().multiplyScalar(.28).addScaledVector(n, .72).normalize().toArray(normal, i * 3);
      uv[i * 2] = (ax > ay && ax > az ? p.z : p.x) * .46 + shape * .23; uv[i * 2 + 1] = (ay >= ax && ay >= az ? p.z : p.y) * .46;
      // soil-stained and shaded towards the ground, lichen on high granite
      const h = Math.min(1, Math.max(0, p.y / (.9 * squash))), grain = 1 + noise(p.x * 3, p.y * 3, p.z * 3) * .16;
      let r = (.52 + .48 * h ** .6) * grain, g = r, bl = r;
      if (granite) { const lichen = noise(p.x * 2.6 + 7, p.y * 2.6, p.z * 2.6); if (h > .45 && lichen > .24) { const w = Math.min(1, (lichen - .24) * 4); r *= 1 + .22 * w; g *= 1 + .02 * w; bl *= 1 - .52 * w; } }
      else { r *= 1 + .1 * (1 - h); bl *= 1 - .12 * (1 - h); }
      color[i * 3] = r; color[i * 3 + 1] = g; color[i * 3 + 2] = bl;
    }
  }
  src.dispose();
  const g = new BufferGeometry();
  g.setAttribute('position', new BufferAttribute(out, 3)); g.setAttribute('normal', new BufferAttribute(normal, 3)); g.setAttribute('uv', new BufferAttribute(uv, 2)); g.setAttribute('color', new BufferAttribute(color, 3));
  g.setIndex(new BufferAttribute(Uint16Array.from({ length: pos.count }, (_, i) => i), 1)); g.computeBoundingBox(); g.computeBoundingSphere(); return g;
}

export class Rocks {
  readonly mesh: BatchedMesh;
  private readonly rocks: Rock[]; private readonly matrices: Float32Array; private readonly shade: Float32Array; private readonly cells = new Map<number, number[]>();
  private readonly ids: number[][] = []; private size = 0; private reach = 1; private used = 0;
  private readonly m = new Matrix4(); private readonly c = new Color(); private lastX = 1e9; private lastZ = 1e9;

  constructor(ctx: Context, map: Texture) {
    const g = ctx.ground, granite = ctx.map === 'deosai';
    this.rocks = g.rocks;
    const shapes = Array.from({ length: SHAPES }, (_, k) => DETAIL.map(d => stone(k, d, granite)));
    const material = patch(new MeshLambertMaterial({ map, vertexColors: true }), 'stones-' + ctx.map, {}, { body: `diffuseColor.rgb = mix(diffuseColor.rgb, vec3(dot(diffuseColor.rgb, vec3(.25, .65, .1))), ${GREY[ctx.map]});` });
    const max = POOL.high, all = shapes.flat(), verts = all.reduce((n, q) => n + q.getAttribute('position').count, 0);
    this.mesh = new BatchedMesh(max, verts, verts, material);
    this.mesh.sortObjects = false; this.mesh.frustumCulled = false;
    for (const levels of shapes) this.ids.push(levels.map(q => this.mesh.addGeometry(q)));
    for (let i = 0; i < max; i++) { this.mesh.addInstance(this.ids[0]![0]!); this.mesh.setVisibleAt(i, false); this.mesh.setColorAt(i, this.c.set(0xffffff)); }
    // one fixed matrix and tint per rock
    this.matrices = new Float32Array(this.rocks.length * 16); this.shade = new Float32Array(this.rocks.length * 3);
    const q = new Quaternion(), turn = new Quaternion(), up = new Vector3(0, 1, 0), n = new Vector3(), at = new Vector3(), scale = new Vector3(), normal = { x: 0, y: 1, z: 0 }, rnd = random(31);
    const tints = (granite ? [0x8d8e8a, 0x7d807f, 0x9a968c] : [0xa89478, 0x8f8071, 0xb29a7a]).map(h => new Color(h));
    this.rocks.forEach((r, i) => {
      const reach = r.r * .8, west = g.height(r.x - reach, r.z), east = g.height(r.x + reach, r.z), north = g.height(r.x, r.z - reach), south = g.height(r.x, r.z + reach);
      g.normal(r.x, r.z, normal, Math.max(1, r.r)); q.setFromUnitVectors(up, n.set(normal.x, normal.y, normal.z)).multiply(turn.setFromAxisAngle(up, r.turn));
      // sink further where the ground falls away under the stone
      const dip = Math.max(0, Math.min(.3 * r.r, r.y - .5 * Math.min(west + east, north + south)));
      const tall = .84 + rnd() * .34;
      this.m.compose(at.set(r.x, r.y - .12 * r.r - dip, r.z), q, scale.set(r.r, r.r * tall, r.r)).toArray(this.matrices, i * 16);
      const t = tints[Math.floor(rnd() * tints.length)]!, v = .85 + rnd() * .3; this.shade.set([t.r * v * 1.5, t.g * v * 1.5, t.b * v * 1.5], i * 3);
      const key = Math.floor(r.x / CELL) * 4096 + Math.floor(r.z / CELL); let cell = this.cells.get(key); if (!cell) this.cells.set(key, cell = []); cell.push(i);
    });
    this.setQuality(ctx.settings.quality);
    ctx.adopt(this.mesh);
  }
  setQuality(q: Quality): void { this.size = POOL[q]; this.reach = REACH[q]; this.lastX = 1e9; }

  /** Refills the pool when the eye has moved. Nearest rings first, so the pool never runs out close by. */
  update(x: number, z: number): void {
    if ((x - this.lastX) ** 2 + (z - this.lastZ) ** 2 < 100) return;
    this.lastX = x; this.lastZ = z; let slot = 0;
    const cx = Math.floor(x / CELL), cz = Math.floor(z / CELL), rings = Math.ceil(620 * this.reach / CELL);
    for (let ring = 0; ring <= rings && slot < this.size; ring++)
      for (let a = -ring; a <= ring; a++) {
        const step = Math.abs(a) === ring ? 1 : Math.max(1, 2 * ring);
        for (let b = -ring; b <= ring; b += step) {
          const cell = this.cells.get((cx + a) * 4096 + cz + b); if (!cell) continue;
          for (let k = 0; k < cell.length && slot < this.size; k++) {
            const i = cell[k]!, r = this.rocks[i]!, d = Math.hypot(r.x - x, r.z - z) / this.reach;
            if (d > (r.r < .35 ? 70 : r.r < .9 ? 220 : 620)) continue;
            const level = d < 20 + r.r * 16 ? 0 : d < 60 + r.r * 70 ? 1 : 2;
            this.mesh.setGeometryIdAt(slot, this.ids[Math.min(SHAPES - 1, Math.floor(r.kind * SHAPES))]![level]!);
            this.mesh.setMatrixAt(slot, this.m.fromArray(this.matrices, i * 16));
            this.mesh.setColorAt(slot, this.c.fromArray(this.shade, i * 3));
            this.mesh.setVisibleAt(slot, true); slot++;
          }
        }
      }
    for (let i = slot; i < this.used; i++) this.mesh.setVisibleAt(i, false);
    this.used = slot;
  }
  get drawn(): number { return this.used; }
  dispose(): void { this.mesh.dispose(); (this.mesh.material as MeshLambertMaterial).dispose(); }
}
