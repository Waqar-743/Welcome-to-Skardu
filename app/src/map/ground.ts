import { clamp, random, smooth, type MapId, type Surface } from '../core/types.ts';
import { grid, gunzip, horizonShapes, waterShape, type Fetch, type Shape } from './codec.ts';
import { Track, type StageFile } from './track.ts';

/** The detailed 2 m race area inside the 16 km map. */
export const NEAR = { x: 2816, z: -5120, n: 1537, cell: 2, size: 3072 } as const;
export const FAR = { half: 8192, n: 2049, cell: 8 } as const;
export interface Rock { x: number; y: number; z: number; r: number /* m */; turn: number; kind: number /* 0..1 picks a mesh */ }
export interface Normal { x: number; y: number; z: number }

/** The real map as plain numbers. Runs in the browser, in a worker and in Node: no three.js here. */
export class Ground {
  readonly id: MapId; readonly track: Track; readonly near: Float32Array; readonly far: Float32Array;
  readonly water: Shape; readonly horizon: Shape[]; readonly rocks: Rock[] = [];
  /** River and lake level on a 16 m grid over the race area; -1000 = dry. */
  readonly level = new Float32Array(193 * 193).fill(-1000);
  private readonly classes: Uint8Array; private readonly rockCells = new Map<number, Rock[]>();

  constructor(id: MapId, near: Float32Array, far: Float32Array, classes: Uint8Array, water: Shape, horizon: Shape[], stage: StageFile) {
    this.id = id; this.near = near; this.far = far; this.classes = classes; this.water = water; this.horizon = horizon; this.track = new Track(stage);
    for (let i = 0; i < water.position.length; i += 3) {
      const u = Math.round((water.position[i]! - NEAR.x) / 16), v = Math.round((water.position[i + 2]! - NEAR.z) / 16);
      if (u >= 0 && v >= 0 && u < 193 && v < 193) this.level[v * 193 + u] = water.position[i + 1]!;
    }
    this.scatterRocks();
  }
  /** Exact height of the drawn triangles. */
  height(x: number, z: number): number {
    const u = (x - NEAR.x) * .5, v = (z - NEAR.z) * .5, n = NEAR.n;
    if (u >= 0 && v >= 0 && u < n - 1 && v < n - 1) return tri(this.near, n, u, v);
    return tri(this.far, FAR.n, clamp((x + FAR.half) / 8, 0, FAR.n - 1.001), clamp((z + FAR.half) / 8, 0, FAR.n - 1.001));
  }
  normal(x: number, z: number, out: Normal = { x: 0, y: 1, z: 0 }, e = 1): Normal {
    const a = this.height(x - e, z) - this.height(x + e, z), b = this.height(x, z - e) - this.height(x, z + e), l = Math.hypot(a, 2 * e, b); out.x = a / l; out.y = 2 * e / l; out.z = b / l; return out;
  }
  inside(x: number, z: number, margin = 0): boolean { return x > NEAR.x + margin && z > NEAR.z + margin && x < NEAR.x + NEAR.size - margin && z < NEAR.z + NEAR.size - margin; }
  /** Surface of the water here, or -1000 on dry land. Water is deep where level - height is large. */
  waterLevel(x: number, z: number): number {
    const t = this.track, ford = t.file.fords.length ? this.ford(x, z) : -1000, u = Math.round((x - NEAR.x) / 16), v = Math.round((z - NEAR.z) / 16);
    return Math.max(ford, u < 0 || v < 0 || u > 192 || v > 192 ? -1000 : this.level[v * 193 + u]!);
  }
  private ford(x: number, z: number): number { for (const f of this.track.file.fords) { const p = this.track.at((f.s0 + f.s1) / 2); if (Math.abs(p.x - x) < 40 && Math.abs(p.z - z) < 40 && Math.abs((x - p.x) * p.dx + (z - p.z) * p.dz) < (f.s1 - f.s0) * .8) return f.level!; } return -1000; }
  /** `lateral` and `s` come from Track.locate; they decide between road, verge and open ground. */
  surface(x: number, z: number, s: number, lateral: number): Surface {
    const y = this.height(x, z); if (this.waterLevel(x, z) - y > .04) return 'water';
    const t = this.track, side = Math.abs(lateral), edge = t.halfWidth + .45 * Math.sin(s * .31) + .3 * Math.sin(s * .83);
    if (this.id === 'sarfaranga') { if (side < edge) return 'asphalt'; }
    else if (side < edge) return t.zone(t.file.mud, s) ? 'mud' : 'dirt';
    const c = this.classAt(x, z), steep = this.normal(x, z, { x: 0, y: 1, z: 0 }, 2).y < .8;
    if (this.id === 'deosai') return c === 4 || steep ? 'rock' : side < edge + 1.5 ? 'gravel' : 'grass';
    return c === 4 || steep ? 'rock' : 'sand';
  }
  classAt(x: number, z: number): number { const i = clamp(Math.floor((x - NEAR.x) / 4), 0, 767), j = clamp(Math.floor((z - NEAR.z) / 4), 0, 767); return this.classes[j * 768 + i]!; }
  clearZone(x: number, z: number): boolean { return this.track.file.clear_rects.some(([a, b, w, h]) => x > a && z > b && x < a + w && z < b + h); }

