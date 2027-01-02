/** Everything beside the road: camp and signs, the crowd, stones, dry plants and trees, animals.
 *  All of it is built in create(); per frame only instances move between "drawn" and "not drawn". */
import {
  BatchedMesh, BufferAttribute, BufferGeometry, Group, Matrix4, Mesh, MeshBasicMaterial, MeshLambertMaterial, Quaternion, Vector3, type Object3D, type Texture,
} from 'three';
import { MeshoptSimplifier } from 'three/addons/libs/meshopt_simplifier.module.js';
import type { Context } from '../core/context.ts';
import { clamp, type CarState, type Quality, type SimEvent } from '../core/types.ts';
import { digit } from './atlas.ts';
import { patch } from './build.ts';
import { Furniture, softShape, type Soft } from './furniture.ts';
import { People } from './people.ts';
import { Scrub, Trees, meadow, shrubs } from './plants.ts';
import { Rocks } from './rocks.ts';
import { Wildlife } from './wildlife.ts';

export interface Solid { x: number; z: number; r: number }

const CHUNK_REACH: Record<Quality, number> = { low: 230, medium: 340, high: 520 };   // m: signs, tents and fences
const SOFT_REACH: Record<Quality, number> = { low: 160, medium: 260, high: 400 };    // m: posts, tyres, bales
const CAR_HALF = 1.5, CAR_SIDE = .95;                                               // m: capsule that knocks soft things over
const SOFT_RADIUS: Record<Soft['kind'], number> = { post: .06, tyres: .42, bale: .45 };
const VEHICLE_TRIS = { lorry: 3600, commuter: 1600 };                                // parked ornaments: enough triangles for the distance
const CHEER_SPEED = 8;                                                              // km/h: above this the crowd also gets out of the way

/** A soft thing and how far it has been knocked. */
interface Loose { soft: Soft; x: number; y: number; z: number; vx: number; vy: number; vz: number; tip: number; ax: number; az: number; spin: number; moving: boolean; shown: boolean }

export class Trackside {
  private readonly root = new Group();
  private furniture!: Furniture; private people!: People; private rocks!: Rocks;
  private readonly plants: Scrub[] = []; private trees: Trees | null = null; private wildlife!: Wildlife;
  private readonly chunks: { mesh: Mesh; x: number; z: number; r: number }[] = [];
  private soft!: BatchedMesh; private readonly loose: Loose[] = [];
  private clock!: BufferGeometry; private time = 0; private running = false; private shownTenths = -1;
  private cars: CarState[] = []; private readonly one: CarState[] = [];
  private quality: Quality = 'medium'; private lastX = 1e9; private lastZ = 1e9;
  private eye!: Vector3; private ground!: Context['ground'];
  private readonly m = new Matrix4(); private readonly q = new Quaternion(); private readonly q2 = new Quaternion();
  private readonly v = new Vector3(); private readonly size = new Vector3(1, 1, 1); private readonly axis = new Vector3(); private readonly up = new Vector3(0, 1, 0);

  static async create(ctx: Context): Promise<Trackside> {
    const t = new Trackside(); await t.build(ctx); return t;
  }

