/** Dry shrubs, tussocks and the Deosai meadow (crossed cards), the trees of the valley, and their distant cut-outs. */
import {
  BatchedMesh, BufferAttribute, BufferGeometry, Color, DoubleSide, InstancedBufferAttribute, InstancedMesh, Matrix4, MeshLambertMaterial, PlaneGeometry, Quaternion, Vector3, type Texture,
} from 'three';
import type { Context } from '../core/context.ts';
import { random, type Quality } from '../core/types.ts';
import { patch } from './build.ts';
import type { Solid } from './index.ts';

const CELL = 40;                                                 // m
const SHRUB_REACH: Record<Quality, number> = { low: 90, medium: 140, high: 200 };
const SHRUB_POOL: Record<Quality, number> = { low: 900, medium: 2000, high: 3200 };
const TREE_NEAR: Record<Quality, number> = { low: 70, medium: 130, high: 190 };     // m: 3D tree; beyond: cut-out
const NO_FLIP: [string, string] = ['#include <normal_fragment_begin>', 'vec3 normal = normalize(vNormal); vec3 nonPerturbedNormal = normal;'];
interface Plant { x: number; y: number; z: number; w: number; h: number; tile: number; turn: number; r: number; g: number; b: number }

/** Thousands of small card plants; only those near the eye are in the instance buffer. */
export class Scrub {
  readonly mesh: InstancedMesh;
  private readonly cells = new Map<number, Plant[]>(); private readonly tile: InstancedBufferAttribute; private readonly uniforms = { uFade: { value: 140 } };
  private pool = 2000; private reach = 140; private lastX = 1e9; private lastZ = 1e9; private readonly m = new Matrix4(); private readonly c = new Color();
  private readonly q = new Quaternion(); private readonly up = new Vector3(0, 1, 0); private readonly at = new Vector3(); private readonly size = new Vector3();

  private readonly bias: number;
  constructor(ctx: Context, map: Texture, plants: Plant[], bias: number, key: string) {
    this.bias = bias;
    for (const p of plants) { const k = Math.floor(p.x / CELL) * 4096 + Math.floor(p.z / CELL); let c = this.cells.get(k); if (!c) this.cells.set(k, c = []); c.push(p); }
    const a = new PlaneGeometry(1, 1); a.translate(0, .5, 0); const b = a.clone(); b.rotateY(Math.PI / 2);
    const g = new BufferGeometry(), join = (name: 'position' | 'uv') => new BufferAttribute(Float32Array.from([...a.getAttribute(name).array, ...b.getAttribute(name).array]), name === 'uv' ? 2 : 3);
    g.setAttribute('position', join('position')); g.setAttribute('uv', join('uv')); g.setAttribute('normal', new BufferAttribute(new Float32Array(Array.from({ length: 8 }, () => [0, 1, 0]).flat()), 3));
    g.setIndex([...a.index!.array, ...[...a.index!.array].map(i => i + 4)]);
    this.tile = new InstancedBufferAttribute(new Float32Array(SHRUB_POOL.high), 1); g.setAttribute('aTile', this.tile);
    const material = patch(new MeshLambertMaterial({ map, alphaTest: .36, side: DoubleSide }), key, {
      head: 'attribute float aTile; uniform float uFade;',
      body: /* glsl */`
{ vec3 base = instanceMatrix[3].xyz; float d = distance(cameraPosition.xz, base.xz);
  transformed *= 1. - smoothstep(uFade*.72, uFade*.98, d);
  transformed.x += position.y*position.y*sin(uTime*1.9 + base.x*.7 + base.z*1.3)*.05; }`,
      replace: [['#include <uv_vertex>', '#include <uv_vertex>\nvMapUv = vec2(mod(aTile, 2.) + uv.x*.98 + .01, floor(aTile*.5) + .99 - uv.y*.98)*.5;']],
    }, { replace: [NO_FLIP], body: 'diffuseColor.rgb *= mix(.55, 1.08, smoothstep(0., .75, 1. - fract(vMapUv.y*2.)));' }, this.uniforms);
    this.mesh = new InstancedMesh(g, material, SHRUB_POOL.high);
    this.mesh.setColorAt(0, this.c.set(0xffffff)); this.mesh.frustumCulled = false; this.mesh.count = 0;
    this.setQuality(ctx.settings.quality); ctx.adopt(this.mesh, { cast: false });
  }
  setQuality(q: Quality): void { this.pool = SHRUB_POOL[q]; this.reach = SHRUB_REACH[q] * this.bias; this.uniforms.uFade.value = this.reach; this.lastX = 1e9; }

