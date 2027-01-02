/** Everything the organisers put beside the road: gate, camp, banners, checkpoints, warning boards, posts and bales.
 *  Static parts are built into one geometry per 160 m square; knockable parts are instances. */
import { Matrix4, Quaternion, TorusGeometry, Vector3, type BufferGeometry, type Color } from 'three';
import type { Ground } from '../map/ground.ts';
import { random } from '../core/types.ts';
import { BANNER, CANVAS, ICON, PLANKS, RUBBER, SHEET, SIGN, STRAW, banner, number, sign, type Rect } from './atlas.ts';
import { Builder, Frame, UP, beside, colour } from './build.ts';
import type { Solid } from './index.ts';

const CHUNK = 160;                                  // m: size of one static mesh
const RED = colour(0xb02a1a), WHITE = colour(0xe9e4d4), BLUE = colour(0x1f5a78), GREEN = colour(0x3c6b34), YELLOW = colour(0xd8a422), ORANGE = colour(0xc9601a);
const BAMBOO = colour(0xa67a44), WOOD = colour(0x8a6138), STEEL = colour(0x9a9c98), DARK = colour(0x1c1e20), RUST = colour(0x7a4426), CANVAS_C = colour(0xcbb489), OLIVE = colour(0x6b6a44), PINE = colour(0x6f8f74), IRON = colour(0x50585a);
const FLAGS = [RED, WHITE, YELLOW, GREEN, BLUE, ORANGE];

/** Something a car can knock over or push aside; never in SIM's solid list. */
export interface Soft { kind: 'post' | 'tyres' | 'bale'; x: number; y: number; z: number; turn: number }
/** A place where a marshal or a camp visitor stands. */
export interface Stand { x: number; z: number; face: number; kind: 'marshal' | 'camp' }
export interface Parked { kind: 'lorry' | 'commuter'; x: number; z: number; turn: number; lean: number }

export class Furniture {
  readonly chunks = new Map<string, Builder>(); readonly solids: Solid[] = []; readonly softs: Soft[] = []; readonly stands: Stand[] = []; readonly parked: Parked[] = [];
  /** The four digit quads of the timing board: 4 corners each. */
  readonly clock: Vector3[][] = [];
  private readonly g: Ground; private readonly hw: number; private readonly rnd = random(748);

  constructor(g: Ground) {
    this.g = g; this.hw = g.track.halfWidth;
    this.gate(); this.startArea(); this.checkpoints(); this.warnings(); this.bends(); this.crowdFences(); this.barriers();
  }
  private b(p: Vector3): Builder {
    const k = `${Math.floor(p.x / CHUNK)},${Math.floor(p.z / CHUNK)}`; let c = this.chunks.get(k); if (!c) this.chunks.set(k, c = new Builder()); return c;
  }
  private solid(p: Vector3, r: number): void { this.solids.push({ x: p.x, z: p.z, r }); }
  private dry(p: Vector3): boolean { return this.g.waterLevel(p.x, p.z) < this.g.height(p.x, p.z) - .05; }

  /** Pole with a waving flag; dir = +1 flies to the frame's right. */
  private flag(f: Frame, x: number, z: number, h: number, c: Color, dir = 1, wide = .34): void {
    const b = this.b(f.o), foot = f.on(x, -.1, z), top = f.on(x, h, z); b.tube(foot, top, .045, BAMBOO, .032, 5);
    const len = h * wide, drop = h * .26;
    for (let i = 0; i < 4; i++) {
      const s = i / 4, t = (i + 1) / 4, px = (u: number, v: number) => new Vector3().copy(top).addScaledVector(f.r, dir * len * u).setY(top.y - .04 - v * (drop * (1 - u * .25)) - u * h * .035);
      const [l, r] = dir > 0 ? [s, t] : [t, s];
      b.cloth(px(l, 1), px(r, 1), px(r, 0), px(l, 0), c, CANVAS, [l, r, r, l]);
    }
  }
  private board(f: Frame, y: number, w: number, h: number, r: Rect, frame: Color | null = null, flip = false): void {
    const b = this.b(f.o), p = (x: number, yy: number, z: number) => f.at(x, yy, z);
    b.quad(p(-w / 2, y, 0), p(w / 2, y, 0), p(w / 2, y + h, 0), p(-w / 2, y + h, 0), WHITE, r, [0, 0, 0, 0], flip ? 1 : 0, flip ? 0 : 1);
    b.quad(p(w / 2, y, -.03), p(-w / 2, y, -.03), p(-w / 2, y + h, -.03), p(w / 2, y + h, -.03), frame ?? IRON, SHEET);
  }
  /** A board on posts. */
  private signPost(f: Frame, r: Rect, size: number, lift: number, legs: 1 | 2, flip = false): void {
    const b = this.b(f.o);
    if (legs === 1) b.tube(f.on(0, -.15, -.06), f.at(0, lift + size * .7, -.06), .045, STEEL, .045, 5);
    else for (const k of [-1, 1]) b.tube(f.on(k * size * .36, -.15, -.06), f.at(k * size * .36, lift + size * .85, -.06), .04, BAMBOO, .04, 5);
    this.board(f, lift, size, size, r, null, flip);
  }