  private async build(ctx: Context): Promise<void> {
    const dir = 'models/trackside/', deosai = ctx.map === 'deosai', a = ctx.assets;
    const tex = async (name: string, repeat = false): Promise<Texture> => {
      const t = await a.texture(dir + name, { repeat }); if (t.flipY) { t.flipY = false; t.needsUpdate = true; } ctx.renderer.initTexture(t); return t;
    };
    const [paint, rock, scrub, enamel, lorry, commuter] = await Promise.all([
      tex('stage.webp'), tex('rock.webp', true), tex('scrub.webp'), tex('lorry.webp'), a.gltf(dir + 'lorry.glb'), a.gltf(dir + 'commuter.glb'),
    ]);
    this.quality = ctx.settings.quality;
    this.furniture = new Furniture(ctx.ground);
    const add = <T extends Object3D>(o: T): T => { this.root.add(o); return o; };
    // ---- signs, tents, fences: one mesh per square
    const painted = (key: string) => patch(new MeshLambertMaterial({ map: paint, vertexColors: true }), key, {
      head: 'attribute float aWind;',
      body: 'transformed += vec3(sin(uTime*4.1 + position.x*1.9 + position.z*2.3), .35*sin(uTime*6.3 + position.x*3.1), cos(uTime*3.4 + position.z*2.7 + position.x))*aWind*.2;',
    });
    const still = painted('stage');
    for (const builder of this.furniture.chunks.values()) {
      const mesh = new Mesh(builder.geometry(), still), s = mesh.geometry.boundingSphere!;
      mesh.matrixAutoUpdate = false; ctx.adopt(add(mesh));
      this.chunks.push({ mesh, x: s.center.x, z: s.center.z, r: s.radius });
    }
    this.buildSofts(ctx, painted('soft'));
    this.buildClock(ctx, paint);
    // ---- parked lorries and motorbikes: one mesh
    await MeshoptSimplifier.ready;
    const parked = this.vehicles(ctx, enamel, lorry.scene, commuter.scene); if (parked) add(parked);
    // ---- people
    this.people = await People.create(ctx, this.furniture.stands, this.furniture.parked.map(p => ({ x: p.x, z: p.z, turn: p.turn, w: p.kind === 'lorry' ? 3.4 : 1, l: p.kind === 'lorry' ? 8 : 2.3 })));
    add(this.people.batch); add(this.people.cards); add(this.people.blobs);
    // ---- stones and plants
    this.rocks = new Rocks(ctx, rock); add(this.rocks.mesh);
    this.plants.push(new Scrub(ctx, scrub, shrubs(ctx), 1, 'scrub'));
    if (deosai) this.plants.push(new Scrub(ctx, await tex('meadow.webp'), meadow(ctx), .5, 'meadow'));
    for (const p of this.plants) add(p.mesh);
    if (!deosai) {
      const [leaves, cards, flora] = await Promise.all([tex('tree.webp'), tex('treefar.webp'), a.json<[number, number, number, number, string][]>(dir + 'flora.json')]);
      this.trees = new Trees(ctx, leaves, cards, flora); add(this.trees.near); add(this.trees.far);
    }
    this.wildlife = new Wildlife(ctx, deosai ? await tex('fauna.webp') : null);
    for (const m of this.wildlife.meshes) add(m);
    ctx.scene.add(this.root);
    this.eye = ctx.camera.position; this.ground = ctx.ground;
    this.refresh(this.eye.x, this.eye.z);
  }

  // ---------------------------------------------------------------- building
  private buildSofts(ctx: Context, material: MeshLambertMaterial): void {
    const kinds = ['post', 'tyres', 'bale'] as const, shapes = kinds.map(k => softShape(k).geometry()), list = this.furniture.softs;
    const verts = shapes.reduce((n, g) => n + g.getAttribute('position').count, 0);
    this.soft = new BatchedMesh(Math.max(1, list.length), verts, verts, material);
    this.soft.sortObjects = false; this.soft.frustumCulled = false;
    const ids = shapes.map(g => this.soft.addGeometry(g));
    for (const s of list) {
      const id = this.soft.addInstance(ids[kinds.indexOf(s.kind)]!);
      const l: Loose = { soft: s, x: s.x, y: s.y, z: s.z, vx: 0, vy: 0, vz: 0, tip: 0, ax: 1, az: 0, spin: 0, moving: false, shown: true };
      this.loose.push(l); this.place(l, id);
    }
    this.root.add(this.soft); ctx.adopt(this.soft);
  }
  private place(l: Loose, i: number): void {
    this.q.setFromAxisAngle(this.axis.set(l.ax, 0, l.az), l.tip).multiply(this.q2.setFromAxisAngle(this.up, l.soft.turn + l.spin));
    // a fallen thing rests on its side, not half in the ground
    const lift = l.soft.kind === 'post' ? .06 : l.soft.kind === 'tyres' ? .28 : .24;
    this.soft.setMatrixAt(i, this.m.compose(this.v.set(l.x, l.y + lift * Math.min(1, l.tip), l.z), this.q, this.size));
  }