  update(x: number, z: number): void {
    if ((x - this.lastX) ** 2 + (z - this.lastZ) ** 2 < 144) return;
    this.lastX = x; this.lastZ = z; let n = 0;
    const cx = Math.floor(x / CELL), cz = Math.floor(z / CELL), rings = Math.ceil((this.reach + 14) / CELL);
    for (let ring = 0; ring <= rings && n < this.pool; ring++)
      for (let a = -ring; a <= ring; a++) {
        const step = Math.abs(a) === ring ? 1 : Math.max(1, 2 * ring);
        for (let b = -ring; b <= ring; b += step) {
          const cell = this.cells.get((cx + a) * 4096 + cz + b); if (!cell) continue;
          for (let k = 0; k < cell.length && n < this.pool; k++) {
            const p = cell[k]!; if ((p.x - x) ** 2 + (p.z - z) ** 2 > (this.reach + 12) ** 2) continue;
            this.mesh.setMatrixAt(n, this.m.compose(this.at.set(p.x, p.y, p.z), this.q.setFromAxisAngle(this.up, p.turn), this.size.set(p.w, p.h, p.w)));
            this.mesh.setColorAt(n, this.c.setRGB(p.r, p.g, p.b)); this.tile.array[n] = p.tile; n++;
          }
        }
      }
    this.mesh.count = n; this.mesh.instanceMatrix.needsUpdate = true; this.mesh.instanceColor!.needsUpdate = true; this.tile.needsUpdate = true;
  }
  dispose(): void { this.mesh.geometry.dispose(); (this.mesh.material as MeshLambertMaterial).dispose(); this.mesh.dispose(); }
}

const plant = (x: number, y: number, z: number, w: number, h: number, tile: number, turn: number, c: number, v: number): Plant => {
  const r = ((c >> 16) & 255) / 255 * v, g = ((c >> 8) & 255) / 255 * v, b = (c & 255) / 255 * v; return { x, y, z, w, h, tile, turn, r, g, b };
};

/** Where the dry plants grow: in loose groups beyond the road, thick by water, none on deep sand. */
export function shrubs(ctx: Context): Plant[] {
  const g = ctx.ground, t = g.track, rnd = random(9507), out: Plant[] = [], deosai = ctx.map === 'deosai', snow = ctx.weather === 'snow';
  const gauss = () => (rnd() + rnd() + rnd() + rnd() - 2) * 1.7;
  const place = { s: 0, lateral: 0, distance: 0 }, slope = { x: 0, y: 1, z: 0 };
  // scrub.webp: 0 olive bush, 1 purple-grey broom, 2 straw tussock, 3 bare twigs
  const tint = deosai ? [0x9fa25a, 0xa8925c, 0xcdb46c, 0x9a8a6c] : [0xc4c2a2, 0xbcae9c, 0xd2c4a0, 0xb4a58c];
  const add = (x: number, z: number, tile: number, h: number, wide: number): void => {
    if (!g.inside(x, z, 4) || g.clearZone(x, z) || g.waterLevel(x, z) > g.height(x, z) - .06) return;
    if (t.locate(x, z, undefined, place).distance < t.halfWidth + 2.6) return;
    g.normal(x, z, slope, 1); if (slope.y < .86) return;                // nothing grows on the steep faces, and a card there looks afloat
    if (snow && rnd() < .55) return;                                    // half lie buried, the rest stand with their feet in the snow
    out.push(plant(x, g.height(x, z) - h * (snow ? .35 : .05), z, h * wide, h, tile, rnd() * 6.3, snow ? 0xd2d2d6 : tint[tile]!, .82 + rnd() * .36));
  };
  for (let start = 0; start < t.length; start += 100)
    for (let group = 0; group < (deosai ? 22 : 46); group++) {
      const s = start + rnd() * 100; if (!deosai && rnd() < .69 * t.sandAt(s)) continue;
      const side = rnd() < .5 ? -1 : 1, p = t.at(s, side * (t.halfWidth + 3.5 + 62 * rnd() ** 1.6));
      const kind = rnd() < .5 ? 2 : Math.floor(rnd() * (deosai ? 3 : 4));
      for (let j = 2 + Math.floor(rnd() * 6); j > 0; j--) {
        const tile = rnd() < .75 ? kind : 2, h = deosai ? .18 + .34 * rnd() ** 1.5 : tile === 2 ? .26 + .55 * rnd() ** 1.6 : .3 + .95 * rnd() ** 2;
        add(p.x + gauss() * 2.4, p.z + gauss() * 2.4, tile, h, .85 + rnd() * .45);
      }
    }
  // dense buckthorn-like scrub along the water
  for (const s of [...(t.file as { rivers?: number[] }).rivers ?? [], ...t.file.fords.map(z => (z.s0 + z.s1) / 2)])
    for (let i = 0; i < 220; i++) { const side = rnd() < .5 ? -1 : 1, p = t.at(s + gauss() * 22, side * (t.halfWidth + 3 + 40 * rnd() ** 1.5)); add(p.x, p.z, rnd() < .6 ? 0 : 2, .35 + .8 * rnd(), 1.15); }
  // loose tufts everywhere near the road, beyond the renderer's own grass
  for (let s = 0; s < t.length; s += 2.6) { const side = rnd() < .5 ? -1 : 1, p = t.at(s + rnd() * 2, side * (t.halfWidth + 3 + 24 * rnd() * rnd())); if (!deosai && rnd() < .55 * t.sandAt(s)) continue; add(p.x, p.z, 2, deosai ? .16 + .16 * rnd() : .24 + .34 * rnd(), 1.15); }
  return out;
}

