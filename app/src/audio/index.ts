/** All sound of the game: one graph, one limiter, everything made at load time and then only turned up and down. */
import type { Context } from '../core/context.ts';
import { clamp, type CameraMode, type CarState, type RaceState, type Settings, type SimEvent } from '../core/types.ts';
import { PlayerCar, Rivals } from './cars.ts';
import { burst, filter, gain, knob, loop, noise, patter, shot, to, tone, type Knob, type Loop } from './graph.ts';
import { Speech } from './speech.ts';

const CRASH = .075, THUMP = .07, SHIFT = .21, FX = .68;          // mixing constants of the Godot game
const CABIN = 1280, BONNET = 11000, OPEN = 20000;                // Hz heard from inside, from the bonnet, outside
const MUSIC = .75, MUSIC_RACING = .16;                           // theme level in the menu and under a race
const VOICE = .85;

const HITS = ['car_clunk', 'car_crash', 'car_thump'];
const LOOPS = ['motor960', 'motor2160', 'motor3600', 'motor5040', 'intake', 'whine', 'gravel', 'skid', 'horn', 'wind'].map(n => 'car_' + n);
const CALLS = ('get_ready checkpoint new_record stage_complete crest bumps tightens ford mud rocks narrow hairpin_left hairpin_right good_pace keep_pushing on_track well_done last_sector beep go '
  + [1, 2, 3, 4, 5, 6].map(i => `left_${i} right_${i}`).join(' ')).split(' ');
const BEDS = ['crowd', 'cheer2', 'murmur', 'flags', 'river', 'rain', 'wind', 'snow'].map(n => 'bed_' + n);
/** Notes the simulation may send that have no recording of their own. */
const SAME: Record<string, string> = { boulders: 'rocks', washboard: 'bumps', exposed: 'narrow', hairpin: 'hairpin_right' };

interface Spot { x: number; z: number }
interface Place { crowd: Spot[]; water: Spot[]; start: Spot; weather: string }
type Bed = 'murmur' | 'crowd' | 'flags' | 'river' | 'rain' | 'wind' | 'snow' | 'roof';

export class Sound {
  private readonly settings: Settings;
  private ac: BaseAudioContext | null = null; private live: AudioContext | null = null;
  private master!: Knob; private game!: Knob; private musicBus!: Knob; private voiceBus!: Knob; private cabin!: Knob;
  private sfx!: GainNode; private ambience!: GainNode; private uiBus!: GainNode; private voiceIn!: GainNode; private musicIn!: GainNode;
  private readonly bank = new Map<string, AudioBuffer>(); private hiss!: AudioBuffer;
  private car: PlayerCar | null = null; private rivals: Rivals | null = null;
  speech: Speech | null = null;
  private beds: Record<Bed, Loop> | null = null; private wantMusic = false; private duck = 1;
  private place: Place = { crowd: [], water: [], start: { x: 0, z: 0 }, weather: 'clear' };
  private paused = false; private phase = ''; private me: CarState | null = null; private nextCheer = 0; private nextRemark = 0;
  private readonly hidden = (): void => { if (document.hidden) void this.live?.suspend(); else void this.live?.resume(); };

  /** `context` is for tests that render into an OfflineAudioContext. */
  constructor(settings: Settings, context?: BaseAudioContext) { this.settings = settings; if (context) this.build(context); }

  private build(ac: BaseAudioContext): void {
    this.ac = ac;
    const out = ac.createGain(); out.gain.value = .8; out.connect(ac.destination);
    const limiter = ac.createDynamicsCompressor(); limiter.threshold.value = -5; limiter.knee.value = 3; limiter.ratio.value = 20; limiter.attack.value = .002; limiter.release.value = .16; limiter.connect(out);
    const master = gain(ac, limiter, this.settings.master), game = gain(ac, master, 1);
    this.master = knob(master.gain, this.settings.master); this.game = knob(game.gain, 1);
    const cabin = filter(ac, game, 'lowpass', OPEN); this.cabin = knob(cabin.frequency, OPEN);
    this.sfx = gain(ac, cabin, 1); this.ambience = gain(ac, cabin, 1); this.uiBus = gain(ac, master, .6);
    this.voiceIn = gain(ac, game, VOICE); this.voiceBus = knob(this.voiceIn.gain, VOICE);
    this.musicIn = gain(ac, game, 0); this.musicBus = knob(this.musicIn.gain, 0);
    this.hiss = noise(ac);
  }
  private context(): BaseAudioContext {
    if (!this.ac) { this.live = new AudioContext({ latencyHint: 'interactive' }); this.build(this.live); document.addEventListener('visibilitychange', this.hidden); }
    return this.ac!;
  }
  /** Call on the first key or click: browsers only start sound then. */
  unlock(): void { this.context(); if (this.live && this.live.state !== 'running' && !document.hidden) void this.live.resume(); }