  private buildClock(ctx: Context, paint: Texture): void {
    const quads = this.furniture.clock, n = quads.length;
    const pos = new Float32Array(n * 12), index: number[] = [];
    quads.forEach((q, i) => { q.forEach((p, k) => p.toArray(pos, i * 12 + k * 3)); const o = i * 4; index.push(o, o + 1, o + 2, o, o + 2, o + 3); });
    this.clock = new BufferGeometry(); this.clock.setAttribute('position', new BufferAttribute(pos, 3)); this.clock.setAttribute('uv', new BufferAttribute(new Float32Array(n * 8), 2));
    this.clock.setIndex(index); this.clock.computeBoundingSphere();
    this.showTime(0);
    const mesh = new Mesh(this.clock, new MeshBasicMaterial({ map: paint })); this.root.add(mesh); ctx.adopt(mesh, { cast: false });
  }
  /** m:ss.t */
  private showTime(seconds: number): void {
    const tenths = Math.floor(seconds * 10); if (tenths === this.shownTenths) return; this.shownTenths = tenths;
    const uv = this.clock.getAttribute('uv') as BufferAttribute, s = Math.floor(tenths / 10);
    for (let i = 0; i < 4; i++) {
      const d = i === 0 ? Math.floor(s / 60) % 10 : i === 1 ? Math.floor(s % 60 / 10) : i === 2 ? s % 10 : tenths % 10;
      const r = digit(d), o = i * 4;
      uv.setXY(o, r.u0, r.v1); uv.setXY(o + 1, r.u1, r.v1); uv.setXY(o + 2, r.u1, r.v0); uv.setXY(o + 3, r.u0, r.v0);
    }
    uv.needsUpdate = true;
  }

  private vehicles(ctx: Context, map: Texture, lorry: Object3D, commuter: Object3D): Mesh | null {
    const list = this.furniture.parked; if (!list.length) return null;
    const plain = (root: Object3D, triangles: number): BufferGeometry => {
      let found: Mesh | null = null; root.updateMatrixWorld(true); root.traverse(o => { if ((o as Mesh).isMesh) found ??= o as Mesh; });
      const mesh = found as Mesh | null; if (!mesh) throw new Error('vehicle mesh missing');
      const out = new BufferGeometry();
      for (const [name, k] of [['position', 3], ['normal', 3], ['uv', 2], ['color', 3]] as const) {
        const src = mesh.geometry.getAttribute(name), data = new Float32Array(src.count * k);
        for (let i = 0; i < src.count; i++) for (let c = 0; c < k; c++) data[i * k + c] = src.getComponent(i, c);
        out.setAttribute(name, new BufferAttribute(data, k));
      }
      // the colours keep their borders, split vertices along hard edges may still collapse (Permissive)
      const [index] = MeshoptSimplifier.simplifyWithAttributes(Uint32Array.from(mesh.geometry.index!.array), out.getAttribute('position').array as Float32Array, 3,
        out.getAttribute('color').array as Float32Array, 3, [.6, .6, .6], null, triangles * 3, .03, ['Permissive']);
      out.setIndex(new BufferAttribute(index, 1));
      out.getAttribute('position').applyMatrix4(mesh.matrixWorld); (out.getAttribute('normal') as BufferAttribute).transformDirection(mesh.matrixWorld);
      return out;
    };
    const shapes = { lorry: plain(lorry, VEHICLE_TRIS.lorry), commuter: plain(commuter, VEHICLE_TRIS.commuter) };
    const sizes = list.reduce((n, p) => [n[0]! + shapes[p.kind].getAttribute('position').count, n[1]! + shapes[p.kind].index!.count], [0, 0]);
    const pos = new Float32Array(sizes[0]! * 3), nor = new Float32Array(sizes[0]! * 3), uv = new Float32Array(sizes[0]! * 2), col = new Float32Array(sizes[0]! * 3), index = new Uint32Array(sizes[1]!);
    const m = new Matrix4(), q = new Quaternion(), turn = new Quaternion(), lean = new Quaternion(), up = new Vector3(0, 1, 0), n = new Vector3(), at = new Vector3(), one = new Vector3(1, 1, 1), normal = { x: 0, y: 1, z: 0 };
    let v = 0, i = 0;
    for (const p of list) {
      const src = shapes[p.kind], g = src.clone(), count = g.getAttribute('position').count;
      ctx.ground.normal(p.x, p.z, normal, p.kind === 'lorry' ? 2.5 : .8);
      q.setFromUnitVectors(up, n.set(normal.x, normal.y, normal.z)).multiply(turn.setFromAxisAngle(up, p.turn)).multiply(lean.setFromAxisAngle(at.set(0, 0, 1), p.lean));
      g.applyMatrix4(m.compose(at.set(p.x, ctx.ground.height(p.x, p.z) - .03, p.z), q, one));
      pos.set(g.getAttribute('position').array, v * 3); nor.set(g.getAttribute('normal').array, v * 3); uv.set(g.getAttribute('uv').array, v * 2); col.set(g.getAttribute('color').array, v * 3);
      const from = g.index!.array; for (let k = 0; k < from.length; k++) index[i + k] = from[k]! + v;
      v += count; i += from.length; g.dispose();
    }
    const out = new BufferGeometry();
    out.setAttribute('position', new BufferAttribute(pos, 3)); out.setAttribute('normal', new BufferAttribute(nor, 3)); out.setAttribute('uv', new BufferAttribute(uv, 2)); out.setAttribute('color', new BufferAttribute(col, 3));
    out.setIndex(new BufferAttribute(index, 1)); out.computeBoundingSphere();
    const mesh = new Mesh(out, new MeshLambertMaterial({ map, vertexColors: true })); mesh.matrixAutoUpdate = false; return ctx.adopt(mesh);
  }