  private gate(): void {
    const g = this.g, reach = this.hw + 2.4, mid = beside(g, 0, .01, 'oncoming'), b = this.b(mid.o);
    const tower = (side: number): void => {
      const f = beside(g, 0, side * reach, 'oncoming'); this.solid(f.o, .55);
      for (const i of [-.34, .34]) for (const k of [-.34, .34]) b.tube(f.on(i, -.1, k), f.at(i, 6.7, k), .05, STEEL, .05, 5);
      for (let level = 0; level < 7; level++) {
        const y0 = level * .95, y1 = y0 + .95;
        for (const [p, q] of [[[-.34, -.34], [.34, -.34]], [[.34, -.34], [.34, .34]], [[.34, .34], [-.34, .34]], [[-.34, .34], [-.34, -.34]]] as const) {
          b.tube(f.at(p[0], y1, p[1]), f.at(q[0], y1, q[1]), .022, STEEL, .022, 3);
          b.tube(f.at(p[0], y0, p[1]), f.at(q[0], y1, q[1]), .018, RED, .018, 3);
        }
      }
      // ballast drums and guy ropes
      for (const k of [-.9, .9]) { const o = f.on(k * .2, 0, k); b.tube(o, new Vector3(o.x, o.y + .62, o.z), .3, side > 0 ? BLUE : RED, .3, 10, true); }
      for (const k of [-1, 1]) b.tube(f.at(0, 6.4, 0), f.on(side * -1.4, 0, k * 3.4), .012, WHITE, .012, 3);
      this.flag(f, 0, 0, 8.6, side > 0 ? YELLOW : RED, -side, .18);
    };
    tower(-1); tower(1);
    const a = beside(g, 0, -reach, 'oncoming').o, c = beside(g, 0, reach, 'oncoming').o, top = Math.max(a.y, c.y);
    const at = (t: number, y: number, z: number) => new Vector3().lerpVectors(a, c, t).addScaledVector(mid.f, z).setY(top + y);
    for (const z of [-.34, .34]) for (const y of [5.9, 6.65]) b.tube(at(0, y, z), at(1, y, z), .05, STEEL, .05, 5);
    for (let i = 0; i < 16; i++) { const t = i / 16, u = (i + 1) / 16; for (const z of [-.34, .34]) b.tube(at(t, i % 2 ? 5.9 : 6.65, z), at(u, i % 2 ? 6.65 : 5.9, z), .022, STEEL, .022, 3); }
    // banner: title in the middle, chequers to the posts; the frame's right is the driver's left, so a..c runs the right way for the print
    const span = 2 * reach - .7, title = Math.min(8.4, span - 2), tall = title / 4, side = (span - title) / 2;
    const x = (m: number) => .35 / (2 * reach) + m / (2 * reach);
    const panel = (m0: number, m1: number, r: Rect, s0 = 0, s1 = 1): void => {
      const y0 = 5.88 - tall, y1 = 5.86;
      // seen by the oncoming driver (front) and from behind
      b.cloth(at(x(m0), y0, .38), at(x(m1), y0, .38), at(x(m1), y1, .38), at(x(m0), y1, .38), WHITE, r, [.12, .12, 0, 0], s0, s1);
    };
    const flipped = mid.r.dot(new Vector3().subVectors(c, a)) < 0;
    const order = (m0: number, m1: number): [number, number] => flipped ? [span - m0, span - m1] : [m0, m1];
    const title_r = banner(this.g.id === 'deosai' ? BANNER.deosai : BANNER.sarfaranga);
    panel(...order(side, side + title), title_r);
    const squares = Math.max(1, Math.round(side / tall * 2) / 2);
    for (const start of [0, side + title]) for (let i = 0; i < Math.ceil(squares); i++) { const w = side / squares, m0 = start + i * w, part = Math.min(1, squares - i); panel(...order(m0, m0 + w * part), number(ICON.checker), 0, part); }
    // start line painted as a low chequered strip of cloth laid on the road
    const line = (s: number, lat: number) => { const p = g.track.at(s, lat); return new Vector3(p.x, g.height(p.x, p.z) + .025, p.z); };
    const n = Math.round(this.hw * 2 / .9);
    for (let i = 0; i < n; i++) { const l0 = -this.hw + i * this.hw * 2 / n, l1 = -this.hw + (i + 1) * this.hw * 2 / n; b.quad(line(-.45, l0), line(-.45, l1), line(.45, l1), line(.45, l0), WHITE, number(ICON.checker), [0, 0, 0, 0], 0, .5); }
  }

