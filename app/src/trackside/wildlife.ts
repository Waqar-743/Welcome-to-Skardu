/** Small touches of life: marmots that stand up and dive, one distant brown bear, and choughs circling. */
import { BufferAttribute, BufferGeometry, DoubleSide, InstancedBufferAttribute, InstancedMesh, Matrix4, MeshBasicMaterial, PlaneGeometry, type Texture } from 'three';
import type { Context } from '../core/context.ts';
import { random, type CarState } from '../core/types.ts';
import { patch } from './build.ts';

const ALERT = 51, DIVE = 19;                 // m: a marmot sits up, then hides
const LIT = '#ifdef USE_FOG\ndiffuseColor.rgb *= uSunColor*vShade.y*.3 + skyLight(vec3(0., 1., 0.))*.62;\n#endif';

export class Wildlife {
  readonly meshes: InstancedMesh[] = [];
  private animals: InstancedMesh | null = null; private state: InstancedBufferAttribute | null = null;
  private readonly homes: { x: number; y: number; z: number; dive: number }[] = [];
  private bear: { x: number; y: number; z: number; toX: number; toZ: number; flee: number } | null = null;
  private readonly m = new Matrix4(); private readonly ctx: Context;

  constructor(ctx: Context, fauna: Texture | null) {
    this.ctx = ctx; this.birds();
    if (ctx.map !== 'deosai' || !fauna) return;
    const g = ctx.ground, t = g.track, rnd = random(84023), dry = (x: number, z: number) => g.waterLevel(x, z) < g.height(x, z) - .1;
    for (let s = 186; s < t.length; s += 269) {
      const p = t.at(s, (rnd() > .5 ? -1 : 1) * (7.1 + rnd() * 5));
      if (dry(p.x, p.z) && t.locate(p.x, p.z).distance > 6 && g.rocksNear(p.x, p.z, 2).length === 0) this.homes.push({ x: p.x, y: g.height(p.x, p.z), z: p.z, dive: 0 });
    }
    for (let i = 0; i < 48 && !this.bear; i++) {
      const s = 2170 + i * 113, p = t.at(s, (i % 2 ? -1 : 1) * 120), road = t.at(s);
      if (!g.inside(p.x, p.z, 40) || !dry(p.x, p.z) || g.height(p.x, p.z) < road.y + 2 || t.locate(p.x, p.z).distance < 105) continue;
      const l = Math.hypot(p.x - road.x, p.z - road.z);
      this.bear = { x: p.x, y: g.height(p.x, p.z), z: p.z, toX: (p.x - road.x) / l, toZ: (p.z - road.z) / l, flee: 0 };
    }
    // one cut-out per animal: tile 0 marmot upright, 1 marmot low, 2 bear walking, 3 bear grazing
    const count = this.homes.length + (this.bear ? 1 : 0);
    const quad = new PlaneGeometry(1, 1); quad.translate(0, .45, 0);
    this.state = new InstancedBufferAttribute(new Float32Array(count * 3), 3); quad.setAttribute('aState', this.state);   // tile, dive, mirrored
    const material = patch(new MeshBasicMaterial({ map: fauna, alphaTest: .45, side: DoubleSide }), 'fauna', {
      head: 'attribute vec3 aState;',
      replace: [['#include <project_vertex>', /* glsl */`
vec3 spot = instanceMatrix[3].xyz; vec2 size = vec2(length(instanceMatrix[0].xyz), length(instanceMatrix[1].xyz));
vec3 eye = cameraPosition - spot; eye = normalize(vec3(eye.x, 0., eye.z)); vec3 side = vec3(eye.z, 0., -eye.x);
float u = aState.z > .5 ? 1. - uv.x : uv.x;
vMapUv = vec2(mod(aState.x, 2.) + u, floor(aState.x*.5) + 1. - uv.y)*.5;
vec3 world = spot + side*position.x*size.x + vec3(0., (position.y - aState.y)*size.y, 0.);
vec4 mvPosition = viewMatrix*vec4(world, 1.);
gl_Position = projectionMatrix*mvPosition;`]],
    }, { replace: [['#include <alphatest_fragment>', 'if (diffuseColor.a < .45) discard;']], body: LIT });
    this.animals = new InstancedMesh(quad, material, count); this.animals.frustumCulled = false;
    this.homes.forEach((h, i) => { this.animals!.setMatrixAt(i, this.m.makeScale(.62, .62, .62).setPosition(h.x, h.y - .02, h.z)); this.state!.setXYZ(i, 1, 0, i % 2); });
    if (this.bear) this.placeBear();
    ctx.adopt(this.animals, { cast: false }); this.meshes.push(this.animals);
  }
  private placeBear(): void {
    const b = this.bear!, i = this.homes.length; this.animals!.setMatrixAt(i, this.m.makeScale(2.2, 1.9, 2.2).setPosition(b.x, b.y - .12, b.z));
    this.state!.setXYZ(i, b.flee > 0 && b.flee < 1 ? 2 : 3, 0, 0); this.animals!.instanceMatrix.needsUpdate = true;
  }

