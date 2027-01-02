/** Spectators and marshals. Close to the eye they are skinned meshes in one BatchedMesh, animated in the vertex shader;
 *  further away they are photo cut-outs in one InstancedMesh. Nothing here touches the physics: people step back by themselves. */
import {
  BatchedMesh, BufferAttribute, BufferGeometry, Color, DataTexture, DoubleSide, InstancedBufferAttribute, InstancedMesh, LinearFilter, Matrix4, Mesh, MeshBasicMaterial,
  MeshLambertMaterial, PlaneGeometry, Quaternion, RGBAFormat, Vector3, Vector4, type Object3D, type Texture,
} from 'three';
import type { Context } from '../core/context.ts';
import { lerp, random, type Quality } from '../core/types.ts';
import { patch } from './build.ts';

const REACH: Record<Quality, [number, number]> = { low: [0, 15], medium: [8, 22], high: [17, 46] };  // m: finer mesh, coarser mesh; beyond: cut-out
const ROWS = 4;                 // people deep in a crowd
const FRONT = 5.4;              // m from the road edge to the first row

/** Who can stand there. tile = picture in the crowd atlas, style = mesh, pose 0 stand 1 cheer 2 clap 3 wave 4 film. */
interface Kind { tile: number; style: number; dye: number; pose: number; size: number }
const KINDS: Kind[] = [
  { tile: 0, style: 2, dye: 0xb09470, pose: 0, size: 1.76 }, { tile: 1, style: 7, dye: 0x2d5a96, pose: 1, size: 1.34 }, { tile: 2, style: 1, dye: 0xd2ccbc, pose: 1, size: 2.0 },
  { tile: 3, style: 3, dye: 0x74502f, pose: 4, size: 1.74 }, { tile: 4, style: 4, dye: 0x27314e, pose: 3, size: 2.0 }, { tile: 5, style: 3, dye: 0x58603c, pose: 4, size: 1.76 },
  { tile: 6, style: 5, dye: 0x80243a, pose: 3, size: 1.72 }, { tile: 7, style: 6, dye: 0xb8842a, pose: 4, size: 1.68 }, { tile: 8, style: 6, dye: 0x1f6a64, pose: 2, size: 1.68 },
  { tile: 9, style: 8, dye: 0x2b3256, pose: 2, size: 1.4 }, { tile: 10, style: 8, dye: 0xc6baa0, pose: 0, size: 1.66 }, { tile: 11, style: 5, dye: 0x54366c, pose: 3, size: 1.72 },
  { tile: 12, style: 4, dye: 0x8e4220, pose: 1, size: 1.76 }, { tile: 13, style: 1, dye: 0x28324c, pose: 0, size: 1.72 }, { tile: 14, style: 7, dye: 0x3a6438, pose: 0, size: 1.34 },
];
const MARSHAL: Kind = { tile: 12, style: 2, dye: 0xd8661c, pose: 0, size: 1.78 };
export interface Person { x: number; y: number; z: number; face: number; kind: Kind; scale: number; vest: boolean }