  private tent(f: Frame, stripe: Color, w = 6.4, d = 4.6): void {
    const b = this.b(f.o), hw = w / 2, hd = d / 2, eave = 2.25, ridge = 3.25;
    for (const x of [-hw, hw]) for (const z of [-hd, hd]) { b.tube(f.on(x, -.08, z), f.at(x, eave, z), .045, BAMBOO, .045, 5); b.tube(f.at(x, eave - .03, z), f.on(x * 1.3, 0, z * 1.35), .01, WHITE, .01, 3); this.solid(f.at(x, 0, z), .12); }
    for (const x of [-hw, hw]) b.tube(f.at(x, 0, 0), f.at(x, ridge, 0), .04, BAMBOO, .04, 5);
    const n = 10;
    for (let i = 0; i < n; i++) {
      const x0 = -hw + w * i / n, x1 = -hw + w * (i + 1) / n, c = i % 2 ? stripe : CANVAS_C, sag = (t: number) => -.06 * Math.sin(Math.PI * (t % 1));
      for (const side of [1, -1]) {
        const e0 = f.at(x0, eave + sag(i / 2), hd * side), e1 = f.at(x1, eave + sag((i + 1) / 2), hd * side), r0 = f.at(x0, ridge, 0), r1 = f.at(x1, ridge, 0);
        const m0 = new Vector3().lerpVectors(e0, r0, .5), m1 = new Vector3().lerpVectors(e1, r1, .5); m0.y -= .09; m1.y -= .09;
        if (side > 0) { b.cloth(e0, e1, m1, m0, c, CANVAS, [.04, .04, .1, .1]); b.cloth(m0, m1, r1, r0, c, CANVAS, [.1, .1, 0, 0]); } else { b.cloth(e1, e0, m0, m1, c, CANVAS, [.04, .04, .1, .1]); b.cloth(m1, m0, r0, r1, c, CANVAS, [.1, .1, 0, 0]); }
        // scalloped valance
        const mid = f.at((x0 + x1) / 2, eave - .34, hd * side);
        b.tri(e0, mid, e1, i % 2 ? CANVAS_C : stripe, CANVAS, [0, 0, .5, 1, 1, 0], [0, .5, 0]);
        // back wall, striped
        if (side < 0) b.cloth(f.on(x0, .02, -hd), f.on(x1, .02, -hd), e1, e0, c, CANVAS, [0, 0, .05, .05]);
      }
    }
    for (const x of [-hw, hw]) b.tri(f.at(x, eave, x < 0 ? -hd : hd), f.at(x, eave, x < 0 ? hd : -hd), f.at(x, ridge, 0), CANVAS_C, CANVAS);
    b.tube(f.at(-hw, ridge, 0), f.at(hw, ridge, 0), .045, BAMBOO, .045, 5);
    this.solid(f.at(-hw * .5, 0, -hd), .6); this.solid(f.at(hw * .5, 0, -hd), .6); this.solid(f.at(0, 0, -hd), .6);
  }
  private table(f: Frame, w: number, d: number, h: number, c: Color): void {
    const b = this.b(f.o); b.box(f, 0, h - .06, 0, w, .06, d, c, PLANKS);
    for (const x of [-1, 1]) for (const z of [-1, 1]) b.tube(f.on(x * (w / 2 - .08), 0, z * (d / 2 - .08)), f.at(x * (w / 2 - .08), h - .05, z * (d / 2 - .08)), .03, DARK, .03, 4);
    this.solid(f.o, Math.max(w, d) * .42);
  }
  private teaThings(f: Frame): void {
    const b = this.b(f.o), h = .86, v = (x: number, y: number, z: number) => f.at(x, h + y, z);
    b.box(f, -.9, h, 0, .6, .12, .42, IRON, SHEET);                                          // stove
    b.tube(v(-.9, .12, 0), v(-.9, .36, 0), .19, STEEL, .16, 10); b.tube(v(-.9, .36, 0), v(-.9, .43, 0), .16, STEEL, .04, 10, true);   // kettle
    b.tube(v(-.72, .2, 0), v(-.48, .42, 0), .045, STEEL, .02, 5);
    for (let k = 0; k < 6; k++) { const a = Math.PI * k / 6, c = Math.PI * (k + 1) / 6; b.tube(v(-.9 + Math.cos(a) * .17, .36 + Math.sin(a) * .17, 0), v(-.9 + Math.cos(c) * .17, .36 + Math.sin(c) * .17, 0), .014, DARK, .014, 3); }
    for (let k = 0; k < 7; k++) { const x = -.1 + k * .17; b.tube(v(x, 0, .18), v(x, .11, .18), .035, WHITE, .048, 7); b.tube(v(x, .1, .18), v(x, .112, .18), .049, BLUE, .049, 7, true); }
    b.box(f, .55, h, -.16, .34, .2, .26, RED); b.box(f, .95, h, -.12, .24, .3, .24, YELLOW); b.tube(v(-1.35, -.86, .3), v(-1.35, -.25, .3), .16, RED, .16, 10, true);
  }
  private charpai(f: Frame): void {
    const b = this.b(f.o);
    for (const x of [-.95, .95]) for (const z of [-.45, .45]) b.tube(f.on(x, -.02, z), f.at(x, .52, z), .045, WOOD, .06, 6, true);
    for (const z of [-.45, .45]) b.tube(f.at(-.95, .45, z), f.at(.95, .45, z), .035, WOOD, .035, 5);
    for (const x of [-.95, .95]) b.tube(f.at(x, .45, -.45), f.at(x, .45, .45), .035, WOOD, .035, 5);
    b.cloth(f.at(-.95, .47, .43), f.at(.95, .47, .43), f.at(.95, .47, -.43), f.at(-.95, .47, -.43), colour(0xbfa27a), STRAW);
    b.cloth(f.at(-.9, .5, .44), f.at(-.35, .5, .44), f.at(-.35, .5, -.44), f.at(-.9, .5, -.44), RED, CANVAS);
    this.solid(f.o, .8);
  }
  private drum(f: Frame, x: number, z: number, c: Color): void {
    const b = this.b(f.o), p = f.on(x, 0, z), y = (h: number) => new Vector3(p.x, p.y + h, p.z);
    b.tube(y(-.02), y(.92), .3, c, .3, 12, true, SHEET); for (const h of [.04, .3, .62, .86]) b.tube(y(h), y(h + .035), .315, IRON, .315, 12);
    this.solid(p, .34);
  }
  private jerry(f: Frame, x: number, z: number, c: Color): void {
    const b = this.b(f.o), s = f.sub(x, z, this.rnd() * .6 - .3); b.box(s, 0, 0, 0, .36, .46, .18, c, SHEET); b.box(s, 0, .46, 0, .22, .06, .1, c);
  }
  private tyre(f: Frame, p: Vector3, flat: boolean, ring: BufferGeometry): void {
    const m = new Matrix4().compose(p, new Quaternion().setFromUnitVectors(new Vector3(0, 0, 1), flat ? UP : f.f), new Vector3(1, 1, 1));
    this.b(p).add(ring, m, DARK, RUBBER);
  }
  private chair(f: Frame): void {
    const b = this.b(f.o), c = colour(0x2f6f9a); b.box(f, 0, .42, 0, .46, .05, .46, c);
    for (const x of [-.2, .2]) for (const z of [-.2, .2]) b.tube(f.on(x * 1.15, -.02, z * 1.15), f.at(x, .44, z), .022, c, .022, 4);
    for (const x of [-.2, .2]) b.tube(f.at(x, .44, -.21), f.at(x, .95, -.27), .022, c, .022, 4);
    b.box(f, 0, .74, -.25, .46, .2, .03, c);
  }
  private generator(f: Frame): void {
    const b = this.b(f.o);
    b.box(f, 0, .06, 0, .9, .4, .52, DARK, SHEET); b.box(f, 0, .46, 0, .92, .18, .56, RED);
    for (const x of [-.5, .5]) for (const z of [-.3, .3]) b.tube(f.on(x, 0, z), f.at(x, .74, z), .022, STEEL, .022, 4);
    for (const z of [-.3, .3]) b.tube(f.at(-.5, .74, z), f.at(.5, .74, z), .022, DARK, .022, 4);
    let prev = f.on(-.5, .02, .3);
    for (let i = 1; i < 14; i++) { const q = f.on(-.5 - i * .3, .025, .3 + .3 * Math.sin(i * .84)); b.tube(prev, q, .014, DARK, .014, 3); prev = q; }
    this.solid(f.o, .55);
  }

