/** Unpacks the files written by tools/pack_map.py. */
export type Fetch = (file: string) => Promise<ArrayBuffer>;
export async function gunzip(data: ArrayBuffer): Promise<Uint8Array> {
  const head = new Uint8Array(data, 0, 2);
  if (head[0] !== 0x1f || head[1] !== 0x8b) return new Uint8Array(data);      // some servers unpack .gz themselves
  const s = new Blob([data]).stream().pipeThrough(new DecompressionStream('gzip'));
  return new Uint8Array(await new Response(s).arrayBuffer());
}
/** Second differences in three byte planes back to a height grid. */
export function grid(raw: Uint8Array, n: number, scale: number): Float32Array {
  const size = n * n, out = new Float32Array(size), up = new Int32Array(n);
  for (let y = 0, i = 0; y < n; y++) {
    let left = 0;
    for (let x = 0; x < n; x++, i++) {
      const z = raw[i]! | (raw[i + size]! << 8) | (raw[i + 2 * size]! << 16);
      up[x] = up[x]! + ((z >>> 1) ^ -(z & 1));
      left += up[x]!; out[i] = left * scale;
    }
  }
  return out;
}
export interface Shape { position: Float32Array; index: Uint32Array; color?: Uint8Array }
export function waterShape(b: Uint8Array): Shape {
  const d = new DataView(b.buffer, b.byteOffset), n = d.getInt32(0, true), ni = d.getInt32(4, true), lo = [8, 12, 16].map(o => d.getFloat32(o, true));
  const position = new Float32Array(n * 3), index = new Uint32Array(ni), step = [1 / 3.5, 1 / 64, 1 / 3.5]; let o = 20;
  for (let c = 0; c < 3; c++, o += n * 2) for (let i = 0, v = 0; i < n; i++) { v = (v + (b[o + i]! | (b[o + n + i]! << 8))) & 65535; position[i * 3 + c] = lo[c]! + v * step[c]!; }
  for (let i = 0, v = 0; i < ni; i++) { const z = b[o + i]! | (b[o + ni + i]! << 8) | (b[o + 2 * ni + i]! << 16); v += (z >>> 1) ^ -(z & 1); index[i] = v; }
  return { position, index };
}
export function horizonShapes(b: Uint8Array): Shape[] {
  const d = new DataView(b.buffer, b.byteOffset), out: Shape[] = []; let o = 4;
  for (let k = d.getInt32(0, true); k > 0; k--) {
    const n = d.getInt32(o, true), ni = d.getInt32(o + 4, true), f = [0, 1, 2, 3, 4, 5].map(i => d.getFloat32(o + 8 + i * 4, true)); o += 32;
    const position = new Float32Array(n * 3), color = new Uint8Array(n * 3), index = new Uint32Array(ni);
    for (let c = 0; c < 3; c++, o += n * 2) for (let i = 0, v = 0; i < n; i++) { v = (v + (b[o + i]! | (b[o + n + i]! << 8))) & 65535; position[i * 3 + c] = f[c]! + v / 65535 * (f[c + 3]! - f[c]!); }
    for (let c = 0; c < 3; c++, o += n) for (let i = 0, v = 0; i < n; i++) { v = (v + b[o + i]!) & 255; color[i * 3 + c] = v; }
    for (let i = 0, v = 0; i < ni; i++) { const z = b[o + i]! | (b[o + ni + i]! << 8) | (b[o + 2 * ni + i]! << 16); v += (z >>> 1) ^ -(z & 1); index[i] = v; }
    o += ni * 3; out.push({ position, index, color });
  }
  return out;
}
