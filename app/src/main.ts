import { PerspectiveCamera, Scene, Fog, Vector3, WebGLRenderer, LinearSRGBColorSpace } from 'three';
import { AssetStore } from './core/assets.ts';
import type { Context } from './core/context.ts';
import type { Hour, MapId, Quality, Settings, Weather } from './core/types.ts';
import { Pipeline } from './gfx/pipeline.ts';
import { U, adoptTree, install } from './gfx/shared.ts';
import { loadGround } from './map/ground.ts';
import { World } from './world/index.ts';
import { Sky } from './world/sky.ts';

const query = new URLSearchParams(location.search), pick = <T extends string>(k: string, list: readonly T[], or: T): T => list.includes(query.get(k) as T) ? query.get(k) as T : or;
declare global { interface Window { rally: { ready: boolean; stats(): unknown; [k: string]: unknown } } }
window.rally = { ready: false, stats: () => null, times: {} };
/** Seconds since the page was opened at each step of loading. */
export const mark = (k: string): void => { (window.rally['times'] as Record<string, number>)[k] = +(performance.now() / 1000).toFixed(1); };

/** Renderer, camera and the calls every mode shares. */
export class Engine {
  readonly renderer: WebGLRenderer; readonly scene = new Scene(); readonly camera = new PerspectiveCamera(60, 1, .25, 42000); readonly pipeline: Pipeline; readonly assets: AssetStore; readonly sky = new Sky(); readonly focus = new Vector3(); world: World | null = null; cpu = 0; gpuFrames = 0;
  constructor(canvas: HTMLCanvasElement) {
    this.renderer = new WebGLRenderer({ canvas, antialias: false, alpha: false, depth: false, stencil: false, powerPreference: 'high-performance' }); this.renderer.outputColorSpace = LinearSRGBColorSpace; this.renderer.setPixelRatio(1); this.renderer.info.autoReset = false; install();
    this.scene.fog = new Fog(0, 1, 2); this.scene.matrixWorldAutoUpdate = true; this.assets = new AssetStore(this.renderer); const s = query.get('scale'); this.pipeline = new Pipeline(this.renderer, s ? Number(s) : undefined); addEventListener('resize', () => this.resize()); this.resize();
  }
  resize(): void { this.renderer.setSize(innerWidth, innerHeight, false); this.camera.aspect = innerWidth / innerHeight; this.camera.updateProjectionMatrix(); this.pipeline.resize(); }
  async stage(map: MapId, weather: Weather, hour: Hour, settings: Settings): Promise<Context> {
    mark('start'); const ground = await loadGround(map, f => this.assets.bytes(f)); mark('ground'); await this.sky.bake(this.renderer, map, hour, weather); mark('sky'); this.scene.environment = this.sky.environment;
    const ctx: Context = { renderer: this.renderer, scene: this.scene, camera: this.camera, ground, map, weather, hour, settings, sun: this.sky.direction, assets: this.assets, sunAt: (x, z) => this.world?.sunAt(x, z) ?? 1, time: () => U.uTime.value,
      adopt: (o, { cast = true } = {}) => { adoptTree(o, cast); return o; } };
    this.world?.dispose(); this.world = await World.create(ctx, this.sky); mark('world'); this.pipeline.setQuality(settings.quality); return ctx;
  }
  draw(now: number, ms: number): void { U.uTime.value = now / 1000; this.camera.updateMatrixWorld(); this.world?.update(this.camera, this.focus); this.renderer.info.reset(); this.pipeline.render(this.scene, this.camera); this.pipeline.pace(ms, now); }
  stats(): Record<string, unknown> { const i = this.renderer.info; return { draws: i.render.calls, triangles: i.render.triangles, patches: this.world?.terrain.patches, size: this.pipeline.pixels, textures: i.memory.textures, cpu: +this.cpu.toFixed(2) }; }
}
export const defaults: Settings = { quality: pick<Quality>('quality', ['low', 'medium', 'high'], 'medium'), camera: 'chase', master: .8, music: .5, voices: true, shake: true, manual: false, showFps: false };

/** Sandboxes of the teams and a free view: ?dev=world&at=1200&up=2&side=0&yaw=0&pitch=-4 */
async function sandbox(name: string): Promise<void> {
  const engine = new Engine(document.querySelector<HTMLCanvasElement>('#view')!); document.querySelector<HTMLElement>('#ui')!.style.display = name === 'ui' ? '' : 'none';
  document.querySelector<HTMLElement>('#boot')?.remove();
  const ctx = await engine.stage(pick<MapId>('map', ['sarfaranga', 'deosai'], 'sarfaranga'), pick<Weather>('weather', ['clear', 'rain', 'snow'], 'clear'), pick<Hour>('hour', ['morning', 'noon', 'evening'], 'evening'), { ...defaults });
  const n = (k: string, d: number) => Number(query.get(k) ?? d), t = ctx.ground.track, p = t.at(n('at', 0), n('side', 0)), y = ctx.ground.height(p.x, p.z) + n('up', 2.2), a = Math.atan2(p.dx, -p.dz) + n('yaw', 0) * Math.PI / 180, b = n('pitch', -4) * Math.PI / 180;
  engine.camera.fov = n('fov', 62); engine.camera.updateProjectionMatrix(); engine.camera.position.set(p.x, y, p.z); engine.camera.lookAt(p.x + Math.sin(a) * Math.cos(b), y + Math.sin(b), p.z - Math.cos(a) * Math.cos(b)); engine.focus.set(p.x, y, p.z);
  const modules: Record<string, () => Promise<{ run(ctx: Context, engine: Engine): unknown }>> = import.meta.glob('./*/dev.ts') as never; const load = modules[`./${name}/dev.ts`]; const mod = load ? await (await load()).run(ctx, engine) as { update?(dt: number): void } | undefined : undefined;
  await engine.renderer.compileAsync(engine.scene, engine.camera); let last = performance.now(), frames = 0; window.rally.stats = () => engine.stats(); window.rally['engine'] = engine;
  const loop = (now: number) => { requestAnimationFrame(loop); const ms = now - last; last = now; const c = performance.now(); mod?.update?.(Math.min(.1, ms / 1000)); engine.draw(now, ms); engine.cpu += (performance.now() - c - engine.cpu) * .05; if (++frames === 4) window.rally.ready = true; }; requestAnimationFrame(loop);
}
const dev = query.get('dev'); if (dev) sandbox(dev).catch(e => { console.error(e); }); else void import('./game.ts').then(m => m.start());