  private birds(): void {
    const ctx = this.ctx, t = ctx.ground.track, rnd = random(17), count = 12;
    const shape: number[] = [];
    for (const side of [-1, 1]) {
      const tri = (...p: [number, number, number][]) => p.forEach(v => shape.push(v[0] * side, v[1], v[2]));
      tri([0, 0, .21], [0, 0, -.24], [.24, .03, .06]); tri([.24, .03, .06], [0, 0, -.12], [.62, 0, -.1]); tri([.24, .03, .06], [.62, 0, -.1], [.39, 0, .08]);
    }
    const g = new BufferGeometry(); g.setAttribute('position', new BufferAttribute(new Float32Array(shape), 3));
    const phase = new Float32Array(count * 2); for (let i = 0; i < count; i++) phase.set([rnd() * 6.3, 14 + rnd() * 30], i * 2);
    g.setAttribute('aPhase', new InstancedBufferAttribute(phase, 2));
    const material = patch(new MeshBasicMaterial({ color: 0x0b0b0d, side: DoubleSide }), 'chough', {
      head: 'attribute vec2 aPhase;',
      body: /* glsl */`
{ float flap = sin(uTime*(6. + aPhase.x*.3) + aPhase.x*5.)*max(0., sin(uTime*.7 + aPhase.x*3.) + .35);
  transformed.y += abs(position.x)*flap*.55;
  float a = uTime*(.22 + .1*fract(aPhase.x)) + aPhase.x;
  // circle, heading along the circle
  float c = cos(a), s = sin(a);
  transformed = vec3(c*transformed.x + s*transformed.z, transformed.y, -s*transformed.x + c*transformed.z);
  transformed += vec3(-c*aPhase.y, sin(a*2.3 + aPhase.x)*3., s*aPhase.y)/1.15; }`,
    });
    const birds = new InstancedMesh(g, material, count); birds.frustumCulled = false;
    const spots = ctx.map === 'deosai' ? [2420, 5080] : [30, 2500];
    for (let i = 0; i < count; i++) { const p = t.at(spots[i % 2]!, (rnd() - .5) * 60); birds.setMatrixAt(i, this.m.makeScale(1.15, 1.15, 1.15).setPosition(p.x + (rnd() - .5) * 20, ctx.ground.height(p.x, p.z) + 24 + rnd() * 22, p.z + (rnd() - .5) * 20)); }
    ctx.adopt(birds, { cast: false }); this.meshes.push(birds);
  }

  update(dt: number, cars: CarState[]): void {
    if (!this.animals || !this.state) return;
    let changed = false;
    for (let i = 0; i < this.homes.length; i++) {
      const h = this.homes[i]!; let d = 1e9;
      for (let c = 0; c < cars.length; c++) d = Math.min(d, Math.hypot(cars[c]!.px - h.x, cars[c]!.pz - h.z));
      const want = d < DIVE ? 1 : 0, dive = d < 7 ? 1 : h.dive + Math.max(-dt * 4, Math.min(dt * 4, want - h.dive)), tile = d < ALERT && dive === 0 ? 0 : 1;
      if (dive !== h.dive || this.state.getX(i) !== tile) { h.dive = dive; this.state.setXYZ(i, tile, dive, i % 2); changed = true; }
    }
    const b = this.bear;
    if (b) {
      let d = 1e9; for (let c = 0; c < cars.length; c++) d = Math.min(d, Math.hypot(cars[c]!.px - b.x, cars[c]!.pz - b.z));
      if ((d < 135 && b.flee < 1) || (b.flee > 0 && b.flee < 1)) {
        b.flee = Math.min(1, b.flee + dt * .08); b.x += b.toX * dt * 1.7; b.z += b.toZ * dt * 1.7; b.y = this.ctx.ground.height(b.x, b.z); this.placeBear(); changed = true;
      }
    }
    if (changed) this.state.needsUpdate = true;
  }
  dispose(): void { for (const m of this.meshes) { m.geometry.dispose(); (m.material as MeshBasicMaterial).dispose(); m.dispose(); } }
}
