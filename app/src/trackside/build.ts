/** Small tools shared by the stage parts: a geometry builder, places beside the track and shader patches. Only used while creating. */
import { BufferAttribute, BufferGeometry, Color, type Material, Matrix3, Matrix4, Vector3 } from 'three';
import type { Ground } from '../map/ground.ts';
import { U } from '../gfx/shared.ts';
import { FLAT, type Rect } from './atlas.ts';

export const UP = new Vector3(0, 1, 0);
export const colour = (hex: number): Color => new Color(hex);

/** A spot beside the track: x axis to the right of whoever stands there facing `front`, y up, z = front. */
export class Frame {
  readonly o: Vector3; readonly f: Vector3; readonly r: Vector3; private readonly g: Ground;
  constructor(g: Ground, x: number, z: number, frontX: number, frontZ: number) {
    this.g = g; this.o = new Vector3(x, g.height(x, z), z); this.f = new Vector3(frontX, 0, frontZ).normalize(); this.r = new Vector3().crossVectors(UP, this.f);
  }
  /** Local point; y is above the height of the frame's own origin. */
  at(x: number, y: number, z: number): Vector3 { return new Vector3(this.o.x + this.r.x * x + this.f.x * z, this.o.y + y, this.o.z + this.r.z * x + this.f.z * z); }
  /** Local point whose y is measured from the ground under it. */
  on(x: number, y: number, z: number): Vector3 { const p = this.at(x, 0, z); p.y = this.g.height(p.x, p.z) + y; return p; }
  /** A child frame on the ground, turned by `yaw` radians. */
  sub(x: number, z: number, yaw = 0): Frame { const p = this.at(x, 0, z), c = Math.cos(yaw), s = Math.sin(yaw); return new Frame(this.g, p.x, p.z, this.f.x * c + this.r.x * s, this.f.z * c + this.r.z * s); }
}
/** Frame at track station s, `lateral` metres to the right of the centre line, its front turned to the road (or back down the track). */
export function beside(g: Ground, s: number, lateral: number, face: 'road' | 'oncoming' = 'road'): Frame {
  const p = g.track.at(s, lateral), side = lateral >= 0 ? -1 : 1;
  return face === 'road' ? new Frame(g, p.x, p.z, -p.dz * side, p.dx * side) : new Frame(g, p.x, p.z, -p.dx, -p.dz);
}