/** Deosai: sedge, cotton grass and late flowers in strips along the jeep track. */
export function meadow(ctx: Context): Plant[] {
  const g = ctx.ground, t = g.track, rnd = random(84023), out: Plant[] = [], place = { s: 0, lateral: 0, distance: 0 }, snow = ctx.weather === 'snow';
  const gauss = () => (rnd() + rnd() + rnd() + rnd() - 2) * 1.7;
  for (let s = 0; s < t.length; s += 100 / 60) {
    const side = rnd() < .5 ? -1 : 1, centre = t.at(s + rnd() * 2, side * (t.halfWidth + .8 + 24 * rnd() ** 3));
    const wet = centre.y - g.waterLevel(centre.x, centre.z) < 2, kind = rnd() < .42 ? 0 : rnd() < .5 ? 1 : rnd() < .6 ? 2 : 3;
    for (let j = 5 + Math.floor(rnd() * 6); j > 0; j--) {
      const along = gauss() * 1.6, across = gauss() * .55, x = centre.x + centre.dx * along - centre.dz * across, z = centre.z + centre.dz * along + centre.dx * across;
      if (t.locate(x, z, undefined, place).distance < t.halfWidth + .4 || g.waterLevel(x, z) > g.height(x, z) - .05) continue;
      if (snow && rnd() < .82) continue;                                  // under snow only a few sedge tips show, no flowers
      const tile = j % 3 && !snow ? kind : 0, h = (.13 + rnd() * .15) * (wet || kind === 3 ? 1.4 : 1);
      out.push(plant(x, g.height(x, z) - (snow ? h * .4 : .03), z, h * (tile < 2 ? 1.1 + rnd() * .6 : 1.15), h, tile, rnd() * 6.3, tile === 1 ? 0xc4c4b4 : 0xb6c0a8, .68 + rnd() * .3));
    }
  }
  return out;
}