  /** Solid rocks with r >= .5 within `radius`. */
  rocksNear(x: number, z: number, radius: number, out: Rock[] = []): Rock[] {
    out.length = 0;
    for (let i = Math.floor((x - radius) / 32); i <= Math.floor((x + radius) / 32); i++) for (let j = Math.floor((z - radius) / 32); j <= Math.floor((z + radius) / 32); j++)
      for (const r of this.rockCells.get(i * 65536 + j) ?? []) if ((r.x - x) ** 2 + (r.z - z) ** 2 < (radius + r.r) ** 2) out.push(r);
    return out;
  }
  private scatterRocks(): void {
    const rnd = random(45186), t = this.track, place = { s: 0, lateral: 0, distance: 0 };
    const gauss = () => (rnd() + rnd() + rnd() + rnd() - 2) * 1.1;
    const add = (x: number, z: number, r: number, gap: number): void => {
      if (!this.inside(x, z, 8) || this.clearZone(x, z)) return; const y = this.height(x, z); if (this.waterLevel(x, z) > y - .3) return;
      if (t.locate(x, z, undefined, place).distance < t.halfWidth + gap + r) return;
      const rock = { x, y, z, r, turn: rnd() * 6.283, kind: rnd() }; this.rocks.push(rock);
      if (r >= .5) { const k = Math.floor(x / 32) * 65536 + Math.floor(z / 32); let c = this.rockCells.get(k); if (!c) this.rockCells.set(k, c = []); c.push(rock); }
    };
    const group = (x: number, z: number, big: number, gap: number): void => { add(x, z, big, gap); for (let k = 2 + Math.floor(rnd() * 5); k > 0; k--) add(x + gauss() * big * 3, z + gauss() * big * 3, rnd() < .25 ? .5 + rnd() * .4 : .1 + rnd() * .25, gap); };
    const deosai = this.id === 'deosai';
    for (let i = 0; i < (deosai ? 900 : 1100); i++) {
      const x = NEAR.x + rnd() * NEAR.size, z = NEAR.z + rnd() * NEAR.size, hollow = (this.height(x - 16, z) + this.height(x + 16, z) + this.height(x, z - 16) + this.height(x, z + 16)) / 4 - this.height(x, z);
      if (rnd() < clamp(.45 + hollow * .28, .12, .95)) group(x, z, .6 + rnd() * rnd() * 2.2, 5);
    }
    for (let s = 0; s < t.length; s += 17) { const p = t.at(s + rnd() * 17, (rnd() < .5 ? -1 : 1) * (t.halfWidth + 7 + rnd() * 30)); if (rnd() < .45) group(p.x, p.z, .55 + rnd() * .6, 4); }
    for (const q of t.file.boulders) for (let s = q.s0; s < q.s1; s += 7) for (const side of [-1, 1]) { const r = .6 + rnd() * .9, p = t.at(s + rnd() * 4, side * (t.halfWidth + 2.4 + r + rnd() * 3)); add(p.x, p.z, r, 2.2); }
  }
}
function tri(h: Float32Array, n: number, u: number, v: number): number {
  const i = Math.floor(u), j = Math.floor(v), q = j * n + i, a = u - i, b = v - j, p = h[q + 1]!, r = h[q + n]!;
  if (a + b < 1) return h[q]! + (p - h[q]!) * a + (r - h[q]!) * b;
  const t = h[q + n + 1]!; return t + (r - t) * (1 - a) + (p - t) * (1 - b);
}
export async function loadGround(id: MapId, fetchFile: Fetch): Promise<Ground> {
  const get = async (f: string) => gunzip(await fetchFile(`data/${id}/${f}`));
  const [near, far, surface, water, horizon, stage] = await Promise.all([get('near.bin'), get('far.bin'), get('surface.bin'), get('water.bin'), get('horizon.bin'), get('stage.json')]);
  return new Ground(id, grid(near!, NEAR.n, 1 / 256), grid(far!, FAR.n, .25), surface!, waterShape(water!), horizonShapes(horizon!), JSON.parse(new TextDecoder().decode(stage!)) as StageFile);
}
export { smooth };