  async load(ctx: Context): Promise<void> {
    const ac = this.context(), t = ctx.ground.track, at = (s: number, side = 0): Spot => { const p = t.at(t.wrap(s), side); return { x: p.x, z: p.z }; };
    const rivers = (t.file as { rivers?: number[] }).rivers ?? [];
    this.place = { crowd: t.file.crowd.map(([s, side]) => at(s, side * (t.halfWidth + 6.5))), water: [...rivers, ...t.file.fords.map(z => (z.s0 + z.s1) / 2)].map(s => at(s)), start: at(0), weather: ctx.weather };
    // Ogg Opus where the browser has it, AAC otherwise: only one set is downloaded
    const ext = typeof Audio !== 'undefined' && !new Audio().canPlayType('audio/ogg; codecs=opus') ? 'm4a' : 'ogg';
    await Promise.all([...LOOPS, ...HITS, ...CALLS, ...BEDS, 'theme'].filter(n => !this.bank.has(n)).map(async name => {
      try { const bytes = await ctx.assets.bytes(`audio/${name}.${ext}`); this.bank.set(name, await ac.decodeAudioData(bytes.slice(0))); }
      catch (e) { console.warn('sound missing', name, e); }
    }));
    this.make();
  }
  private make(): void {
    const ac = this.ac!;
    if (this.car || LOOPS.some(n => !this.bank.has(n))) return;
    this.car = new PlayerCar(ac, this.sfx, this.bank, this.hiss, (name, level, rate) => shot(ac, this.bank.get(name), this.sfx, level, rate));
    this.rivals = new Rivals(ac, this.sfx, this.bank);
    this.speech = new Speech(ac, this.voiceIn, this.bank);
    const bed = (name: string) => loop(ac, this.bank.get('bed_' + name) ?? this.hiss, this.ambience);
    const roof = filter(ac, this.ambience, 'highpass', 500);
    this.beds = { murmur: bed('murmur'), crowd: bed('crowd'), flags: bed('flags'), river: bed('river'), rain: bed('rain'), wind: bed('wind'), snow: bed('snow'), roof: loop(ac, patter(ac), roof, 0) };
    if (this.bank.has('theme')) loop(ac, this.bank.get('theme')!, this.musicIn, 0).gain.p.value = 1;
    this.setMusic(ac.currentTime);
  }

  /** A context that has not been allowed to start would save up every sound and play them all at once. */
  private get asleep(): boolean { return this.live !== null && this.live.state !== 'running'; }

  update(dt: number, cars: CarState[], race: RaceState, camera: CameraMode): void {
    const ac = this.ac; if (!ac || !this.car || this.paused || this.asleep) return;
    const t = ac.currentTime, s = this.settings;
    let me: CarState | undefined; for (let i = 0; i < cars.length && !me; i++) if (cars[i]!.player) me = cars[i];
    me ??= cars[0]; if (!me) return; this.me = me;
    if (race.phase !== this.phase) { if (race.phase === 'grid') this.speech!.note('get_ready'); this.phase = race.phase; }
    this.duck = race.phase === 'countdown' || race.phase === 'run' ? MUSIC_RACING / MUSIC : .6;
    to(this.master, s.master, t); to(this.voiceBus, s.voices ? VOICE : 0, t); this.setMusic(t);
    to(this.cabin, camera === 'cockpit' ? CABIN : camera === 'bonnet' ? BONNET : OPEN, t, .08);
    this.car.update(dt, me, race.phase === 'run');
    this.rivals!.update(cars, me);
    this.surroundings(me, camera, t);
    this.speech!.update();
  }