  private startArea(): void {
    const g = this.g, hw = this.hw, deosai = g.id === 'deosai', len = g.track.length;
    const S = (s: number) => (s + len) % len;
    // camp buildings well behind the crowd
    if (deosai) this.hut(beside(g, 15, hw + 20)); else this.tent(beside(g, 16, hw + 21), GREEN);
    this.tent(beside(g, 24, -(hw + 20)), deosai ? OLIVE : RED); this.tent(beside(g, 55, -(hw + 20)), deosai ? BLUE : BLUE, 5.6, 4.2);
    // tea stall
    { const f = beside(g, 34, hw + 15.5); this.tent(f.sub(0, -1), ORANGE, 4.4, 3.2); this.table(f.sub(0, .6), 3, .8, .86, WOOD); this.teaThings(f.sub(0, .6));
      this.signPost(f.sub(2.9, 1.2, -.3), number(ICON.tea), .8, 1.3, 1); this.board(f.sub(0, 2.25 - 2), 2.28, 3.2, .8, banner(BANNER.tea));
      this.charpai(f.sub(-3.6, 2, .5)); this.charpai(f.sub(3.9, 2.6, -1.2)); this.chair(f.sub(1.9, 2.5, 2.6)); this.chair(f.sub(-1.6, 2.9, -2.9));
      for (const [x, z, face] of [[-.4, -.5, 0], [-2.6, 2.6, 2.2], [2.9, 3.4, -2.4], [.8, 2.2, 3.1]] as const) this.stand(f, x, z, face, 'camp'); }
    // fuel corner
    { const f = beside(g, S(-26), -(hw + 10));
      this.signPost(f.sub(-2.2, 1), number(ICON.fuel), .9, 1.25, 1); this.board(f.sub(.4, -1.6), 1.2, 3.2, .8, banner(BANNER.fuel)); for (const x of [-1.2, 2]) this.b(f.o).tube(f.on(x, -.1, -1.62), f.at(x, 2.05, -1.62), .04, BAMBOO);
      for (let i = 0; i < 5; i++) this.drum(f, -1.2 + i * .68, -.9 + (i % 2) * .2, i % 3 === 0 ? RED : BLUE);
      for (let i = 0; i < 6; i++) this.jerry(f, -.9 + i * .42, .15 + (i % 2) * .3, i < 4 ? RED : OLIVE);
      this.generator(f.sub(3.1, .3, .4)); this.stand(f, -.4, .9, .3, 'camp'); this.stand(f, 2.1, 1.2, -1.2, 'camp'); }
    // repair corner
    { const f = beside(g, S(-40), -(hw + 10)), ring = new TorusGeometry(.28, .11, 5, 12);
      this.tent(f.sub(0, -2.2), STEEL, 4.6, 3.4); this.signPost(f.sub(2.9, .8), number(ICON.repair), .9, 1.25, 1);
      for (let i = 0; i < 4; i++) this.tyre(f, f.on(-2.4, .11 + i * .22, .2), true, ring);
      for (let i = 0; i < 3; i++) this.tyre(f, f.on(-1.5 + i * .14, .39, -.5), false, ring);
      this.tyre(f, f.on(.9, .11, 1.1), true, ring);
      this.table(f.sub(.5, -1.2), 1.8, .7, .82, IRON); const b = this.b(f.o);
      b.box(f, .1, .82, -1.2, .5, .22, .26, RED); b.box(f, .85, .82, -1.15, .3, .1, .2, DARK);
      for (let i = 0; i < 5; i++) b.tube(f.at(.35 + i * .06, .84, -1), f.at(.5 + i * .06, .84, -1.35), .012, STEEL, .012, 4);
      b.box(f, -.5, 0, .9, .6, .12, .3, DARK); b.tube(f.at(-.5, .1, .9), f.at(-.5, .34, .9), .05, RED, .04, 6, true);
      this.solid(f.on(-2.4, 0, .2), .45); this.stand(f, -.2, -.3, .4, 'camp'); this.stand(f, 1.5, .4, -.7, 'camp'); ring.dispose(); }
    // parked lorries and motorbikes
    const park = (kind: 'lorry' | 'commuter', s: number, lat: number, yaw: number, lean = 0): void => {
      const f = beside(g, S(s), lat, 'oncoming'), turn = Math.atan2(f.f.x, f.f.z) + yaw; this.parked.push({ kind, x: f.o.x, z: f.o.z, turn, lean });
      const dx = Math.sin(turn), dz = Math.cos(turn);
      if (kind === 'lorry') for (const k of [-2.7, -.9, .9, 2.7]) this.solids.push({ x: f.o.x + dx * k, z: f.o.z + dz * k, r: 1.45 }); else this.solids.push({ x: f.o.x, z: f.o.z, r: .7 });
    };
    park('lorry', 50, hw + 15, .95); park('lorry', -55, hw + 13, -.25); park('lorry', -63, -(hw + 14), .4);
    for (let i = 0; i < 3; i++) park('commuter', 27 + 1.5 * i, hw + 12.5, 1.2 + i * .22, .14);
    park('commuter', -18, -(hw + 11), -.8, .14);
    // flags and sponsor banners along the straight before the gate
    for (let k = 0, s = -64; s <= 72; s += 8, k++) for (const side of [-1, 1]) this.flag(beside(g, S(s), side * (hw + 3.4), 'oncoming'), 0, 0, 3.6 + .5 * ((k + side) & 1), FLAGS[(k * 2 + (side > 0 ? 1 : 0)) % FLAGS.length]!, -side);
    for (let k = 0, s = -46; s <= -12; s += 5.8, k++) for (const side of [-1, 1]) this.fence(S(s), S(s + 5.6), side * (hw + 4.6), 1 + ((k * 3 + side + 7) % 6) + 1);
    // marshals at the line and at the back of the grid
    this.stand(beside(g, 2, hw + 3.2), 0, 0, -.5, 'marshal'); this.stand(beside(g, 3, -(hw + 3.2)), 0, 0, .5, 'marshal'); this.stand(beside(g, S(-14), hw + 3.4), 0, 0, 0, 'marshal');
    this.stand(beside(g, S(-8), -(hw + 5.6)), 0, 0, 0, 'marshal');
    this.timing(beside(g, S(-3.5), -(hw + 5.2), 'oncoming'));
  }
  private stand(f: Frame, x: number, z: number, face: number, kind: Stand['kind']): void {
    const p = f.on(x, 0, z); this.stands.push({ x: p.x, z: p.z, face: Math.atan2(f.f.x, f.f.z) + face, kind });
  }
  private timing(f: Frame): void {
    const b = this.b(f.o);
    for (const x of [-1.35, 1.35]) b.tube(f.on(x, -.15, 0), f.at(x, 2.9, 0), .055, STEEL, .055, 6);
    b.box(f, 0, 1.6, -.06, 2.9, 1.28, .08, DARK);
    this.board(f.sub(0, 0), 2.92, 2.9, .72, banner(this.g.id === 'deosai' ? BANNER.deosai : BANNER.sarfaranga));
    // m:ss.t - four digits, the colon and the point are small boxes
    const xs = [-.98, -.3, .18, .86], w = .42, h = .74;
    for (const cx of xs) this.clock.push([f.at(cx - w / 2, 1.82, .012), f.at(cx + w / 2, 1.82, .012), f.at(cx + w / 2, 1.82 + h, .012), f.at(cx - w / 2, 1.82 + h, .012)]);
    for (const y of [2.02, 2.34]) b.box(f, -.64, y, .005, .09, .09, .01, YELLOW);
    b.box(f, .52, 1.84, .005, .09, .09, .01, YELLOW);
    this.solid(f.at(-1.35, 0, 0), .15); this.solid(f.at(1.35, 0, 0), .15);
  }
  private hut(f: Frame): void {
    const b = this.b(f.o);
    b.box(f, 0, -.4, 0, 5.4, .75, 4.1, IRON); b.box(f, 0, .35, 0, 5.2, 2.5, 3.9, PINE, PLANKS);
    for (const x of [-2.6, -.6, .6, 2.6]) b.box(f, x, .35, 1.98, .13, 2.5, .08, WOOD, PLANKS);
    b.box(f, 0, .36, 1.96, 1.1, 2.2, .04, DARK, PLANKS);
    for (const x of [-1.6, 1.6]) { b.box(f, x, 1.1, 1.96, 1.5, 1.3, .05, CANVAS_C); b.box(f, x, 1.18, 1.99, 1.36, 1.14, .03, colour(0x4d6675)); b.box(f, x, 1.18, 2.01, .06, 1.14, .02, CANVAS_C); b.box(f, x, 1.72, 2.01, 1.36, .06, .02, CANVAS_C); }
    for (const x of [-1, 1]) {
      const e0 = f.at(x * 3, 2.75, 2.5), e1 = f.at(x * 3, 2.75, -2.3), r0 = f.at(0, 3.95, 2.5), r1 = f.at(0, 3.95, -2.3), rust = x < 0 ? IRON : RUST;
      if (x > 0) b.cloth(e0, e1, r1, r0, rust, SHEET); else b.cloth(e1, e0, r0, r1, rust, SHEET);
    }
    for (const z of [-1.94, 1.94]) b.tri(f.at(-2.6, 2.85, z), f.at(2.6, 2.85, z), f.at(0, 3.9, z), PINE, PLANKS), b.tri(f.at(2.6, 2.85, z), f.at(-2.6, 2.85, z), f.at(0, 3.9, z), PINE, PLANKS);
    b.tube(f.at(1.7, 2.8, -.5), f.at(1.7, 4.4, -.5), .11, IRON, .11, 8, true);
    this.board(f.sub(0, 2.05), 2.38, 3.2, .8, banner(BANNER.guest));
    for (let i = 0; i < 9; i++) b.box(f, 3.6, 1 + i * .36, 2.6, .13, .36, .13, i % 2 ? RED : WHITE);
    b.box(f, 3.6, 0, 2.6, .5, 1.1, .45, IRON);
    this.flag(f, -3.6, 2.4, 5.2, WHITE, 1, .2);
    for (const x of [-1.7, 0, 1.7]) this.solid(f.at(x, 0, 0), 1.9);
  }