// ---------------------------------------------------------------- trees
interface Wood { pos: number[]; nor: number[]; uv: number[]; col: number[] }
const put = (w: Wood, p: Vector3, n: Vector3, u: number, v: number, c: Color, k = 1): void => { w.pos.push(p.x, p.y, p.z); w.nor.push(n.x, n.y, n.z); w.uv.push(u, v); w.col.push(c.r * k, c.g * k, c.b * k); };
/** A tapering limb, bark from the right half of tree.webp. */
function limb(w: Wood, a: Vector3, b: Vector3, r0: number, r1: number, c: Color, sides = 5): void {
  const d = b.clone().sub(a).normalize(), x = new Vector3().crossVectors(d, Math.abs(d.y) < .9 ? new Vector3(0, 1, 0) : new Vector3(1, 0, 0)).normalize(), y = new Vector3().crossVectors(d, x), len = Math.min(1, a.distanceTo(b) / 4);
  for (let i = 0; i < sides; i++) {
    const ring = (o: Vector3, r: number, k: number) => { const t = k / sides * Math.PI * 2, n = x.clone().multiplyScalar(Math.cos(t)).addScaledVector(y, Math.sin(t)); return { p: o.clone().addScaledVector(n, r), n }; };
    const p0 = ring(a, r0, i), p1 = ring(a, r0, i + 1), p2 = ring(b, r1, i + 1), p3 = ring(b, r1, i), u0 = .5 + .5 * i / sides, u1 = .5 + .5 * (i + 1) / sides;
    for (const [v, u, h] of [[p0, u0, 0], [p1, u1, 0], [p2, u1, 1], [p0, u0, 0], [p2, u1, 1], [p3, u0, 1]] as const) put(w, v.p, v.n, u * .98 + .005, h * len * .95 + .02, c);
  }
}
/** One card of leaves. */
function leaf(w: Wood, at: Vector3, right: Vector3, up: Vector3, normal: Vector3, tile: number, c: Color, shade: number): void {
  const u0 = (tile % 2) * .25 + .004, v0 = Math.floor(tile / 2) * .5 + .006, du = .242, dv = .488;
  const p = (i: number, j: number) => at.clone().addScaledVector(right, i - .5).addScaledVector(up, j - .5);
  for (const [i, j] of [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]] as const) put(w, p(i, j), normal, u0 + du * i, v0 + dv * (1 - j), c, shade);
}
interface Species { height: number; trunk: number; crown: [number, number, number, number] /* centre y, rx, ry, cards */; card: number; droop: number; colours: number[]; berries?: boolean }
const SPECIES: Species[] = [
  { height: 14.5, trunk: .24, crown: [8.6, 1.55, 6.4, 330], card: .95, droop: 0, colours: [0xffd23c, 0xf2b81e, 0xe8c945, 0xc9c24a] },       // poplar, turned gold
  { height: 5.4, trunk: .2, crown: [3.6, 2.7, 1.9, 260], card: .95, droop: .1, colours: [0xd8782e, 0xbc5626, 0xcf962e, 0xa04e2c] },         // apricot, red-orange
  { height: 7, trunk: .3, crown: [4.5, 3.4, 2.4, 300], card: 1.1, droop: .75, colours: [0xd9c94a, 0xb9bc48, 0xe4b93a, 0x9fa844] },         // willow, olive-gold
  { height: 1.9, trunk: .06, crown: [1, 1.15, .85, 90], card: .58, droop: .1, colours: [0xaab48a, 0x98a67c, 0xbcbc8e, 0x8c9c74], berries: true },   // sea buckthorn
];
function tree(kind: number): BufferGeometry {
  const s = SPECIES[kind]!, rnd = random(3100 + kind), w: Wood = { pos: [], nor: [], uv: [], col: [] }, bark = new Color(kind === 0 ? 0xd8d2c0 : 0x9a8a76), c = new Color();
  const [cy, rx, ry, cards] = s.crown, base = new Vector3(0, -.15, 0), top = new Vector3((rnd() - .5) * .4, s.height * (kind === 0 ? .86 : .52), (rnd() - .5) * .4);
  limb(w, base, top, s.trunk * 1.25, s.trunk * .35, bark, 6);
  for (let i = 0; i < (kind === 3 ? 5 : 9); i++) {
    const t = .3 + .65 * rnd(), from = new Vector3().lerpVectors(base, top, kind === 3 ? .1 : t), a = rnd() * 6.3;
    const to = new Vector3(Math.cos(a) * rx * .75, kind === 0 ? from.y + 2 + rnd() * 2 : cy + (rnd() - .35) * ry, Math.sin(a) * rx * .75);
    limb(w, from, to, s.trunk * (1 - t) * .8 + .03, .015, bark, 4);
  }
  const at = new Vector3(), out = new Vector3(), right = new Vector3(), up = new Vector3(), normal = new Vector3();
  for (let i = 0; i < cards; i++) {
    // mostly on the outer shell, where light and silhouette are
    out.set(rnd() * 2 - 1, rnd() * 2 - 1, rnd() * 2 - 1); if (out.lengthSq() > 1 || out.lengthSq() < .01) { i--; continue; }
    out.normalize(); const deep = .55 + .45 * rnd() ** .4, pinch = kind === 0 ? 1 - .55 * Math.max(0, out.y) ** 2 : 1;
    at.set(out.x * rx * deep * pinch, cy + out.y * ry * deep, out.z * rx * deep * pinch);
    if (s.droop > .5) at.y -= rnd() * 1.2 * Math.hypot(out.x, out.z);
    right.set(-out.z, (rnd() - .5) * .6, out.x).normalize();
    up.set(out.x * .35 + (rnd() - .5) * .5, 1 - s.droop * 1.9 + (rnd() - .5) * .5, out.z * .35 + (rnd() - .5) * .5).normalize();
    normal.set(out.x, out.y * .6 + .55, out.z).normalize(); c.set(s.colours[Math.floor(rnd() * s.colours.length)]!);
    const size = s.card * (.75 + rnd() * .5);
    leaf(w, at, right.multiplyScalar(size), up.multiplyScalar(size), normal, Math.floor(rnd() * 4), c, (.62 + .5 * (out.y * .5 + .5)) * (.6 + .4 * deep));
    if (s.berries && i % 5 === 0) { c.set(0xff8a14); const q = at.clone().addScaledVector(out, .12); leaf(w, q, new Vector3(.09, 0, 0), new Vector3(0, .09, 0), normal, 1, c, 1.3); }
  }
  const g = new BufferGeometry();
  g.setAttribute('position', new BufferAttribute(new Float32Array(w.pos), 3)); g.setAttribute('normal', new BufferAttribute(new Float32Array(w.nor), 3)); g.setAttribute('uv', new BufferAttribute(new Float32Array(w.uv), 2)); g.setAttribute('color', new BufferAttribute(new Float32Array(w.col), 3));
  g.setIndex(new BufferAttribute(Uint16Array.from({ length: w.pos.length / 3 }, (_, i) => i), 1)); g.computeBoundingBox(); g.computeBoundingSphere(); return g;
}