// ---------------------------------------------------------------- poses
const REST = [[0, .9, 0], [0, 1.04, 0], [0, 1.47, 0], [-.1, .9, 0], [-.11, .46, 0], [-.194, 1.37, 0], [-.26, 1.09, .015], [.1, .9, 0], [.11, .46, 0], [.194, 1.37, 0], [.26, 1.09, .015], [-.114, .08, 0], [.114, .08, 0], [-.28, .786, -.051], [.28, .786, -.051]] as const;
const PARENT = [-1, 0, 1, 0, 3, 1, 5, 0, 7, 1, 9, 4, 8, 6, 10];
type Pose = Record<number, [number, number, number]>;   // joint: x, y, z rotation (x + = swing forward, z - = lift the left arm outwards)
const POSES: Pose[] = [
  // cheer: both arms up
  { 2: [.12, 0, 0], 5: [.25, 0, -2.55], 6: [.35, 0, -.35], 9: [.25, 0, 2.55], 10: [.35, 0, .35] },
  // clap: hands together in front of the chest
  { 5: [.62, 0, .16], 6: [1.25, 0, .5], 9: [.62, 0, -.16], 10: [1.25, 0, -.5] },
  // wave: right arm up
  { 9: [.15, 0, 2.35], 10: [.3, 0, .75], 2: [0, .15, 0] },
];
/** Skins the rest mesh into one pose and returns how far every vertex and normal moved. */
function posed(g: BufferGeometry, pose: Pose): [Float32Array, Float32Array] {
  const world: Matrix4[] = [], skin: Matrix4[] = [];
  for (let i = 0; i < 15; i++) {
    const p = PARENT[i]!, r = pose[i] ?? [0, 0, 0], local = new Matrix4().makeRotationFromQuaternion(new Quaternion().setFromAxisAngle(new Vector3(0, 0, 1), r[2]).multiply(new Quaternion().setFromAxisAngle(new Vector3(1, 0, 0), r[0])).multiply(new Quaternion().setFromAxisAngle(new Vector3(0, 1, 0), r[1])));
    local.setPosition(REST[i]![0] - (p < 0 ? 0 : REST[p]![0]), REST[i]![1] - (p < 0 ? 0 : REST[p]![1]), REST[i]![2] - (p < 0 ? 0 : REST[p]![2]));
    world.push(p < 0 ? local : new Matrix4().multiplyMatrices(world[p]!, local));
    skin.push(new Matrix4().multiplyMatrices(world[i]!, new Matrix4().makeTranslation(-REST[i]![0], -REST[i]![1], -REST[i]![2])));
  }
  const pos = g.getAttribute('position'), nor = g.getAttribute('normal'), j = g.getAttribute('_joint'), w = g.getAttribute('_weight');
  const dp = new Float32Array(pos.count * 3), dn = new Float32Array(pos.count * 3), p = new Vector3(), n = new Vector3(), v = new Vector3(), m = new Vector3(), sp = new Vector3(), sn = new Vector3();
  for (let i = 0; i < pos.count; i++) {
    p.fromBufferAttribute(pos, i); n.fromBufferAttribute(nor, i); sp.set(0, 0, 0); sn.set(0, 0, 0); let total = 0;
    for (let k = 0; k < 4; k++) {
      const weight = w.getComponent(i, k); if (weight <= 0) continue; total += weight; const mat = skin[Math.min(14, j.getComponent(i, k))]!;
      sp.addScaledVector(v.copy(p).applyMatrix4(mat), weight); sn.addScaledVector(m.copy(n).transformDirection(mat), weight);
    }
    if (total <= 0) continue; sp.multiplyScalar(1 / total).sub(p); sn.normalize().sub(n);
    sp.toArray(dp, i * 3); sn.toArray(dn, i * 3);
  }
  return [dp, dn];
}
/** The GLB mesh as plain float attributes, with the pose offsets beside it. */
function prepare(mesh: Mesh): BufferGeometry {
  const src = mesh.geometry, out = new BufferGeometry(); mesh.updateWorldMatrix(true, false);
  const floats = (name: string, k: number): BufferAttribute => { const a = src.getAttribute(name), d = new Float32Array(a.count * k); for (let i = 0; i < a.count; i++) for (let c = 0; c < k; c++) d[i * k + c] = a.getComponent(i, c); return new BufferAttribute(d, k); };
  const position = floats('position', 3), normal = floats('normal', 3); position.applyMatrix4(mesh.matrixWorld); normal.transformDirection(mesh.matrixWorld);
  out.setAttribute('position', position); out.setAttribute('normal', normal); out.setAttribute('uv', floats('uv', 2));
  const colorAttr = src.getAttribute('color'), color = new Float32Array(colorAttr.count * 3), dyed = new Float32Array(colorAttr.count);
  for (let i = 0; i < colorAttr.count; i++) { for (let c = 0; c < 3; c++) color[i * 3 + c] = colorAttr.getComponent(i, c) * 2; dyed[i] = colorAttr.itemSize > 3 && colorAttr.getW(i) > .3 ? 1 : 0; }
  out.setAttribute('color', new BufferAttribute(color, 3)); out.setAttribute('aDye', new BufferAttribute(dyed, 1));
  const skinned = new BufferGeometry(); skinned.setAttribute('position', position); skinned.setAttribute('normal', normal); skinned.setAttribute('_joint', src.getAttribute('_joint')); skinned.setAttribute('_weight', floats('_weight', 4));
  const w = skinned.getAttribute('_weight'); if (src.getAttribute('_weight').array instanceof Uint8Array && !src.getAttribute('_weight').normalized) for (let i = 0; i < w.count * 4; i++) (w.array as Float32Array)[i]! /= 255;
  ['Cheer', 'Clap', 'Wave'].forEach((name, k) => { const [p, n] = posed(skinned, POSES[k]!); out.setAttribute('a' + name, new BufferAttribute(p, 3)); out.setAttribute('a' + name + 'N', new BufferAttribute(n, 3)); });
  out.setIndex(new BufferAttribute(Uint32Array.from(src.index!.array), 1)); out.computeBoundingBox(); out.computeBoundingSphere(); return out;
}

