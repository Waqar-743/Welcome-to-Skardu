import { Box3, type Camera, type DataTexture, Frustum, InstancedBufferAttribute, InstancedBufferGeometry, BufferAttribute, Matrix4, Mesh, ShaderMaterial, Sphere, type Texture, UniformsLib, UniformsUtils, Vector3 } from 'three';
import type { Quality } from '../core/types.ts';
import { FAR, NEAR, type Ground } from '../map/ground.ts';
import { COMMON, shared } from '../gfx/shared.ts';
import { type Baked, HEIGHTS } from './bake.ts';
import { GROUND_GLSL } from './ground.glsl.ts';

const CELLS = 32, MAX = 420;                       // one patch is 32 x 32 squares
const SPLIT: Record<Quality, number> = { low: 1.35, medium: 1.55, high: 2.5 };   // larger = finer ground farther away
/** The whole 16 km map as one instanced draw call. Patches halve towards the eye and melt into each other, so nothing pops. */
export class Terrain {
  readonly mesh: Mesh; readonly material: ShaderMaterial; patches = 0; private readonly slots: InstancedBufferAttribute; private readonly range = new Map<number, Float32Array>(); private readonly frustum = new Frustum(); private readonly matrix = new Matrix4(); private readonly box = new Box3(); private readonly list: [number, number, number, number, number][] = []; private split = 1.75;
  constructor(g: Ground, baked: Baked, maps: { color: Texture; relief: Texture; noise: DataTexture; satellite: Texture; land: Texture; sky: { value: Texture | null } }) {
    const geo = new InstancedBufferGeometry(), w = CELLS + 1, pos: number[] = [], idx: number[] = [];
    for (let z = 0; z < w; z++) for (let x = 0; x < w; x++) pos.push(x, 0, z);
    for (let z = 0; z < CELLS; z++) for (let x = 0; x < CELLS; x++) { const a = z * w + x; idx.push(a, a + w, a + 1, a + 1, a + w, a + w + 1); }
    for (let s = 0; s < 4; s++) for (let k = 0; k < CELLS; k++) {       // skirts close the last hairline gaps
      const [a, b] = ([[[k + 1, 0], [k, 0]], [[k, CELLS], [k + 1, CELLS]], [[0, k], [0, k + 1]], [[CELLS, k + 1], [CELLS, k]]] as [number, number][][])[s] as [[number, number], [number, number]], o = pos.length / 3; pos.push(a[0], 0, a[1], b[0], 0, b[1], a[0], 1, a[1], b[0], 1, b[1]); idx.push(o, o + 1, o + 2, o + 1, o + 3, o + 2);
    }
    geo.setAttribute('position', new BufferAttribute(new Float32Array(pos), 3)); geo.setIndex(idx); this.slots = new InstancedBufferAttribute(new Float32Array(MAX * 4), 4); this.slots.setUsage(35048); geo.setAttribute('patch', this.slots); geo.boundingSphere = new Sphere(new Vector3(), 1e6);
    this.material = new ShaderMaterial({ lights: true, defines: { MAP: g.id === 'deosai' ? 1 : 0, DETAIL: 2, FAST: 0, TEX: Math.log2((maps.color.image as { width: number }).width).toFixed(2), HALF_WIDTH: g.track.halfWidth.toFixed(2) },
      uniforms: { ...UniformsUtils.clone(UniformsLib.lights), ...shared(), uNear: { value: baked.near }, uFar: { value: baked.far }, uRoad: { value: baked.road }, uFarShade: { value: baked.farShade.texture }, uColor: { value: maps.color }, uRelief: { value: maps.relief }, uNoise: { value: maps.noise }, uSatellite: { value: maps.satellite }, uLand: { value: maps.land }, uSky: maps.sky },
      vertexShader: `${HEIGHTS} attribute vec4 patch_; varying vec3 vRay; varying vec3 vPos;
#include <common>
#include <shadowmap_pars_vertex>
float at(vec2 w) { return groundY(w); }
void main() {
  vec2 w = patch_.xy+position.xz*patch_.z; float y = at(w);
  float d = distance(vec3(w.x,y,w.y),cameraPosition); float k = smoothstep(.72,.97,d/patch_.w);
  vec2 even = patch_.xy+floor(position.xz*.5)*2.*patch_.z; vec2 odd = position.xz-floor(position.xz*.5)*2.;
  if (k > 0. && odd.x+odd.y > 0.) { float g; if (odd.x*odd.y > 0.) g = .5*(at(even+vec2(2.*patch_.z,0.))+at(even+vec2(0.,2.*patch_.z))); else g = .5*(at(even)+at(even+odd*2.*patch_.z)); y = mix(y,g,k); }
  y -= position.y*patch_.z*3.;
  vec3 transformed = vec3(w.x,y,w.y); vPos = transformed; vRay = transformed-cameraPosition; vec4 worldPosition = vec4(transformed,1.); vec3 transformedNormal = vec3(0.,1.,0.);
  #include <shadowmap_vertex>
  gl_Position = projectionMatrix*viewMatrix*worldPosition;
}`.replaceAll('patch_', 'aPatch'),
      fragmentShader: `precision highp sampler2DArray;
#include <common>
#include <packing>
#include <lights_pars_begin>
#include <shadowmap_pars_fragment>
#include <shadowmask_pars_fragment>
${COMMON}${GROUND_GLSL}` });
    geo.deleteAttribute('patch'); geo.setAttribute('aPatch', this.slots);
    this.mesh = new Mesh(geo, this.material); this.mesh.frustumCulled = false; this.mesh.receiveShadow = true; this.mesh.renderOrder = 20; this.bounds(g);
  }
  setQuality(q: Quality, weak = false): void { this.split = SPLIT[q] * (weak ? .85 : 1); const d = { low: 0, medium: 1, high: 2 }[q], f = q === 'low' || (weak && q === 'medium') ? 1 : 0; if (this.material.defines['DETAIL'] !== d || this.material.defines['FAST'] !== f) { this.material.defines['DETAIL'] = d; this.material.defines['FAST'] = f; this.material.needsUpdate = true; } }
  /** Lowest and highest ground per tile, for culling. */
  private bounds(g: Ground): void {
    let n = 128; const base = new Float32Array(n * n * 2), s = 128;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
      const x0 = -FAR.half + i * s, z0 = -FAR.half + j * s; let lo = Infinity, hi = -Infinity;
      if (x0 >= NEAR.x && z0 >= NEAR.z && x0 + s <= NEAR.x + NEAR.size && z0 + s <= NEAR.z + NEAR.size) for (let z = (z0 - NEAR.z) / 2, a = 0; a <= 64; a += 4) for (let x = (x0 - NEAR.x) / 2, b = 0; b <= 64; b += 4) { const y = g.near[(z + a) * NEAR.n + x + b]!; if (y < lo) lo = y; if (y > hi) hi = y; }
      else for (let a = 0; a <= 16; a++) for (let b = 0; b <= 16; b++) { const y = g.far[(j * 16 + a) * FAR.n + i * 16 + b]!; if (y < lo) lo = y; if (y > hi) hi = y; }
      base[(j * n + i) * 2] = lo - 6; base[(j * n + i) * 2 + 1] = hi + 6;
    }
    this.range.set(128, base);
    for (let size = 256, src = base; size <= 2048; size *= 2) { const m = n / 2, up = new Float32Array(m * m * 2); for (let j = 0; j < m; j++) for (let i = 0; i < m; i++) { let lo = Infinity, hi = -Infinity; for (const [a, b] of [[0, 0], [1, 0], [0, 1], [1, 1]] as const) { const o = ((j * 2 + b) * n + i * 2 + a) * 2; lo = Math.min(lo, src[o]!); hi = Math.max(hi, src[o + 1]!); } up[(j * m + i) * 2] = lo; up[(j * m + i) * 2 + 1] = hi; } this.range.set(size, up); src = up; n = m; }
  }
  update(camera: Camera): void {
    this.frustum.setFromProjectionMatrix(this.matrix.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse)); this.list.length = 0; const e = camera.position;
    for (let z = -FAR.half; z < FAR.half; z += 2048) for (let x = -FAR.half; x < FAR.half; x += 2048) this.visit(x, z, 2048, e);
    this.list.sort((a, b) => a[4] - b[4]); const n = Math.min(MAX, this.list.length), s = this.slots.array as Float32Array;      // near ground first: what it hides is never shaded
    for (let i = 0; i < n; i++) { const p = this.list[i]!; s[i * 4] = p[0]; s[i * 4 + 1] = p[1]; s[i * 4 + 2] = p[2]; s[i * 4 + 3] = p[3]; }
    this.patches = n; (this.mesh.geometry as InstancedBufferGeometry).instanceCount = n; this.slots.clearUpdateRanges(); this.slots.addUpdateRange(0, n * 4); this.slots.needsUpdate = true;
  }
  private visit(x: number, z: number, size: number, e: Vector3): void {
    const rs = Math.max(128, size), t = this.range.get(rs)!, m = 16384 / rs, o = (Math.floor((z + FAR.half) / rs) * m + Math.floor((x + FAR.half) / rs)) * 2, lo = t[o]!, hi = t[o + 1]!;
    this.box.min.set(x, lo, z); this.box.max.set(x + size, hi, z + size); if (!this.frustum.intersectsBox(this.box)) return;
    const d = this.box.distanceToPoint(e), inside = x >= NEAR.x && z >= NEAR.z && x + size <= NEAR.x + NEAR.size && z + size <= NEAR.z + NEAR.size;
    if ((size > 256 || (inside && size > 64)) && d < size * this.split) { const h = size / 2; this.visit(x, z, h, e); this.visit(x + h, z, h, e); this.visit(x, z + h, h, e); this.visit(x + h, z + h, h, e); }
    else this.list.push([x, z, size / CELLS, size * 2 * this.split, d]);
  }
  dispose(): void { this.mesh.geometry.dispose(); this.material.dispose(); }
}