  // ---------------------------------------------------------------- running
  /** Optional: all cars, so the crowd cheers for rivals too and they knock posts over. Without it only the focus car counts. */
  watch(cars: CarState[]): void { this.cars = cars; }

  setQuality(q: Quality): void {
    this.quality = q; this.lastX = 1e9; this.rocks.setQuality(q); this.people.setQuality(q); this.trees?.setQuality(q); for (const p of this.plants) p.setQuality(q);
  }

  update(dt: number, focus: CarState): void {
    const x = this.eye.x, z = this.eye.z;
    this.one[0] = focus; const cars = this.cars.length ? this.cars : this.one;
    const spots = this.people.uniforms.uCars.value;
    for (let i = 0; i < spots.length; i++) {
      const c = cars[i];
      if (c) spots[i]!.set(c.px, c.py, c.pz, .55 + .45 * Math.min(1, Math.abs(c.speed) / CHEER_SPEED));
      else spots[i]!.set(1e7, 0, 1e7, 0);
    }
    this.knock(dt, cars);
    this.wildlife.update(dt, cars);
    if (this.running) { this.time += dt; this.showTime(this.time); }
    this.refresh(x, z);
  }

  /** What is near enough to draw. */
  private refresh(x: number, z: number): void {
    this.rocks.update(x, z); this.people.update(x, z); this.trees?.update(x, z); for (const p of this.plants) p.update(x, z);
    if ((x - this.lastX) ** 2 + (z - this.lastZ) ** 2 < 64) return;
    this.lastX = x; this.lastZ = z;
    const far = CHUNK_REACH[this.quality], soft = SOFT_REACH[this.quality];
    for (let i = 0; i < this.chunks.length; i++) { const c = this.chunks[i]!; c.mesh.visible = Math.hypot(c.x - x, c.z - z) - c.r < far; }
    for (let i = 0; i < this.loose.length; i++) {
      const l = this.loose[i]!, on = (l.x - x) ** 2 + (l.z - z) ** 2 < soft * soft;
      if (on !== l.shown) { l.shown = on; this.soft.setVisibleAt(i, on); }
    }
  }