  /** Posts, ropes and a banner between two stations on one side. `print` 0 = rope only. */
  private fence(s0: number, s1: number, lateral: number, print: number): void {
    const a0 = beside(this.g, s0, lateral), a1 = beside(this.g, s1, lateral), b = this.b(a0.o), p = a0.o, q = a1.o;
    if (!this.dry(p) || !this.dry(q)) return;
    for (const o of [p, q]) b.tube(new Vector3(o.x, o.y - .15, o.z), new Vector3(o.x, o.y + 1.16, o.z), .03, BAMBOO, .03, 4);
    const lift = (o: Vector3, y: number) => new Vector3(o.x, o.y + y, o.z), mid = (y: number) => { const m = lift(p, y).add(lift(q, y)).multiplyScalar(.5); m.y -= .06; return m; };
    b.tube(lift(p, 1.1), mid(1.1), .011, WHITE, .011, 3); b.tube(mid(1.1), lift(q, 1.1), .011, WHITE, .011, 3);
    if (print > 0) {
      const i = [BANNER.tea, BANNER.fuel, BANNER.tyres, BANNER.wool, BANNER.fruit, BANNER.guest][(print - 1) % 6]!, w = p.distanceTo(q);
      // face the road: the left end as seen from there comes first
      const toRoad = a0.f, right = new Vector3().crossVectors(UP, toRoad), swap = right.dot(new Vector3().subVectors(q, p)) < 0, [l, r] = swap ? [q, p] : [p, q];
      const half = Math.min(1, 3.8 / w), lc = new Vector3().lerpVectors(l, r, .5 - half / 2), rc = new Vector3().lerpVectors(l, r, .5 + half / 2);
      b.cloth(lift(lc, .12), lift(rc, .12), lift(rc, 1.07), lift(lc, 1.07), WHITE, banner(i), [.06, .06, 0, 0]);
    } else { b.tube(lift(p, .62), mid(.62), .009, RED, .009, 3); b.tube(mid(.62), lift(q, .62), .009, RED, .009, 3); }
  }
  private crowdFences(): void {
    const g = this.g, offset = this.hw + 4.4;
    g.track.file.crowd.forEach(([s, side, count], group) => {
      const half = Math.max(6, Math.ceil(count / 5) * .95), steps = Math.ceil(half * 2 / 4.2);
      for (let i = 0; i < steps; i++) {
        const s0 = g.track.wrap(s - half + i * half * 2 / steps), s1 = g.track.wrap(s - half + (i + 1) * half * 2 / steps);
        this.fence(s0, s1, side * offset, (group * 5 + i * 3) % 4 === 0 ? 1 + group + i : 0);
      }
      this.flag(beside(g, g.track.wrap(s - half - .5), side * (offset + .4), 'oncoming'), 0, 0, 4.2, FLAGS[group % FLAGS.length]!, -side);
      this.flag(beside(g, g.track.wrap(s + half + .5), side * (offset + .4), 'oncoming'), 0, 0, 3.8, FLAGS[(group + 3) % FLAGS.length]!, -side);
    });
  }

