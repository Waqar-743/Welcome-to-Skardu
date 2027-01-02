import { clamp } from '../core/types.ts';
export interface Zone { s0: number; s1: number; depth?: number; level?: number }
export interface StageFile {
  id: string; title: string; subtitle: string; base: number; length: number; half_width: number; step: number; difficulty: string; day: number; power_scale: number; latitude: number; longitude: number;
  checkpoints: number[]; jumps: number[]; crests: number[]; bumps: number[]; washboard?: Zone[]; fords: Zone[]; mud: Zone[]; boulders: Zone[]; exposed: Zone[]; hairpins: number[]; off_camber?: Zone[];
  crowd: [number, number, number][]; saplings: [number, number, number][]; clear_rects: [number, number, number, number][];
  x: number[]; y: number[]; z: number[]; curvature: number[]; sand: number[]; landmarks: { id: string; name: string; kind: string; x: number; y: number; z: number }[];
}
export interface Spot { x: number; y: number; z: number; dx: number; dz: number /* unit direction of travel */ }
export interface Place { s: number; lateral: number /* + = right of the centre in race direction */; distance: number }

/** The closed race line. s runs 0..length from the start line in race direction. */
export class Track {
  readonly file: StageFile; readonly length: number; readonly halfWidth: number; readonly step: number; readonly count: number;
  readonly x: Float32Array; readonly y: Float32Array; readonly z: Float32Array; readonly dx: Float32Array; readonly dz: Float32Array;
  readonly curvature: Float32Array; readonly sand: Float32Array; readonly checkpoints: number[];
  private readonly cells = new Map<number, number[]>();
  constructor(file: StageFile) {
    this.file = file; this.length = file.length; this.halfWidth = file.half_width; this.step = file.step; const n = this.count = file.x.length;
    this.x = Float32Array.from(file.x); this.y = Float32Array.from(file.y); this.z = Float32Array.from(file.z);
    this.curvature = Float32Array.from(file.curvature); this.sand = Float32Array.from(file.sand); this.checkpoints = file.checkpoints;
    this.dx = new Float32Array(n); this.dz = new Float32Array(n);
    for (let i = 0; i < n; i++) {
      const a = (i + n - 1) % n, b = (i + 1) % n, x = this.x[b]! - this.x[a]!, z = this.z[b]! - this.z[a]!, l = Math.hypot(x, z) || 1; this.dx[i] = x / l; this.dz[i] = z / l;
      const key = this.key(this.x[i]!, this.z[i]!); let c = this.cells.get(key); if (!c) this.cells.set(key, c = []); c.push(i);
    }
  }
  private key(x: number, z: number): number { return Math.floor(x / 64) * 4096 + Math.floor(z / 64); }
  wrap(s: number): number { s %= this.length; return s < 0 ? s + this.length : s; }
  index(s: number): number { return Math.round(this.wrap(s) / this.step) % this.count; }
  /** Signed shortest way along the lap from a to b. */
  gap(a: number, b: number): number { let d = this.wrap(b - a); if (d > this.length / 2) d -= this.length; return d; }
  curvatureAt(s: number): number { return this.curvature[this.index(s)]!; }  // 1/m, + turns right
  sandAt(s: number): number { return this.sand[this.index(s)]!; }
  at(s: number, right = 0, out: Spot = { x: 0, y: 0, z: 0, dx: 0, dz: -1 }): Spot {
    const u = this.wrap(s) / this.step, i = Math.floor(u) % this.count, j = (i + 1) % this.count, t = u - Math.floor(u);
    let dx = this.dx[i]! * (1 - t) + this.dx[j]! * t, dz = this.dz[i]! * (1 - t) + this.dz[j]! * t; const l = Math.hypot(dx, dz) || 1; dx /= l; dz /= l;
    out.x = this.x[i]! * (1 - t) + this.x[j]! * t - dz * right; out.z = this.z[i]! * (1 - t) + this.z[j]! * t + dx * right; out.y = this.y[i]! * (1 - t) + this.y[j]! * t; out.dx = dx; out.dz = dz;
    return out;
  }
  /** Nearest place on the track. With a hint (last s) it searches 60 m both ways only, which is cheap enough for every wheel. */
  locate(x: number, z: number, hint?: number, out: Place = { s: 0, lateral: 0, distance: 0 }): Place {
    let best = -1, bd = Infinity; const n = this.count;
    if (hint !== undefined) { const c = this.index(hint), r = Math.ceil(60 / this.step); for (let k = -r; k <= r; k++) { const i = (c + k + n) % n, d = (this.x[i]! - x) ** 2 + (this.z[i]! - z) ** 2; if (d < bd) { bd = d; best = i; } } }
    if (best < 0 || bd > 50 * 50) {
      const cx = Math.floor(x / 64), cz = Math.floor(z / 64);
      for (let r = 0; r < 60; r++) {
        for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) if (Math.max(Math.abs(a), Math.abs(b)) === r) for (const i of this.cells.get((cx + a) * 4096 + cz + b) ?? []) { const d = (this.x[i]! - x) ** 2 + (this.z[i]! - z) ** 2; if (d < bd) { bd = d; best = i; } }
        if (best >= 0 && bd < (r * 64) ** 2) break;
      }
    }
    const i = Math.max(best, 0), px = x - this.x[i]!, pz = z - this.z[i]!, along = px * this.dx[i]! + pz * this.dz[i]!;
    out.s = this.wrap(i * this.step + clamp(along, -this.step, this.step)); out.lateral = -px * this.dz[i]! + pz * this.dx[i]!; out.distance = Math.sqrt(bd); return out;
  }
  zone(list: Zone[] | undefined, s: number, margin = 0): Zone | undefined { return list?.find(q => s >= q.s0 - margin && s <= q.s1 + margin); }
}
