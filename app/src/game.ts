import { Vector3 } from 'three';
import type { Context } from './core/context.ts';
import type { CarId, CarState, Controls, Hour, MapId, RaceOptions, Settings, Weather } from './core/types.ts';
import { CarCamera, CarsView } from './cars/index.ts';
import { Effects } from './fx/index.ts';
import { Engine, mark } from './main.ts';
import { U } from './gfx/shared.ts';
import { RaceSim } from './sim/index.ts';
import { Sound } from './audio/index.ts';
import { Trackside } from './trackside/index.ts';
import { Ui } from './ui/index.ts';
import { lookBack, readControls } from './ui/input.ts';
import { hasSettings, loadSettings } from './ui/store.ts';

const STEP = 1 / 120, MEGABYTES = 18, query = new URLSearchParams(location.search);
const idle: Controls = { throttle: 0, brake: 0, steer: 0, drift: false, shift: 0, horn: false }, parked: Controls = { ...idle, brake: 1 };
type Mode = 'menu' | 'race' | 'paused' | 'over' | 'replay' | 'busy';
const nextFrame = () => new Promise<void>(r => requestAnimationFrame(() => r()));

/** Connects the simulation, the views, the sound and the interface. */
class Game {
  private readonly engine: Engine; private readonly ui: Ui; private readonly settings: Settings; private readonly sound: Sound; private mode: Mode = 'busy'; private ctx!: Context; private sim!: RaceSim; private cars!: CarsView; private fx!: Effects; private ghost: CarsView | null = null; private side: Trackside | null = null; private eye!: CarCamera;
  private place = ''; private options: RaceOptions; private rest = 0; private last = 0; private over = 0; private drift = 0; private replayAt = 0; private clock = 0; private ghosts = new Map<string, ArrayBuffer>(); private readonly focus = new Vector3(); private job: Promise<void> = Promise.resolve(); private measure = { sim: 0, views: 0, draw: 0 };
  constructor(canvas: HTMLCanvasElement, root: HTMLElement) {
    this.settings = loadSettings(); const q = query.get('quality'); if (q === 'low' || q === 'medium' || q === 'high') this.settings.quality = q; this.sound = new Sound(this.settings);
    this.ui = new Ui(root, this.settings, {
      start: o => this.queue(() => this.race(o)), resume: () => { this.mode = 'race'; this.sound.pause(false); }, pause: () => { if (this.mode === 'race') { this.mode = 'paused'; this.sound.pause(true); } },
      restart: () => this.queue(() => this.race(this.options)), quit: () => this.queue(() => this.garage()), replay: () => { this.replayAt = 0; this.mode = 'replay'; },
      previewCar: id => this.queue(() => this.showCar(id)), previewStage: (map, weather, hour) => this.queue(async () => {
        // the menu stays usable: wait until the choice has settled, then rebuild behind it
        const n = this.wish; await new Promise(r => setTimeout(r, 450)); if (n !== this.wish) return; document.body.classList.add('busy'); await nextFrame(); await nextFrame();
        try { await this.stage(map, weather, hour, true); await this.garage(); } finally { document.body.classList.remove('busy'); } }),
      settingsChanged: s => { this.eye.mode = s.camera; this.engine.world?.setQuality(s.quality); this.engine.pipeline.setQuality(s.quality); }, camera: () => { const m = ['chase', 'far', 'bonnet', 'cockpit'] as const; this.eye.mode = m[(m.indexOf(this.eye.mode) + 1) % 4]!; },
      reset: () => this.sim.resetPlayer(), seek: t => { this.replayAt = t; if (t >= this.sim.replay.duration) { this.mode = 'over'; this.sim.replay.seek(this.sim.replay.duration); } }, sound: n => this.sound.ui(n) });
    this.options = { ...this.ui.options }; for (const k of ['map', 'weather', 'hour', 'car', 'difficulty'] as const) { const v = query.get(k); if (v) Reflect.set(this.options, k, v); } for (const k of ['rivals', 'laps', 'seed'] as const) { const v = query.get(k); if (v) this.options[k] = Number(v); } Object.assign(this.ui.options, this.options);
    this.engine = new Engine(canvas); if (!q && !hasSettings() && !this.engine.pipeline.weak) this.settings.quality = 'high'; this.engine.renderer.domElement.addEventListener('webglcontextlost', e => { e.preventDefault(); this.ui.show('lowGpu'); });
    for (const e of ['keydown', 'pointerdown']) addEventListener(e, () => this.sound.unlock(), { once: true }); document.addEventListener('visibilitychange', () => { this.last = performance.now(); if (document.hidden) this.sound.pause(true); else if (this.mode !== 'paused') this.sound.pause(false); });
  }
  /** Changes of stage or car run one after the other; quick key presses only keep the last wish. */
  private wish = 0;
  private queue(work: () => Promise<void>): void { const n = ++this.wish; this.job = this.job.then(async () => { if (n !== this.wish) return; try { await work(); } catch (e) { console.error(e); this.ui.show('offline'); } }); }
  private progress(label: string): void { let bytes = 0; for (const e of performance.getEntriesByType('resource') as PerformanceResourceTiming[]) bytes += e.encodedBodySize; this.ui.loading(Math.min(MEGABYTES, bytes / 1e6), MEGABYTES, label); }
  async boot(): Promise<void> {
    performance.setResourceTimingBufferSize(1000); this.progress('Loading the mountains'); const timer = setInterval(() => this.progress('Loading the mountains'), 120); const o = this.options;
    try { await this.stage(o.map, o.weather, o.hour); await this.garage(); } finally { clearInterval(timer); }
    this.last = performance.now(); requestAnimationFrame(this.frame); await nextFrame(); await nextFrame(); this.ui.show('menu'); this.ui.ready(); window.rally.ready = true; mark('ready');
    const go = query.get('race'); if (go !== null) { this.ui.show('loading'); this.queue(() => this.race({ ...this.ui.options })); }
  }
  private async stage(map: MapId, weather: Weather, hour: Hour, quiet = false): Promise<void> {
    const place = `${map} ${weather} ${hour}`; if (place === this.place) return; this.mode = 'busy'; if (this.place && !quiet) this.ui.show('loading'); this.place = '';
    this.cars?.dispose(); this.fx?.dispose(); this.side?.dispose(); this.side = null;
    this.ctx = await this.engine.stage(map, weather, hour, this.settings); this.eye = new CarCamera(this.ctx); this.side = await Trackside.create(this.ctx); mark('trackside'); await this.sound.load(this.ctx); mark('sound'); this.place = place;
  }
  /** A fresh field of cars on the start line, with everything compiled and uploaded before it is shown. */
  private async field(o: RaceOptions): Promise<void> {
    this.cars?.dispose(); this.ghost?.dispose(); this.ghost = null; this.fx?.dispose(); this.options = { ...o }; this.sim = new RaceSim(this.ctx.ground, o); this.sim.setManual(this.settings.manual); this.sim.setSolids(this.side!.solids()); this.sim.interpolate(1);
    if (o.rivals === 0) { this.sim.setGhost(this.ghosts.get(this.key(o)) ?? null); if (this.sim.ghost) this.ghost = (await CarsView.create(this.ctx, [this.sim.ghost])).asGhost(); }
    [this.cars, this.fx] = await Promise.all([CarsView.create(this.ctx, this.sim.cars), Effects.create(this.ctx, this.sim.cars)]); mark('cars'); this.eye.update(0, this.sim.cars[0]!, false); await this.engine.renderer.compileAsync(this.ctx.scene, this.ctx.camera); mark('compile');
    this.rest = 0;
  }
  private key(o: RaceOptions): string { return [o.map, o.weather, o.laps].join(); }
  private async garage(): Promise<void> { const wish = this.wish; await this.field({ ...this.ui.options, rivals: 0 }); this.ui.setGhost(this.ghosts.has(this.key(this.ui.options))); this.mode = 'menu'; this.sound.music(true); if (wish === this.wish && this.ui.screen === 'loading' && window.rally.ready) { await nextFrame(); await nextFrame(); this.ui.show('menu'); this.ui.ready(); } }
  private async showCar(id: CarId): Promise<void> { await this.field({ ...this.ui.options, car: id, rivals: 0 }); this.mode = 'menu'; }
  private async race(o: RaceOptions): Promise<void> {
    await this.stage(o.map, o.weather, o.hour); this.mode = 'busy'; await this.field(o); this.drift = 0; this.over = 0; this.sound.music(false); this.sound.pause(false); this.aside(0);
    // one look down the road and one back, so the first corner brings no new uploads
    const c = this.sim.cars[0]!; this.eye.update(0, c, true); this.draw(0, 16); await nextFrame(); this.eye.update(0, c, false); this.draw(0, 16); await nextFrame();
    if (query.has('auto')) this.sim.setAutopilot(true, Number(query.get('auto')) || .99); this.ui.show('hud'); this.ui.ready(); this.sim.startCountdown(); this.mode = 'race';
  }
  private draw(dt: number, ms: number): void {
    const c = this.sim.cars[0]!, t0 = performance.now(); this.cars.update(dt, this.mode === 'menu' || this.mode === 'replay' ? 'chase' : this.eye.mode); this.ghost?.update(dt, 'chase'); this.fx.update(dt); this.side?.update(dt, c); const t1 = performance.now();
    this.engine.focus.copy(this.focus.set(c.px, c.py, c.pz)); const p = this.engine.pipeline, fast = this.mode === 'race' ? Math.max(0, Math.min(1, (c.speed - 70) / 110)) + c.boost * .25 * (c.drifting ? 0 : 1) : 0; p.speed += (fast - p.speed) * Math.min(1, dt * 4); p.damage = this.mode === 'race' ? Math.max(0, 1 - c.health / 35) * .7 : 0;
    this.engine.draw(performance.now(), ms); const t2 = performance.now(); this.measure.views += (t1 - t0 - this.measure.views) * .03; this.measure.draw += (t2 - t1 - this.measure.draw) * .03;
  }
  /** The menu sits on the left, so the car is shown right of the middle. */
  private aside(k: number): void { const c = this.ctx.camera, w = innerWidth, h = innerHeight; if (k && innerWidth > 700) c.setViewOffset(w, h, -w * k, -h * .03, w, h); else if (c.view?.enabled) c.clearViewOffset(); }
  private frame = (now: number): void => {
    requestAnimationFrame(this.frame); const ms = now - this.last; this.last = now; if (this.mode === 'busy' || document.hidden) return; const dt = Math.min(.05, ms / 1000), sim = this.sim, me = sim.cars[0]!, c0 = performance.now(); this.clock += dt;
    if (this.mode === 'race' || this.mode === 'over') {
      this.rest = Math.min(.1, this.rest + dt * sim.race.slowMotion); const input = this.mode === 'over' ? parked : readControls(); let first = true;
      while (this.rest >= STEP) { sim.step(first ? input : { ...input, shift: 0 }); first = false; this.rest -= STEP; } sim.interpolate(this.rest / STEP); const c1 = performance.now(); this.measure.sim += (c1 - c0 - this.measure.sim) * .03;
      for (const e of sim.drainEvents()) { this.sound.event(e); this.fx.event(e); this.side?.event(e); this.ui.event(e, sim.cars); if (e.type === 'drift') this.drift += e.score; if (e.type === 'hit' && (e.car === 0 || e.other === 0)) this.eye.shake(Math.min(1, e.strength / 9)); if (e.type === 'land' && e.car === 0) this.eye.shake(Math.min(.7, e.strength / 12)); }
      if (this.mode === 'race' && (sim.race.phase === 'finished' || sim.race.phase === 'wrecked')) { this.over += dt; if (this.over > 2.6) this.finish(); }
      if (this.mode === 'race') this.eye.update(dt, me, lookBack()); else this.eye.orbit(this.clock, me); this.ui.hud(me, sim.race, sim.cars, dt); this.sound.update(dt, sim.cars, sim.race, this.eye.mode);
    } else if (this.mode === 'menu') { this.eye.orbit(this.clock, me); this.aside(.15); this.sound.update(dt, [], sim.race, 'chase'); }
    else if (this.mode === 'replay') { this.replayAt += dt; if (this.replayAt >= sim.replay.duration) this.replayAt = 0; sim.replay.seek(this.replayAt); this.eye.replay(this.replayAt, me, dt); this.ui.replayTime(this.replayAt, sim.replay.duration); this.sound.update(dt, sim.cars, sim.race, 'chase'); }
    this.draw(dt, ms);
  };
  private finish(): void {
    const o = this.options; this.mode = 'over'; if (!o.rivals && this.sim.race.phase === 'finished') { const g = this.sim.ghostData(); if (g) this.ghosts.set(this.key(o), g); }
    this.ui.results(this.sim.results(), this.sim.race, { drift: this.drift, startRank: Math.min(4, o.rivals + 1), ghost: this.ghosts.has(this.key(o)) });
  }
  stats(): Record<string, unknown> { const c = this.sim?.cars[0], r = this.sim?.race, x = (v: number) => +v.toFixed(2); return { ...this.engine.stats(), mode: this.mode, place: this.place, sim: x(this.measure.sim), views: x(this.measure.views), render: x(this.measure.draw), phase: r?.phase, time: r && x(r.time), rank: r?.rank, lap: r?.lap, s: c && Math.round(c.s), lateral: c && x(c.lateral), speed: c && Math.round(c.speed), health: c?.health, drift: c && x(c.driftAngle), exposure: x(U.uExposure.value) }; }
  get state(): { sim: RaceSim; cars: CarState[]; engine: Engine } { return { sim: this.sim, cars: this.sim.cars, engine: this.engine }; }
}
export async function start(): Promise<void> {
  const canvas = document.querySelector<HTMLCanvasElement>('#view')!, root = document.querySelector<HTMLElement>('#ui')!;
  if (!document.createElement('canvas').getContext('webgl2')) { const u = new Ui(root, loadSettings(), { start() {}, resume() {}, restart() {}, quit() {}, replay() {}, previewCar() {}, previewStage() {}, settingsChanged() {} }); u.show('webgl'); return; }
  const g = new Game(canvas, root); window.rally.stats = () => g.stats(); window.rally['game'] = g; await g.boot();
}