  private checkpoints(): void {
    const g = this.g;
    g.track.checkpoints.forEach((s, i) => {
      if (i === 0) return;
      for (const side of [-1, 1]) {
        const f = beside(g, s, side * (this.hw + 1.7), 'oncoming'); if (!this.dry(f.o)) continue;
        this.flag(f, 0, -.05, 4.4, i % 2 ? YELLOW : ORANGE, -side, .3);
        this.signPost(f.sub(0, .05), number(i % 12), .82, 1.35, 1);
        this.softs.push(...[-2.2, 2.2].map(k => { const p = beside(g, g.track.wrap(s + k), side * (this.hw + 1.4)).o; return { kind: 'post' as const, x: p.x, y: p.y, z: p.z, turn: this.rnd() * 6.3 }; }));
      }
    });
  }
  private warnings(): void {
    const g = this.g, t = g.track, file = t.file, done: number[] = [];
    const put = (station: number, symbol: number): void => {
      const s = t.wrap(station - 75); if (done.some(d => Math.abs(t.gap(d, s)) < 25)) return; done.push(s);
      const right = beside(g, s, this.hw + 2, 'oncoming'), f = this.dry(right.o) ? right : beside(g, s, -(this.hw + 2), 'oncoming'); this.signPost(f, sign(symbol), 1.15, .95, 2);
    };
    for (const z of file.fords) {
      put(z.s0, SIGN.ford);
      for (const s of [z.s0, z.s1]) for (const side of [-1, 1]) { const p = beside(g, s, side * (this.hw + .7)).o, b = this.b(p); for (let j = 0; j < 6; j++) b.tube(new Vector3(p.x, p.y + j * .3 - .2, p.z), new Vector3(p.x, p.y + j * .3 + .1, p.z), .055, j % 2 ? RED : WHITE, .055, 6, j === 5); }
    }
    for (const s of file.crests) put(s, SIGN.crest);
    for (const s of file.hairpins) put(s, SIGN.hairpin);
    for (const z of file.mud) put(z.s0, SIGN.mud);
    for (const z of file.boulders) put(z.s0, SIGN.boulders);
    for (const z of file.washboard ?? []) put(z.s0, SIGN.washboard);
    for (const z of file.exposed) put(z.s0, SIGN.exposed);
  }
  private bends(): void {
    const g = this.g, t = g.track, tight = .012, posts = .006;
    const post = (s: number, lateral: number): void => { const p = t.at(s, lateral), at = new Vector3(p.x, g.height(p.x, p.z), p.z); if (this.dry(at)) this.softs.push({ kind: 'post', x: at.x, y: at.y, z: at.z, turn: Math.atan2(p.dx, p.dz) }); };
    for (let s = 12; s < t.length; s += 9) {
      const k = t.curvatureAt(s); if (Math.abs(k) > posts) post(s, -Math.sign(k) * (this.hw + 1.15));
    }
    for (const c of t.file.crests) for (let d = -32; d <= 8; d += 13) for (const side of [-1, 1]) if (Math.abs(t.curvatureAt(c + d)) <= posts) post(t.wrap(c + d), side * (this.hw + 1.15));
    // chevrons around the outside of tight bends
    let from = -1;
    for (let s = 0; s <= t.length; s += 4) {
      const hot = s < t.length && Math.abs(t.curvatureAt(s)) > tight;
      if (hot && from < 0) from = s;
      if (!hot && from >= 0) {
        const n = Math.max(1, Math.min(4, Math.round((s - from) / 11)));
        for (let i = 0; i < n; i++) {
          const at = from + (i + .5) * (s - from) / n, k = t.curvatureAt(at), f = beside(g, at, -Math.sign(k) * (this.hw + 2.6), 'oncoming');
          if (!this.dry(f.o)) continue;
          // turned half way to the road so the arrow is read on the way in and in the bend
          const road = beside(g, at, -Math.sign(k) * (this.hw + 2.6)), face = new Frame(g, f.o.x, f.o.z, f.f.x + road.f.x * .6, f.f.z + road.f.z * .6);
          this.signPost(face, sign(SIGN.chevron), .95, .75, 2, k < 0);
        }
        from = -1;
      }
    }
  }
  /** Tyre stacks and straw bales in the two places where cars most often leave the road: the sharpest bends far apart. */
  private barriers(): void {
    const g = this.g, t = g.track, spots: number[] = [];
    const order = [...Array(Math.floor(t.length / 4)).keys()].map(i => i * 4).filter(s => s > 150 && s < t.length - 150).sort((p, q) => Math.abs(t.curvatureAt(q)) - Math.abs(t.curvatureAt(p)));
    for (const s of order) { if (spots.every(o => Math.abs(t.gap(o, s)) > 500)) spots.push(s); if (spots.length === 2) break; }
    spots.forEach((s, which) => {
      const side = -Math.sign(t.curvatureAt(s)) || 1;
      for (let i = -6; i <= 6; i++) {
        const p = t.at(s + i * 1.5, side * (this.hw + 2.1)); const y = g.height(p.x, p.z);
        if (y < g.waterLevel(p.x, p.z)) continue;
        this.softs.push({ kind: which ? 'bale' : 'tyres', x: p.x, y, z: p.z, turn: Math.atan2(p.dx, p.dz) + (this.rnd() - .5) * .25 });
      }
    });
  }
}