// ---------------------------------------------------------------- shader pieces
const NEIGHBOURS = /* glsl */`
uniform vec4 uCars[6];
/** How excited a person at p is, and the step back from cars that come close. */
void company(vec3 p, out float cheer, out vec2 back) {
  cheer = 0.; back = vec2(0.);
  for (int i = 0; i < 6; i++) {
    vec2 d = p.xz - uCars[i].xz; float l = length(d);
    cheer = max(cheer, (1. - smoothstep(14., 40., l))*uCars[i].w);
    if (l < 9. && l > .05) back += d/l*(9. - l)*.3*smoothstep(.58, .75, uCars[i].w);   // not for a car that stands still
  }
}`;

export class People {
  readonly batch: BatchedMesh; readonly cards: InstancedMesh; readonly blobs: InstancedMesh; readonly list: Person[] = [];
  readonly uniforms = { uCars: { value: Array.from({ length: 6 }, () => new Vector4(1e7, 0, 1e7, 0)) }, uReach: { value: 28 } };
  private readonly state: Uint8Array; private near = 10; private mid = 28; private readonly ids: number[][];

  static async create(ctx: Context, stands: { x: number; z: number; face: number; kind: 'marshal' | 'camp' }[], extraBlobs: { x: number; z: number; w: number; l: number; turn: number }[]): Promise<People> {
    const dir = 'models/trackside/';
    const [nearGlb, midGlb, skin, crowd] = await Promise.all([ctx.assets.gltf(dir + 'people_near.glb'), ctx.assets.gltf(dir + 'people_mid.glb'), ctx.assets.texture(dir + 'people.webp'), ctx.assets.texture(`${dir}crowd_${ctx.map}.webp`)]);
    for (const t of [skin, crowd]) { t.flipY = false; t.needsUpdate = true; }
    const meshes = (root: Object3D) => { const out: Mesh[] = []; for (let style = 1; style <= 8; style++) { const m = root.getObjectByName('p' + style) as Mesh | undefined; if (!m) throw new Error('people mesh p' + style + ' missing'); out.push(m.isMesh ? m : m.children[0] as Mesh); } return out; };
    return new People(ctx, [meshes(nearGlb.scene).map(prepare), meshes(midGlb.scene).map(prepare)], skin, crowd, stands, extraBlobs);
  }

