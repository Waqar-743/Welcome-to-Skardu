import { ClampToEdgeWrapping, DataTexture, DataUtils, FloatType, HalfFloatType, LinearFilter, LinearMipmapLinearFilter, NearestFilter, NoColorSpace, RedFormat, RGBAFormat, UnsignedByteType, type Vector3, Vector4, WebGLRenderTarget, type WebGLRenderer } from 'three';
import { FAR, NEAR, type Ground } from '../map/ground.ts';
import { ScreenPass } from '../gfx/screen.ts';
import { U } from '../gfx/shared.ts';

export const HEIGHTS = /* glsl */`
precision highp float; uniform highp sampler2D uNear; uniform highp sampler2D uFar;
const vec2 NEAR0 = vec2(${NEAR.x}., ${NEAR.z}.);
float bil(highp sampler2D t, vec2 u, int n) { ivec2 i = clamp(ivec2(floor(u)),ivec2(0),ivec2(n-2)); vec2 f = clamp(u-vec2(i),0.,1.);
  return mix(mix(texelFetch(t,i,0).r,texelFetch(t,i+ivec2(1,0),0).r,f.x),mix(texelFetch(t,i+ivec2(0,1),0).r,texelFetch(t,i+ivec2(1,1),0).r,f.x),f.y); }
bool nearArea(vec2 w) { vec2 q = w-NEAR0; return min(q.x,q.y) >= 0. && max(q.x,q.y) <= ${NEAR.size}.; }
float farY(vec2 w) { return bil(uFar,(w+${FAR.half}.)/8.,${FAR.n}); }
float groundY(vec2 w) { return nearArea(w) ? bil(uNear,(w-NEAR0)*.5,${NEAR.n}) : farY(w); }
`;
const SHADE = /* glsl */`${HEIGHTS}
varying vec2 vUv; uniform vec3 sun; uniform vec4 area; // origin, cell, count
float seen(vec3 p, vec3 d) { float t = area.z*1.5, k = 1.; for (int i=0;i<STEPS;i++) { vec3 q = p+d*t; float h = groundY(q.xz); k = min(k, (q.y-h)/t*WIDTH+.5); if (k <= 0. || q.y > 3400.) break; t += max(area.z*.8,t*.085); } return smoothstep(0.,1.,k); }
void main() {
  vec2 w = area.xy+floor(vUv*area.w)*area.z; float e = area.z; float y = groundY(w);
  vec3 n = normalize(vec3(groundY(w-vec2(e,0.))-groundY(w+vec2(e,0.)), 2.*e, groundY(w-vec2(0.,e))-groundY(w+vec2(0.,e))));
  vec3 p = vec3(w.x,y+.12*e,w.y); float sky = 0.;
  for (int a=0;a<8;a++) { float g = (float(a)+.5)*.7853982; vec2 d = vec2(cos(g),sin(g)); float top = 0.; float t = e*1.5; for (int i=0;i<9;i++) { top = max(top,(groundY(w+d*t)-y)/t); t *= 1.75; } float s = top/sqrt(1.+top*top); sky += 1.-s; }
  gl_FragColor = vec4(n.xz*.5+.5, sky/8., seen(p,sun));
}`;
/** Numbers of the map as textures, plus light that is worked out once: normals, open sky and the long shadows of dunes and mountains. */
export class Baked {
  readonly near: DataTexture; readonly far: DataTexture; readonly road: DataTexture; readonly shade: WebGLRenderTarget; readonly farShade: WebGLRenderTarget; private sun: Uint8Array = new Uint8Array(0);
  private readonly ground: Ground;
  constructor(g: Ground) {
    this.ground = g;
    const grid = (d: Float32Array, n: number) => { const t = new DataTexture(d as Float32Array<ArrayBuffer>, n, n, RedFormat, FloatType); t.minFilter = t.magFilter = NearestFilter; t.needsUpdate = true; return t; };
    this.near = grid(g.near, NEAR.n); this.far = grid(g.far, FAR.n); this.road = road(g);
    const shade = (n: number) => { const t = new WebGLRenderTarget(n, n, { type: UnsignedByteType, format: RGBAFormat, colorSpace: NoColorSpace, depthBuffer: false, generateMipmaps: true, minFilter: LinearMipmapLinearFilter, magFilter: LinearFilter, wrapS: ClampToEdgeWrapping, wrapT: ClampToEdgeWrapping, anisotropy: 4 }); return t; };
    this.shade = shade(NEAR.n); this.farShade = shade(FAR.n);
  }
  async light(r: WebGLRenderer, sun: Vector3): Promise<void> {
    const u = { uNear: { value: this.near }, uFar: { value: this.far }, sun: { value: sun }, area: { value: new Vector4(NEAR.x, NEAR.z, NEAR.cell, NEAR.n) } };
    const a = new ScreenPass(SHADE, u, { STEPS: 92, WIDTH: '26.' }); await a.strips(r, this.shade, 10); a.dispose();
    const b = new ScreenPass(SHADE, { ...u, area: { value: new Vector4(-FAR.half, -FAR.half, FAR.cell, FAR.n) } }, { STEPS: 62, WIDTH: '22.' }); await b.strips(r, this.farShade, 12); b.dispose();
    U.uShade.value = this.shade.texture; U.uShadeRect.value.set(NEAR.x - 1, NEAR.z - 1, 1 / (NEAR.n * NEAR.cell), 1);
    // a small copy for the processor: sunAt()
    const n = NEAR.n, px = new Uint8Array(n * n * 4); await r.readRenderTargetPixelsAsync(this.shade, 0, 0, n, n, px); const s = this.sun = new Uint8Array(n * n); for (let i = 0; i < s.length; i++) s[i] = px[i * 4 + 3]!;
  }
  sunAt(x: number, z: number): number { const i = Math.round((x - NEAR.x) / 2), j = Math.round((z - NEAR.z) / 2); return i < 0 || j < 0 || i >= NEAR.n || j >= NEAR.n || !this.sun.length ? 1 : this.sun[j * NEAR.n + i]! / 255; }
  dispose(): void { this.near.dispose(); this.far.dispose(); this.road.dispose(); this.shade.dispose(); this.farShade.dispose(); void this.ground; }
}
/** 4 m grid: metres from the centre of the road (signed), water level, and the distance along it as an angle that repeats every 24 m. */
export const ROAD = { n: 769, cell: 4, far: 60 } as const;
function road(g: Ground): DataTexture {
  const n = ROAD.n, t = g.track, near = new Float32Array(n * n).fill(ROAD.far ** 2), side = new Float32Array(n * n).fill(ROAD.far), along = new Float32Array(n * n), out = new Uint16Array(n * n * 4), half = DataUtils.toHalfFloat, R = Math.ceil(ROAD.far / ROAD.cell);
  for (let k = 0; k < t.count; k++) {
    const x = t.x[k]!, z = t.z[k]!, dx = t.dx[k]!, dz = t.dz[k]!, ci = Math.round((x - NEAR.x) / 4), cj = Math.round((z - NEAR.z) / 4);
    for (let j = Math.max(0, cj - R); j <= Math.min(n - 1, cj + R); j++) for (let i = Math.max(0, ci - R); i <= Math.min(n - 1, ci + R); i++) {
      const px = NEAR.x + i * 4 - x, pz = NEAR.z + j * 4 - z, d = px * px + pz * pz, q = j * n + i; if (d >= near[q]!) continue;
      near[q] = d; side[q] = Math.sign(-px * dz + pz * dx) * Math.min(Math.sqrt(d), ROAD.far); along[q] = k * t.step + px * dx + pz * dz; if (Math.abs(side[q]!) < 14) side[q] = -px * dz + pz * dx;
    }
  }
  let level = g.level; for (let pass = 0; pass < 3; pass++) { const b = level.slice(); for (let j = 1; j < 192; j++) for (let i = 1; i < 192; i++) if (level[j * 193 + i]! < -900) for (const o of [1, -1, 193, -193]) if (level[j * 193 + i + o]! > -900) b[j * 193 + i] = level[j * 193 + i + o]!; level = b; }
  for (let j = 0, q = 0; j < n; j++) for (let i = 0; i < n; i++, q++) {
    const x = NEAR.x + i * 4, z = NEAR.z + j * 4, u = i / 4, v = j / 4, a = Math.min(191, Math.floor(u)), b = Math.min(191, Math.floor(v)), c = [level[b * 193 + a]!, level[b * 193 + a + 1]!, level[b * 193 + 193 + a]!, level[b * 193 + 194 + a]!], w = [(1 - u + a) * (1 - v + b), (u - a) * (1 - v + b), (1 - u + a) * (v - b), (u - a) * (v - b)];
    let s = 0, m = 0; for (let k = 0; k < 4; k++) if (c[k]! > -900) { s += c[k]! * w[k]!; m += w[k]!; } let l = m > .01 ? s / m : -200; if (t.file.fords.length && Math.abs(side[q]!) < 40) l = Math.max(l, g.waterLevel(x, z)); const f = along[q]! / 24 * Math.PI * 2;
    out[q * 4] = half(side[q]!); out[q * 4 + 1] = half(Math.max(-200, l)); out[q * 4 + 2] = half(Math.cos(f)); out[q * 4 + 3] = half(Math.sin(f));
  }
  const tex = new DataTexture(out, n, n, RGBAFormat, HalfFloatType); tex.minFilter = tex.magFilter = LinearFilter; tex.needsUpdate = true; return tex;
}