/** The knockable shapes, around their own base. */
export function softShape(kind: Soft['kind']): Builder {
  const b = new Builder(), v = (x: number, y: number, z: number) => new Vector3(x, y, z);
  if (kind === 'post') {
    b.tube(v(0, -.15, 0), v(0, .55, 0), .055, WHITE, .05, 6); b.tube(v(0, .55, 0), v(0, .82, 0), .052, RED, .048, 6); b.tube(v(0, .82, 0), v(0, .95, 0), .048, WHITE, .044, 6, true);
  } else if (kind === 'tyres') {
    const ring = new TorusGeometry(.29, .12, 5, 11), m = new Matrix4(), q = new Quaternion().setFromUnitVectors(v(0, 0, 1), UP);
    for (let i = 0; i < 3; i++) b.add(ring, m.compose(v(i === 2 ? .03 : 0, .12 + i * .235, 0), q, v(1, 1, 1)), i === 1 ? WHITE : DARK, RUBBER);
    ring.dispose();
  } else {
    const g = (x: number, y: number, z: number) => v(x, y, z), hx = .27, hz = .62, h = .44, c = colour(0xc3a052);
    // slightly rounded straw bale, long side along the road, two strings
    const pts = [g(-hx, 0, hz), g(hx, 0, hz), g(hx, h, hz), g(-hx, h, hz), g(-hx, 0, -hz), g(hx, 0, -hz), g(hx, h, -hz), g(-hx, h, -hz)] as const;
    const [p0, p1, p2, p3, p4, p5, p6, p7] = pts;
    b.quad(p0, p1, p2, p3, c, STRAW); b.quad(p5, p4, p7, p6, c, STRAW); b.quad(p1, p5, p6, p2, c, STRAW); b.quad(p4, p0, p3, p7, c, STRAW); b.quad(p3, p2, p6, p7, c, STRAW);
    for (const z of [-.3, .3]) { b.tube(g(-hx - .005, h + .005, z), g(hx + .005, h + .005, z), .012, RUST, .012, 3); for (const x of [-hx - .005, hx + .005]) b.tube(g(x, 0, z), g(x, h, z), .012, RUST, .012, 3); }
  }
  return b;
}