  private constructor(ctx: Context, geometry: BufferGeometry[][], skin: Texture, crowd: Texture, stands: { x: number; z: number; face: number; kind: 'marshal' | 'camp' }[], extraBlobs: { x: number; z: number; w: number; l: number; turn: number }[]) {
    this.place(ctx, stands);
    const count = this.list.length, all = geometry.flat();
    // ---- 3D
    const material = patch(new MeshLambertMaterial({ map: skin, vertexColors: true }), 'people', {
      head: 'attribute float aDye; attribute vec3 aCheer; attribute vec3 aCheerN; attribute vec3 aClap; attribute vec3 aClapN; attribute vec3 aWave; attribute vec3 aWaveN;\n' + NEIGHBOURS,
      replace: [
        ['#include <color_vertex>', 'vColor = vec4(color, 1.); vec4 dyeing = getBatchingColor(getIndirectIndex(gl_DrawID)); vec3 cloth = dyeing.rgb; if (dyeing.a > 7.5) cloth = mix(vec3(.09, .095, .1), cloth, step(.98, position.y)*step(position.y, 1.46)); vColor.rgb *= mix(vec3(1.), cloth, aDye);'],
        ['#include <beginnormal_vertex>', /* glsl */`
vec3 spot = batchingMatrix[3].xyz; float seed = fract(sin(dot(spot.xz, vec2(12.9898, 78.233)))*43758.5453);
float cheer; vec2 back; company(spot, cheer, back);
int act = int(dyeing.a + .5) % 8; float beat = sin(uTime*(7. + seed*3.) + seed*40.);
float wCheer = 0., wClap = 0., wWave = 0.;
if (act == 1) wCheer = cheer*(.82 + .18*beat);
else if (act == 2) wClap = max(cheer, .0)*(.86 + .14*sin(uTime*15. + seed*9.));
else if (act == 3) wWave = .25*step(.5, seed) + cheer*(.75 + .25*beat);
else if (act == 4) wClap = .85;
else if (seed > .55) wCheer = cheer*.75*(.8 + .2*beat);
vec3 objectNormal = normalize(normal + aCheerN*wCheer + aClapN*wClap + aWaveN*wWave);`],
        ['#include <begin_vertex>', /* glsl */`
vec3 transformed = position + aCheer*wCheer + aClap*wClap + aWave*wWave;
float tall = smoothstep(.5, 1.6, position.y);
transformed.x += tall*sin(uTime*1.1 + seed*19.)*.014;
transformed.z += tall*sin(uTime*.7 + seed*7.)*.01;
transformed.x += wWave*beat*.09*smoothstep(1.35, 1.9, transformed.y);
transformed.y += (wCheer + wWave*.4)*abs(sin(uTime*5.5 + seed*10.))*.035;
transformed += (vec3(back.x, 0., back.y)*mat3(batchingMatrix))/dot(batchingMatrix[0].xyz, batchingMatrix[0].xyz);`],
      ],
    }, undefined, this.uniforms);
    this.batch = new BatchedMesh(count, all.reduce((n, g) => n + g.getAttribute('position').count, 0), all.reduce((n, g) => n + g.index!.count, 0), material);
    this.batch.sortObjects = false; this.batch.frustumCulled = false;
    this.ids = geometry.map(level => level.map(g => this.batch.addGeometry(g)));
    const m = new Matrix4(), q = new Quaternion(), up = new Vector3(0, 1, 0), c = new Color(), v = new Vector4(), rnd = random(77);
    this.list.forEach((p, i) => {
      const id = this.batch.addInstance(this.ids[1]![p.kind.style - 1]!);
      const s = p.scale * (p.kind.size < 1.5 ? .78 : 1);
      // the meshes look towards -z
      this.batch.setMatrixAt(id, m.compose(new Vector3(p.x, p.y, p.z), q.setFromAxisAngle(up, p.face + Math.PI), new Vector3(s, s, s)));
      // cloth that has seen sun and dust: a quarter of the way to grey. Marshals (+8) are dyed only in the vest
      c.set(p.kind.dye); if (!p.vest) c.offsetHSL((rnd() - .5) * .09, 0, 0).multiplyScalar(.7 + rnd() * .6);   // no two coats the same
      const grey = p.vest ? 0 : .28, l = .3 * c.r + .6 * c.g + .1 * c.b, k = p.vest ? 1 : .86;
      this.batch.setColorAt(id, v.set(lerp(c.r, l, grey) * k, lerp(c.g, l, grey) * k, lerp(c.b, l, grey) * k, p.kind.pose + (p.vest ? 8 : 0)) as unknown as Color); this.batch.setVisibleAt(id, false);
      if (id !== i) throw new Error('instance order');
    });
    ctx.adopt(this.batch, { cast: false });
    this.state = new Uint8Array(count);
    // ---- cut-outs
    const quad = new PlaneGeometry(1, 1); quad.translate(0, .485, 0);
    const data = new Float32Array(count * 2);
    this.list.forEach((p, i) => { data[i * 2] = p.kind.tile; data[i * 2 + 1] = p.face; });
    quad.setAttribute('aWho', new InstancedBufferAttribute(data, 2));
    const card = patch(new MeshBasicMaterial({ map: crowd, alphaTest: .42, side: DoubleSide }), 'cards', {
      head: 'attribute vec2 aWho; uniform float uReach;\n' + NEIGHBOURS,
      replace: [['#include <project_vertex>', /* glsl */`
vec3 spot = instanceMatrix[3].xyz; float size = length(instanceMatrix[0].xyz), seed = fract(sin(dot(spot.xz, vec2(12.9898, 78.233)))*43758.5453);
vec3 toEye = cameraPosition - spot; float far = length(toEye.xz); toEye = normalize(vec3(toEye.x, 0., toEye.z));
vec3 side = vec3(toEye.z, 0., -toEye.x), facing = vec3(sin(aWho.y), 0., cos(aWho.y));
float behind = step(dot(toEye, facing), .05), tile = aWho.x + behind*18.;
float cheer; vec2 back; company(spot, cheer, back);
float u = uv.x; if (behind > .5 && dot(facing, side) > 0.) u = 1. - u;
vMapUv = vec2(mod(tile, 6.) + u, floor(tile/6.) + 1. - uv.y)/6.;
float h = position.y, beat = sin(uTime*6. + seed*30.);
vec3 world = spot + side*(position.x*size + h*h*(.012 + .06*cheer)*beat) + vec3(back.x, h*size + h*.05*cheer*abs(beat), back.y);
vec4 mvPosition = viewMatrix*vec4(world, 1.);
gl_Position = far < uReach ? vec4(2., 2., 2., 1.) : projectionMatrix*mvPosition;`]],
    }, { body: '#ifdef USE_FOG\ndiffuseColor.rgb *= uSunColor*vShade.y*.34 + skyLight(vec3(0., 1., 0.))*.55 + skyLight(vec3(1., 0., 0.))*.35;\n#endif' }, this.uniforms);
    this.cards = new InstancedMesh(quad, card, count); this.cards.frustumCulled = false;
    this.list.forEach((p, i) => { const s = p.kind.size * p.scale; this.cards.setMatrixAt(i, m.makeScale(s, s, s).setPosition(p.x, p.y - .02, p.z)); });
    this.list.forEach((_, i) => this.cards.setColorAt(i, c.setScalar(.82 + rnd() * .3)));
    this.cards.computeBoundingSphere(); ctx.adopt(this.cards, { cast: false });
    // ---- contact shadows under people and vehicles
    this.blobs = blobField(ctx, [...this.list.map(p => ({ x: p.x, z: p.z, w: .8, l: .62, turn: p.face })), ...extraBlobs]);
    this.setQuality(ctx.settings.quality);
  }