interface Tree { kind: number; x: number; y: number; z: number; scale: number; wide: number; shade: number; turn: number }
export class Trees {
  readonly near: BatchedMesh; readonly far: InstancedMesh; readonly solids: Solid[] = [];
  private readonly list: Tree[] = []; private readonly state: Uint8Array; private reach = 130; private readonly uniforms = { uNear: { value: 130 } }; private readonly drawnFar: number;

  constructor(ctx: Context, atlas: Texture, cards: Texture, flora: [number, number, number, number, string][]) {
    const g = ctx.ground, t = g.track, rnd = random(517), deosai = ctx.map === 'deosai';
    const add = (kind: number, x: number, z: number, scale: number, clear = true): void => {
      if (g.waterLevel(x, z) > g.height(x, z) - .1) return;
      if (clear && t.locate(x, z).distance < t.halfWidth + 5) return;
      this.list.push({ kind, x, y: g.height(x, z) - .05, z, scale, wide: .8 + rnd() * .4, shade: .86 + rnd() * .26, turn: rnd() * 6.3 });   // no two alike
      if (kind < 3 && t.locate(x, z).distance < 60) this.solids.push({ x, z, r: SPECIES[kind]!.trunk * scale * 1.2 });
    };
    if (!deosai) {
      const clusterAt = (s: number, side: number, out: number, kind: number, n: number, spread: number): void => {
        for (let i = 0; i < n; i++) { const p = t.at(s + (rnd() - .5) * spread, side * (t.halfWidth + out + rnd() * 7)); add(kind, p.x, p.z, .75 + rnd() * .45); }
      };
      // a poplar row behind the camp, orchard corners by the crowds, buckthorn by the water
      for (let i = 0; i < 11; i++) { const p = t.at(-30 + i * 9.5 + (rnd() - .5) * 5, t.halfWidth + 31 + rnd() * 6); add(0, p.x, p.z, .65 + rnd() * .55); }
      clusterAt(70, -1, 27, 1, 5, 40); clusterAt(455, -1, 20, 0, 6, 30); clusterAt(1420, 1, 16, 1, 4, 35); clusterAt(2500, -1, 24, 2, 4, 50); clusterAt(3640, -1, 20, 0, 7, 40); clusterAt(4300, -1, 22, 1, 6, 50);
      clusterAt(545, 1, 6, 3, 16, 70); clusterAt(545, -1, 6, 3, 16, 70); clusterAt(2900, 1, 14, 3, 8, 60); clusterAt(3650, 1, 9, 3, 7, 40);
      for (const [s, lateral, height] of t.file.saplings) { const p = t.at(s, lateral); add(lateral < 0 ? 0 : 1, p.x, p.z, height / SPECIES[lateral < 0 ? 0 : 1]!.height, false); this.solids.push({ x: p.x, z: p.z, r: .15 }); }
    }
    for (const [kind, x, z, scale] of flora) add(kind, x, z, scale);
    // ---- near: one BatchedMesh
    const shapes = SPECIES.map((_, k) => tree(k));
    const material = patch(new MeshLambertMaterial({ map: atlas, vertexColors: true, alphaTest: .34, side: DoubleSide }), 'trees', {
      body: 'transformed.x += step(.5, 1. - uv.x)*max(0., position.y - 1.5)*sin(uTime*1.4 + batchingMatrix[3].x + position.y*.6 + position.z)*.012;',
    }, { replace: [NO_FLIP] });
    const verts = shapes.reduce((n, s) => n + s.getAttribute('position').count, 0);
    this.near = new BatchedMesh(Math.max(1, this.list.length), verts, verts, material); this.near.sortObjects = false; this.near.frustumCulled = false;
    const ids = shapes.map(s => this.near.addGeometry(s)), m = new Matrix4(), q = new Quaternion(), up = new Vector3(0, 1, 0), c = new Color();
    this.list.forEach((p, i) => { const id = this.near.addInstance(ids[p.kind]!); this.near.setMatrixAt(id, m.compose(new Vector3(p.x, p.y, p.z), q.setFromAxisAngle(up, p.turn), new Vector3(p.scale * p.wide, p.scale, p.scale * p.wide))); this.near.setColorAt(id, c.setScalar(p.shade)); this.near.setVisibleAt(id, false); if (id !== i) throw new Error('tree order'); });
    this.state = new Uint8Array(this.list.length);
    ctx.adopt(this.near);
    // ---- far: crossed cut-outs (buckthorn is too small to matter)
    const distant = this.list.filter(p => p.kind < 3);
    const a = new PlaneGeometry(1, 1); a.translate(0, .5, 0); const b = a.clone(); b.rotateY(Math.PI / 2);
    const cross = new BufferGeometry();
    cross.setAttribute('position', new BufferAttribute(Float32Array.from([...a.getAttribute('position').array, ...b.getAttribute('position').array]), 3));
    cross.setAttribute('uv', new BufferAttribute(Float32Array.from([...a.getAttribute('uv').array, ...b.getAttribute('uv').array]), 2));
    cross.setAttribute('normal', new BufferAttribute(new Float32Array(Array.from({ length: 8 }, () => [0, 1, 0]).flat()), 3));
    cross.setIndex([...a.index!.array, ...[...a.index!.array].map(i => i + 4)]);
    const column = new Float32Array(distant.length); distant.forEach((p, i) => column[i] = [0, 2, 1][p.kind]!);   // poplar, willow, apricot in the atlas
    cross.setAttribute('aTile', new InstancedBufferAttribute(column, 1));
    const farMat = patch(new MeshLambertMaterial({ map: cards, alphaTest: .3, side: DoubleSide }), 'treefar', {
      head: 'attribute float aTile; uniform float uNear;',
      body: 'transformed *= step(uNear, distance(cameraPosition.xz, instanceMatrix[3].xz));',
      replace: [['#include <uv_vertex>', '#include <uv_vertex>\nvMapUv = vec2((aTile + uv.x)/3., 1. - uv.y);']],
    }, { replace: [NO_FLIP] }, this.uniforms);
    this.far = new InstancedMesh(cross, farMat, Math.max(1, distant.length)); this.far.count = distant.length; this.drawnFar = distant.length;
    distant.forEach((p, i) => {
      const h = [17.7, 5.5, 7.7][p.kind]! * p.scale, w = [4.4, 6.6, 8.8][p.kind]! * p.scale * p.wide;
      this.far.setMatrixAt(i, m.compose(new Vector3(p.x, p.y, p.z), q.setFromAxisAngle(up, p.turn), new Vector3(w, h, w))); this.far.setColorAt(i, c.set(SPECIES[p.kind]!.colours[i % 3]!).multiplyScalar(p.shade));
    });
    this.far.frustumCulled = false; ctx.adopt(this.far, { cast: false });
    this.setQuality(ctx.settings.quality);
  }
  setQuality(q: Quality): void { this.reach = TREE_NEAR[q]; this.uniforms.uNear.value = this.reach; }
  update(x: number, z: number): void {
    for (let i = 0; i < this.list.length; i++) {
      const p = this.list[i]!, on = (p.x - x) ** 2 + (p.z - z) ** 2 < this.reach * this.reach ? 1 : 0;
      if (on !== this.state[i]) { this.state[i] = on; this.near.setVisibleAt(i, on === 1); }
    }
  }
  get count(): number { return this.drawnFar; }
  dispose(): void { this.near.dispose(); (this.near.material as MeshLambertMaterial).dispose(); this.far.geometry.dispose(); (this.far.material as MeshLambertMaterial).dispose(); this.far.dispose(); }
}