  /** Crowd, flags, river and weather around the car. */
  private surroundings(me: CarState, camera: CameraMode, t: number): void {
    const beds = this.beds!, p = this.place, speed = Math.abs(me.speed);
    let crowd = 1e9, water = 1e9;
    for (let i = 0; i < p.crowd.length; i++) crowd = Math.min(crowd, Math.hypot(p.crowd[i]!.x - me.px, p.crowd[i]!.z - me.pz));
    for (let i = 0; i < p.water.length; i++) water = Math.min(water, Math.hypot(p.water[i]!.x - me.px, p.water[i]!.z - me.pz));
    const start = Math.hypot(p.start.x - me.px, p.start.z - me.pz);
    const near = clamp(1 - crowd / 75, 0, 1), roused = clamp(1 - crowd / 40, 0, 1) * clamp(speed / 60, .25, 1);
    to(beds.murmur.gain, near * near * .55, t, .25); to(beds.crowd.gain, roused * .6, t, .2);
    if (crowd < 24 && speed > 45 && t > this.nextCheer) { shot(this.ac!, this.bank.get('bed_cheer2'), this.ambience, .42, .94 + Math.random() * .12); this.nextCheer = t + 9; }
    to(beds.flags.gain, clamp(1 - start / 70, 0, 1) * .3 * clamp(1 - speed / 90, .2, 1), t, .3);
    to(beds.river.gain, clamp(1 - water / 90, 0, 1) ** 2 * .6, t, .3);
    const rain = p.weather === 'rain' ? 1 : 0;
    to(beds.rain.gain, rain * .35, t, .3); to(beds.roof.gain, rain * (camera === 'cockpit' ? .5 : camera === 'bonnet' ? .16 : 0) * (1 + Math.min(1, speed / 100)), t, .15);
    to(beds.wind.gain, p.weather === 'snow' ? .06 : .14, t, .5); to(beds.snow.gain, p.weather === 'snow' ? .3 : 0, t, .5);
  }