const a = new Vector3(), b = new Vector3(), n = new Vector3(), x = new Vector3(), y = new Vector3();
/** Collects triangles with position, normal, uv, colour and a wind weight. One builder = one draw. */
export class Builder {
  private readonly pos: number[] = []; private readonly nor: number[] = []; private readonly uv: number[] = []; private readonly col: number[] = []; private readonly wind: number[] = [];
  get triangles(): number { return this.pos.length / 9; }
  private push(p: Vector3, nn: Vector3, u: number, v: number, c: Color, w: number): void { this.pos.push(p.x, p.y, p.z); this.nor.push(nn.x, nn.y, nn.z); this.uv.push(u, v); this.col.push(c.r, c.g, c.b); this.wind.push(w); }
  /** Counter-clockwise seen from the front. */
  tri(p0: Vector3, p1: Vector3, p2: Vector3, c: Color, r: Rect = FLAT, uvs: [number, number, number, number, number, number] = [0, 1, 1, 1, .5, 0], w: [number, number, number] = [0, 0, 0]): void {
    n.crossVectors(a.subVectors(p1, p0), b.subVectors(p2, p0)).normalize();
    const U0 = (t: number) => r.u0 + (r.u1 - r.u0) * t, V0 = (t: number) => r.v0 + (r.v1 - r.v0) * t;
    this.push(p0, n, U0(uvs[0]), V0(uvs[1]), c, w[0]); this.push(p1, n, U0(uvs[2]), V0(uvs[3]), c, w[1]); this.push(p2, n, U0(uvs[4]), V0(uvs[5]), c, w[2]);
  }
  /** Bottom left, bottom right, top right, top left as seen from the front. `s0..s1` is the slice of the rect used across. */
  quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c: Color, r: Rect = FLAT, w: [number, number, number, number] = [0, 0, 0, 0], s0 = 0, s1 = 1): void {
    this.tri(p0, p1, p2, c, r, [s0, 1, s1, 1, s1, 0], [w[0], w[1], w[2]]); this.tri(p0, p2, p3, c, r, [s0, 1, s1, 0, s0, 0], [w[0], w[2], w[3]]);
  }
  /** Cloth seen from both sides; the print reads the right way on each. */
  cloth(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c: Color, r: Rect = FLAT, w: [number, number, number, number] = [0, 0, 0, 0], s0 = 0, s1 = 1): void {
    this.quad(p0, p1, p2, p3, c, r, w, s0, s1); this.quad(p1, p0, p3, p2, c, r, [w[1], w[0], w[3], w[2]], 1 - s1, 1 - s0);
  }
  /** A round bar from p to q with `sides` faces and closed ends if asked. */
  tube(p: Vector3, q: Vector3, r0: number, c: Color, r1 = r0, sides = 6, cap = false, r: Rect = FLAT): void {
    const d = new Vector3().subVectors(q, p).normalize(); x.crossVectors(d, Math.abs(d.y) < .9 ? UP : a.set(1, 0, 0)).normalize(); y.crossVectors(d, x);
    const ring = (o: Vector3, rad: number, i: number) => { const t = i / sides * Math.PI * 2; return new Vector3().copy(o).addScaledVector(x, Math.cos(t) * rad).addScaledVector(y, Math.sin(t) * rad); };
    const X = x.clone(), Y = y.clone();
    for (let i = 0; i < sides; i++) {
      x.copy(X); y.copy(Y);
      const p0 = ring(p, r0, i), p1 = ring(p, r0, i + 1), p2 = ring(q, r1, i + 1), p3 = ring(q, r1, i);
      this.quad(p0, p1, p2, p3, c, r);
      if (cap) { this.tri(p, p1, p0, c, r); this.tri(q, p3, p2, c, r); }
    }
  }
  /** A box standing in a frame: centre of its base at local (cx, cy, cz). */
  box(f: Frame, cx: number, cy: number, cz: number, w: number, h: number, d: number, c: Color, r: Rect = FLAT, front: Rect = r): void {
    const x0 = cx - w / 2, x1 = cx + w / 2, z0 = cz - d / 2, z1 = cz + d / 2, P = (i: number, j: number, k: number) => f.at(i, j, k), top = cy + h;
    this.quad(P(x0, cy, z1), P(x1, cy, z1), P(x1, top, z1), P(x0, top, z1), c, front);
    this.quad(P(x1, cy, z0), P(x0, cy, z0), P(x0, top, z0), P(x1, top, z0), c, r);
    this.quad(P(x1, cy, z1), P(x1, cy, z0), P(x1, top, z0), P(x1, top, z1), c, r);
    this.quad(P(x0, cy, z0), P(x0, cy, z1), P(x0, top, z1), P(x0, top, z0), c, r);
    this.quad(P(x0, top, z1), P(x1, top, z1), P(x1, top, z0), P(x0, top, z0), c, r);
  }
  /** Appends a ready three.js shape, moved by `at`, painted `c`, its uv mapped into the rect. */
  add(shape: BufferGeometry, at: Matrix4, c: Color, r: Rect = FLAT): void {
    const g = shape.index ? shape.toNonIndexed() : shape, p = g.getAttribute('position'), m = g.getAttribute('normal'), t = g.getAttribute('uv'), turn = new Matrix3().getNormalMatrix(at), q = new Vector3(), nn = new Vector3();
    for (let i = 0; i < p.count; i++) {
      q.fromBufferAttribute(p, i).applyMatrix4(at); nn.fromBufferAttribute(m, i).applyMatrix3(turn).normalize();
      this.push(q, nn, r.u0 + (r.u1 - r.u0) * (t ? ((t.getX(i) % 1) + 1) % 1 : 0), r.v0 + (r.v1 - r.v0) * (t ? ((t.getY(i) % 1) + 1) % 1 : 0), c, 0);
    }
  }
  geometry(): BufferGeometry {
    const g = new BufferGeometry();
    g.setAttribute('position', new BufferAttribute(new Float32Array(this.pos), 3)); g.setAttribute('normal', new BufferAttribute(new Float32Array(this.nor), 3));
    g.setAttribute('uv', new BufferAttribute(new Float32Array(this.uv), 2)); g.setAttribute('color', new BufferAttribute(new Float32Array(this.col), 3));
    g.setAttribute('aWind', new BufferAttribute(new Float32Array(this.wind), 1));
    g.setIndex([...Array(this.pos.length / 3).keys()]); g.computeBoundingSphere(); g.computeBoundingBox(); return g;
  }
}

/** Adds shader code to a standard material before adopt() connects it to the shared light. `key` names the program. */
export function patch<M extends Material>(m: M, key: string, vertex: { head?: string; body?: string; replace?: [string, string][] }, fragment?: { head?: string; body?: string; replace?: [string, string][] }, uniforms: Record<string, { value: unknown }> = {}): M {
  m.onBeforeCompile = shader => {
    Object.assign(shader.uniforms, uniforms); shader.uniforms['uTime'] = U.uTime;
    let v = shader.vertexShader, f = shader.fragmentShader;
    v = 'uniform float uTime;\n' + (vertex.head ?? '') + '\n' + v;
    if (vertex.body) v = v.replace('#include <begin_vertex>', '#include <begin_vertex>\n' + vertex.body);
    for (const [from, to] of vertex.replace ?? []) v = v.replace(from, to);
    if (fragment?.head) f = fragment.head + '\n' + f;
    if (fragment?.body) f = f.replace('#include <color_fragment>', '#include <color_fragment>\n' + fragment.body);
    for (const [from, to] of fragment?.replace ?? []) f = f.replace(from, to);
    shader.vertexShader = v; shader.fragmentShader = f;
  };
  m.customProgramCacheKey = () => 'stage-' + key;
  return m;
}