  private knock(dt: number, cars: CarState[]): void {
    for (let c = 0; c < cars.length; c++) {
      const car = cars[c]!; if (Math.abs(car.speed) < 4) continue;
      const fx = -2 * (car.qx * car.qz + car.qw * car.qy), fz = -(1 - 2 * (car.qx * car.qx + car.qy * car.qy)), speed = Math.hypot(car.vx, car.vz);
      for (let i = 0; i < this.loose.length; i++) {
        const l = this.loose[i]!, dx = l.x - car.px, dz = l.z - car.pz;
        if (dx * dx + dz * dz > 9 || Math.abs(l.y - car.py) > 2.2 || l.moving) continue;
        const along = dx * fx + dz * fz, across = dx * -fz + dz * fx, near = along - clamp(along, -CAR_HALF, CAR_HALF);
        const reach = CAR_SIDE + SOFT_RADIUS[l.soft.kind];
        if (near * near + across * across > reach * reach || speed < .5) continue;
        // thrown along the way of the car, and aside from its middle
        const side = across >= 0 ? 1 : -1, push = l.soft.kind === 'post' ? .45 : .6;
        l.vx = car.vx * push - fz * side * speed * .2; l.vz = car.vz * push + fx * side * speed * .2;
        l.vy = l.soft.kind === 'post' ? 0 : Math.min(3.5, 1 + speed * .1);
        const d = Math.hypot(l.vx, l.vz) || 1; l.ax = l.vz / d; l.az = -l.vx / d; l.moving = true;
      }
    }
    for (let i = 0; i < this.loose.length; i++) {
      const l = this.loose[i]!; if (!l.moving) continue;
      const speed = Math.hypot(l.vx, l.vz);
      l.x += l.vx * dt; l.z += l.vz * dt; l.y += l.vy * dt; l.vy -= 9.8 * dt;
      const ground = this.ground.height(l.x, l.z);
      if (l.y <= ground) { l.y = ground; l.vy = l.vy < -2 ? -l.vy * .3 : 0; const drag = Math.exp(-dt * 3.5); l.vx *= drag; l.vz *= drag; }
      l.tip = Math.min(l.soft.kind === 'post' ? 1.5 : 1.35, l.tip + dt * (2 + speed * .8));
      l.spin += dt * speed * .5;
      if (speed < .25 && l.y <= ground + .01 && l.tip >= 1.3) l.moving = false;
      this.place(l, i);
    }
  }

  event(e: SimEvent): void {
    if (e.type === 'count') {
      if (e.value === 3) { this.running = false; this.time = 0; this.showTime(0); this.standUp(); }
      if (e.value === 0) { this.running = true; this.time = 0; }
    } else if (e.type === 'finish' && e.car === 0) this.running = false;
  }
  private standUp(): void {
    for (let i = 0; i < this.loose.length; i++) {
      const l = this.loose[i]!; l.x = l.soft.x; l.y = l.soft.y; l.z = l.soft.z; l.vx = l.vy = l.vz = l.tip = l.spin = 0; l.moving = false; this.place(l, i);
    }
    this.lastX = 1e9;
  }

  /** What a car cannot drive through. Stones are not listed: SIM reads ground.rocks itself. Posts, tyres and bales give way. */
  solids(): Solid[] { return [...this.furniture.solids, ...this.trees?.solids ?? []]; }

  dispose(): void {
    this.root.removeFromParent();
    this.rocks.dispose(); this.people.dispose(); this.trees?.dispose(); this.wildlife.dispose(); for (const p of this.plants) p.dispose(); this.soft.dispose();
    // signs, vehicles and the timing board own what is left (disposing twice does no harm)
    this.root.traverse(o => { const m = o as Mesh; if (!m.isMesh) return; m.geometry.dispose(); (m.material as MeshLambertMaterial).dispose(); });
  }
}
