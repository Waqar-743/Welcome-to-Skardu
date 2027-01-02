import { AmbientLight, DirectionalLight, Object3D, PCFShadowMap, type PerspectiveCamera, type Texture, Vector3 } from 'three';
import type { Context } from '../core/context.ts';
import type { Quality } from '../core/types.ts';
import { U } from '../gfx/shared.ts';
import { weakChip } from '../gfx/pipeline.ts';
import { Baked } from './bake.ts';
import { Grass } from './grass.ts';
import { horizon } from './horizon.ts';
import { noise2d } from './noise.ts';
import type { Sky } from './sky.ts';
import { Terrain } from './terrain.ts';
import { water } from './water.ts';

let noise: ReturnType<typeof noise2d> | null = null;
const SHADOW: Record<Quality, [number, number]> = { low: [1024, 26], medium: [1536, 34], high: [2048, 46] };   // pixels, half width in metres
/** Land, water, sky and light of one stage. */
export class World {
  readonly root = new Object3D(); readonly baked: Baked; readonly sun = new DirectionalLight(0xffffff, 1); readonly terrain: Terrain; readonly grass: Grass; private readonly half = { v: 34 }; private readonly at = new Vector3(); private readonly right = new Vector3(); private readonly up = new Vector3(); private readonly weak: boolean;
  private constructor(ctx: Context, baked: Baked, t: { color: Texture; relief: Texture; satellite: Texture; land: Texture }, sky: Sky) {
    this.weak = weakChip(ctx.renderer); this.baked = baked; this.terrain = new Terrain(ctx.ground, baked, { ...t, noise: noise!, sky: sky.texture });
    this.grass = new Grass(ctx.ground, baked, noise!, t.satellite, t.land);
    this.root.add(this.terrain.mesh, this.grass.mesh, horizon(ctx.ground, noise!, t.relief, t.color), water(ctx.ground, baked, noise!, t.satellite, sky.texture), sky.mesh, this.sun, this.sun.target, new AmbientLight(0, 0));
    this.sun.castShadow = true; this.sun.shadow.bias = -.0006; this.sun.shadow.normalBias = .035; this.sun.shadow.radius = 1.6; ctx.scene.add(this.root); ctx.renderer.shadowMap.enabled = true; ctx.renderer.shadowMap.type = PCFShadowMap; this.setQuality(ctx.settings.quality);
  }
  static async create(ctx: Context, sky: Sky): Promise<World> {
    noise ??= noise2d(); const d = `data/${ctx.map}/`; const baked = new Baked(ctx.ground);
    const [color, relief, satellite, land] = await Promise.all([ctx.assets.texture('textures/ground_color.ktx2', { color: false, repeat: true }), ctx.assets.texture('textures/ground_relief.ktx2', { color: false, repeat: true }), ctx.assets.texture(d + 'satellite.webp'), ctx.assets.texture(d + 'land.webp', { color: false })]);
    for (const t of [satellite, land]) { t.flipY = false; t.needsUpdate = true; }
    await baked.light(ctx.renderer, sky.direction); return new World(ctx, baked, { color, relief, satellite, land }, sky);
  }
  setQuality(q: Quality): void { const weak = this.weak; const [px, half] = SHADOW[q], s = this.sun.shadow; this.half.v = half; if (s.mapSize.x !== px) { s.mapSize.set(px, px); s.map?.dispose(); s.map = null; } const c = s.camera; c.left = c.bottom = -half; c.right = c.top = half; c.near = 1; c.far = 260; c.updateProjectionMatrix(); this.terrain.setQuality(q, weak); this.grass.setQuality(q); }
  sunAt(x: number, z: number): number { return this.baked.sunAt(x, z); }
  /** focus: the car, or the eye in free views. The shadow square looks ahead of it and moves in whole shadow pixels, so edges never swim. */
  update(camera: PerspectiveCamera, focus: Vector3): void {
    this.terrain.update(camera); this.grass.update(camera, focus); const s = this.sun, dir = U.uSun.value, c = U.uSunColor.value; s.color.copy(c); s.intensity = Math.PI;
    camera.getWorldDirection(this.at); this.at.y = 0; this.at.normalize().multiplyScalar(this.half.v * .55).add(focus); this.right.set(dir.z, 0, -dir.x).normalize(); this.up.crossVectors(dir, this.right); const px = this.half.v * 2 / s.shadow.mapSize.x;
    const a = this.at.dot(this.right), b = this.at.dot(this.up); this.at.addScaledVector(this.right, Math.round(a / px) * px - a).addScaledVector(this.up, Math.round(b / px) * px - b);
    s.target.position.copy(this.at); s.position.copy(this.at).addScaledVector(dir, 130); s.target.updateMatrixWorld(); s.updateMatrixWorld();
  }
  dispose(): void { this.root.removeFromParent(); this.terrain.dispose(); this.baked.dispose(); this.root.traverse(o => { const m = o as unknown as { geometry?: { dispose(): void }; material?: { dispose(): void } }; if (o !== undefined && m.geometry && o.renderOrder !== 50) { m.geometry.dispose(); m.material?.dispose(); } }); this.sun.shadow.map?.dispose(); }
}