  event(e: SimEvent): void {
    const ac = this.ac, say = this.speech; if (!ac || !this.car || !say || this.asleep) return;
    const t = ac.currentTime, mine = this.me?.id ?? 0, sfx = this.sfx;
    const play = (name: string, level: number, rate = 1, when = t, out: AudioNode = sfx): void => shot(ac, this.bank.get(name), out, level, rate, when);
    switch (e.type) {
      case 'count': play(e.value ? 'beep' : 'go', .9, 1, t, this.uiBus); break;
      case 'hit': {
        const close = e.car === mine || e.other === mine ? 1 : this.me ? clamp(1 - Math.hypot(e.x - this.me.px, e.z - this.me.pz) / 55, 0, 1) ** 2 * .7 : 0;
        const level = Math.min(FX, e.strength * CRASH) * close; if (level < .02) break;
        // layers: a knock, a bang with body, a heavy blow with breaking parts
        play('car_thump', level * .8, 1.1 + Math.random() * .2);
        if (e.strength > 2.5) play('car_crash', level, .9 + Math.random() * .2);
        if (e.strength > 7) { play('car_crash', level * .8, .62, t + .04); tone(ac, sfx, 85, level, .35, t, 'sine', .45); burst(ac, this.hiss, sfx, level * .35, 5200, 1500, .004, .45, 'highpass', t + .05); }
        break;
      }
      case 'land': if (e.car === mine) {
        play('car_thump', Math.min(FX, e.strength * THUMP), .8);
        if (e.air > .6) { play('car_clunk', .25, .7, t + .06); burst(ac, this.hiss, sfx, .2, 900, 300, .01, .35, 'lowpass'); }
      } break;
      case 'splash': if (e.car === mine) {
        const level = clamp(e.strength * .06, .1, .6);
        burst(ac, this.hiss, sfx, level, 2600, 500, .02, .6); burst(ac, this.hiss, sfx, level * .6, 6500, 3000, .06, .5, 'highpass');
        for (let i = 0; i < 5; i++) tone(ac, sfx, 380 + Math.random() * 500, level * .12, .06, t + .12 + Math.random() * .35, 'sine', 1.7);
      } break;
      case 'gear': if (e.car === mine) play('car_clunk', SHIFT, e.gear > 1 ? 1 : .85); break;
      case 'checkpoint': if (e.car === mine) {
        tone(ac, this.uiBus, 880, .22, .5); tone(ac, this.uiBus, 1318.5, .2, .7, t + .11);
        say.note(e.delta !== null && e.delta < 0 ? 'good_pace' : 'checkpoint');
      } break;
      case 'lap': if (e.car === mine && e.best && e.lap > 1) say.note('new_record'); break;
      case 'finish': if (e.car === mine) { [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => tone(ac, this.uiBus, f, .2, .8, t + i * .13)); say.note('stage_complete'); play('bed_cheer2', .5, 1, t, this.ambience); } break;
      case 'rank': if (e.to < e.from && t > this.nextRemark) { say.remark(e.to === 1 ? 'well_done' : 'keep_pushing'); this.nextRemark = t + 20; } break;
      case 'drift': { const step = e.grade === 'perfect' ? 3 : e.grade === 'great' ? 2 : 1; for (let i = 0; i <= step; i++) tone(ac, this.uiBus, 660 * 2 ** (i / 3), .11, .25, t + i * .07, 'triangle'); break; }
      case 'note': say.note(SAME[e.note] ?? e.note); break;
      case 'warning': if (e.kind !== 'edge') { tone(ac, this.uiBus, 330, .18, .18, t, 'square'); tone(ac, this.uiBus, 262, .18, .25, t + .2, 'square'); } break;
      case 'wreck': if (e.car === mine) { play('car_crash', FX, .55); burst(ac, this.hiss, sfx, .18, 3500, 2500, .3, 1.6, 'highpass', t + .3); } break;
      case 'reset': if (e.car === mine) tone(ac, this.uiBus, 500, .15, .25, t, 'triangle', 1.6); break;
    }
  }

  /** Menu blips. Made on the spot, so they work before anything is loaded. */
  ui(name: 'move' | 'ok' | 'back' | 'start'): void {
    const ac = this.context(), t = ac.currentTime, out = this.uiBus;
    if (name === 'move') tone(ac, out, 620, .16, .07, t, 'triangle');
    else if (name === 'ok') { tone(ac, out, 660, .2, .1, t, 'triangle'); tone(ac, out, 990, .2, .18, t + .06, 'triangle'); }
    else if (name === 'back') { tone(ac, out, 620, .18, .1, t, 'triangle'); tone(ac, out, 415, .18, .16, t + .06, 'triangle'); }
    else { tone(ac, out, 392, .22, .4, t, 'triangle'); tone(ac, out, 523.25, .22, .4, t + .09, 'triangle'); tone(ac, out, 783.99, .22, .5, t + .18, 'triangle'); }
  }

  private setMusic(t: number): void { to(this.musicBus, this.wantMusic ? this.settings.music * MUSIC * this.duck : 0, t, .5); }
  music(on: boolean): void { this.wantMusic = on; if (this.ac) this.setMusic(this.ac.currentTime); }

  /** Race sound, voices and music fall silent at once; menu blips stay. */
  pause(on: boolean): void {
    this.paused = on; if (!this.ac) return;
    const t = this.ac.currentTime; this.game.v = on ? 0 : 1; this.game.p.cancelScheduledValues(t); this.game.p.setTargetAtTime(this.game.v, t, on ? .006 : .04);
  }
  /** Leaving a race: everything of the race goes quiet, the music stays as asked. */
  stop(): void {
    this.phase = ''; this.me = null; this.duck = 1; this.car?.silence(); this.rivals?.silence(); this.speech?.clear(); this.pause(false);
    if (!this.ac) return;
    const t = this.ac.currentTime; if (this.beds) for (const b of Object.values(this.beds)) to(b.gain, 0, t, .05);
    to(this.cabin, OPEN, t); this.setMusic(t);
  }
}