  private place(ctx: Context, stands: { x: number; z: number; face: number; kind: 'marshal' | 'camp' }[]): void {
    const g = ctx.ground, t = g.track, rnd = random(911);
    const add = (x: number, z: number, face: number, kind: Kind, vest = false): void => {
      if (g.waterLevel(x, z) > g.height(x, z) - .05) return;
      this.list.push({ x, y: g.height(x, z), z, face, kind, scale: .95 + rnd() * .1, vest });
    };
    t.file.crowd.forEach(([s, side, n], group) => {
      const cols = Math.ceil(n / ROWS);
      for (let i = 0; i < n; i++) {
        const row = Math.floor(i / cols), col = i % cols, at = s + (col - (cols - 1) / 2) * 1.04 + row * .27 + (rnd() - .5) * .75;
        const p = t.at(at, side * (t.halfWidth + FRONT + row * .95 + (rnd() - .5) * .8)), look = t.at(at - 2 - rnd() * 7);
        // front rows are mostly men and children, as at a real roadside; shawls gather behind
        let k = (group * 7 + col * 5 + row * 11 + Math.floor(rnd() * 4)) % KINDS.length; if (row === 0 && k >= 6 && k <= 11 && rnd() < .5) k = (k + 7) % KINDS.length;
        add(p.x, p.z, Math.atan2(look.x - p.x, look.z - p.z), KINDS[k]!);
      }
    });
    stands.forEach((s, i) => add(s.x, s.z, s.face, s.kind === 'marshal' ? { ...MARSHAL, pose: i % 2 ? 3 : 0 } : KINDS[[0, 13, 3, 5, 2, 12, 8, 10][i % 8]!]!, s.kind === 'marshal'));
  }

