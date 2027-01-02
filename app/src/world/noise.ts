import { Data3DTexture, DataTexture, LinearFilter, LinearMipmapLinearFilter, NoColorSpace, RGBAFormat, RepeatWrapping, RGFormat } from 'three';
import { random } from '../core/types.ts';
/** Tiling soft noise, four different fields in one texture. r, g: cloudy, b: finer, a: ridged. */
export function noise2d(n = 512): DataTexture {
  const out = new Uint8Array(n * n * 4), rnd = random(77), f = new Float32Array(n * n);
  for (let c = 0; c < 4; c++) {
    f.fill(0); let amp = 1, lo = Infinity, hi = -Infinity;
    for (let cells = c === 2 ? 16 : 4; cells <= 256; cells *= 2, amp *= c === 2 ? .7 : .55) {
      const g = new Float32Array(cells * cells); for (let i = 0; i < g.length; i++) g[i] = rnd();
      for (let y = 0; y < n; y++) {
        const v = y * cells / n, j = Math.floor(v), ty = v - j, sy = ty * ty * ty * (ty * (ty * 6 - 15) + 10), a = j * cells, b = ((j + 1) % cells) * cells;
        for (let x = 0; x < n; x++) { const u = x * cells / n, i = Math.floor(u), tx = u - i, sx = tx * tx * tx * (tx * (tx * 6 - 15) + 10), k = (i + 1) % cells;
          const p = g[a + i]!, q = g[a + k]!, r = g[b + i]!, s = g[b + k]!, w = p + (q - p) * sx + (r - p + (p - q - r + s) * sx) * sy; f[y * n + x]! += amp * (c === 3 ? 1 - Math.abs(2 * w - 1) : w); }
      }
    }
    for (const v of f) { if (v < lo) lo = v; if (v > hi) hi = v; }
    const m = (lo + hi) / 2, k = 1.25 / (hi - lo); for (let i = 0; i < f.length; i++) out[i * 4 + c] = Math.max(0, Math.min(255, ((f[i]! - m) * k + .5) * 255));
  }
  const t = new DataTexture(out, n, n, RGBAFormat); t.wrapS = t.wrapT = RepeatWrapping; t.magFilter = LinearFilter; t.minFilter = LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = 4; t.colorSpace = NoColorSpace; t.needsUpdate = true; return t;
}
/** r: billowy base for clouds (smooth noise carved by cells), g: small cells for the edges. */
export function noise3d(n = 48): Data3DTexture {
  const out = new Uint8Array(n * n * n * 2), rnd = random(5);
  const cells = (c: number) => { const p = new Float32Array(c * c * c * 3); for (let i = 0; i < p.length; i++) p[i] = rnd(); return (x: number, y: number, z: number): number => {
    const u = x * c, v = y * c, w = z * c, i = Math.floor(u), j = Math.floor(v), k = Math.floor(w); let best = 9;
    for (let a = -1; a < 2; a++) for (let b = -1; b < 2; b++) for (let d = -1; d < 2; d++) { const o = (((k + d + c) % c) * c + ((j + b + c) % c)) * c + ((i + a + c) % c), dx = i + a + p[o * 3]! - u, dy = j + b + p[o * 3 + 1]! - v, dz = k + d + p[o * 3 + 2]! - w, q = dx * dx + dy * dy + dz * dz; if (q < best) best = q; }
    return 1 - Math.min(1, Math.sqrt(best)); }; };
  const value = (c: number) => { const g = new Float32Array(c * c * c); for (let i = 0; i < g.length; i++) g[i] = rnd(); const s = (t: number) => t * t * (3 - 2 * t); return (x: number, y: number, z: number): number => {
    const u = x * c, v = y * c, w = z * c, i = Math.floor(u), j = Math.floor(v), k = Math.floor(w), a = s(u - i), b = s(v - j), d = s(w - k), at = (p: number, q: number, r: number) => g[((r % c) * c + (q % c)) * c + (p % c)]!, l = (p: number, q: number, t: number) => p + (q - p) * t;
    return l(l(l(at(i, j, k), at(i + 1, j, k), a), l(at(i, j + 1, k), at(i + 1, j + 1, k), a), b), l(l(at(i, j, k + 1), at(i + 1, j, k + 1), a), l(at(i, j + 1, k + 1), at(i + 1, j + 1, k + 1), a), b), d); }; };
  const w1 = cells(4), w2 = cells(8), w3 = cells(14), v1 = value(4), v2 = value(8), v3 = value(16);
  for (let z = 0, o = 0; z < n; z++) for (let y = 0; y < n; y++) for (let x = 0; x < n; x++, o += 2) {
    const a = x / n, b = y / n, c = z / n, base = v1(a, b, c) * .55 + v2(a, b, c) * .3 + v3(a, b, c) * .15, cell = w1(a, b, c) * .65 + w2(a, b, c) * .35;
    out[o] = Math.max(0, Math.min(255, (base * .55 + cell * .62 - .08) * 255)); out[o + 1] = (w2(a, b, c) * .55 + w3(a, b, c) * .45) * 255;
  }
  const t = new Data3DTexture(out, n, n, n); t.format = RGFormat; t.wrapS = t.wrapT = t.wrapR = RepeatWrapping; t.minFilter = t.magFilter = LinearFilter; t.unpackAlignment = 1; t.needsUpdate = true; return t;
}