  setQuality(q: Quality): void { [this.near, this.mid] = REACH[q]; this.uniforms.uReach.value = this.mid; }

  /** Swaps meshes and cut-outs by the distance to the eye. */
  update(eyeX: number, eyeZ: number): void {
    const near = this.near * this.near, mid = this.mid * this.mid;
    for (let i = 0; i < this.list.length; i++) {
      const p = this.list[i]!, d = (p.x - eyeX) ** 2 + (p.z - eyeZ) ** 2, state = d < near ? 1 : d < mid ? 2 : 0;
      if (state === this.state[i]) continue;
      if (state) { this.batch.setGeometryIdAt(i, this.ids[state - 1]![p.kind.style - 1]!); this.batch.setVisibleAt(i, true); } else this.batch.setVisibleAt(i, false);
      this.state[i] = state;
    }
  }
  dispose(): void { this.batch.dispose(); (this.batch.material as MeshLambertMaterial).dispose(); this.cards.geometry.dispose(); (this.cards.material as MeshBasicMaterial).dispose(); this.blobs.geometry.dispose(); const blob = this.blobs.material as MeshBasicMaterial; blob.map?.dispose(); blob.dispose(); }
}

/** Soft dark ovals lying on the ground. */
export function blobField(ctx: Context, spots: { x: number; z: number; w: number; l: number; turn: number }[]): InstancedMesh {
  const size = 32, data = new Uint8Array(size * size * 4);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) { const d = Math.hypot(x + .5 - size / 2, y + .5 - size / 2) / (size / 2); data.set([255, 255, 255, Math.round(255 * Math.max(0, 1 - d * d) ** 1.4)], (y * size + x) * 4); }
  const tex = new DataTexture(data, size, size, RGBAFormat); tex.magFilter = tex.minFilter = LinearFilter; tex.needsUpdate = true;
  const plane = new PlaneGeometry(1, 1); plane.rotateX(-Math.PI / 2);
  const mesh = new InstancedMesh(plane, new MeshBasicMaterial({ color: 0x000000, map: tex, transparent: true, opacity: ctx.weather === 'clear' ? .5 : .32, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -4 }), spots.length);
  const m = new Matrix4(), q = new Quaternion(), turn = new Quaternion(), up = new Vector3(0, 1, 0), n = new Vector3(), at = new Vector3(), s = new Vector3(), normal = { x: 0, y: 1, z: 0 };
  spots.forEach((p, i) => {
    ctx.ground.normal(p.x, p.z, normal); q.setFromUnitVectors(up, n.set(normal.x, normal.y, normal.z)).multiply(turn.setFromAxisAngle(up, p.turn));
    // lean the oval away from the sun
    const sx = -ctx.sun.x * .18, sz = -ctx.sun.z * .18;
    mesh.setMatrixAt(i, m.compose(at.set(p.x + sx, ctx.ground.height(p.x + sx, p.z + sz) + .035, p.z + sz), q, s.set(p.w, 1, p.l)));
  });
  mesh.computeBoundingSphere(); mesh.renderOrder = 2; mesh.frustumCulled = false; ctx.adopt(mesh, { cast: false }); return mesh;
}
