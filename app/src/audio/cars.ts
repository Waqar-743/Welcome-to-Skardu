/** Engine, tyres and wind of the player's car, and up to three rivals heard from where they are.
 *  The mixing constants are those of the Godot game. */
import { clamp, lerp, type CarId, type CarState, type Surface } from '../core/types.ts';
import { burst, filter, gain, knob, loop, to, type Knob, type Loop } from './graph.ts';

const BANDS = [960, 2160, 3600, 5040];                           // rpm the four engine loops were made at
const GAIN = .82, MAX = .6, BASE = .18, PULL = .25, RUMBLE = .065, DIP = .48, INTAKE = .15, INTAKE_RPM = 3300, LOAD = 21;
const WIND = .33, WIND_PITCH = .64, WIND_RISE = .59, SKID = .28, SKID_SOFT = .12, SKID_PITCH = 1.09, SOFT_PITCH = .72, SKID_RISE = .31;
const WHINE = .042, WHINE_PITCH = .47, WHINE_RISE = 1.48, SPEED = 164, HORN = .29, LOW = .45, HIGH = 2.4;
const RIVAL = .2, RANGE = 60;                                    // rival level and how far (m) one is heard
const PITCH: Record<CarId, number> = { jeep: 1, wagon: .92, pickup: .85, compact: 1.13 };   // every car a little different
/** rolling noise per surface: level, speed of the gravel loop, brightness (Hz) */
const ROLL: Record<Surface, [number, number, number]> = {
  asphalt: [.12, 1.05, 1500], dirt: [.34, .82, 4800], sand: [.42, .55, 1300], gravel: [.46, .93, 9000], grass: [.22, .6, 1700], rock: [.4, 1.12, 7000], mud: [.34, .44, 800], water: [.2, .6, 2600],
};
const mixed = (v: number): number => clamp(v, 0, MAX) * GAIN;
const pitched = (v: number): number => clamp(v, LOW, HIGH);
/** How loud engine loop i is at this rpm: neighbours cross over with equal power. */
function blend(rpm: number, i: number): number {
  const diff = rpm - BANDS[i]!, j = clamp(diff >= 0 ? i : i - 1, 0, 2);
  return Math.sqrt(Math.max(0, 1 - Math.abs(diff) / (BANDS[j + 1]! - BANDS[j]!)));
}

export class PlayerCar {
  private readonly motors: Loop[]; private readonly intake: Loop; private readonly whine: Loop; private readonly wind: Loop; private readonly horn: Loop;
  private readonly roll: Loop; private readonly skid: Loop; private readonly rollColour: Knob;
  private readonly squeal: Knob; private readonly spray: Knob; private readonly rush: Knob;
  private load = 0; private shift = 0; private press = 0; private boost = 0; private heat = 0; private nextPop = 0; private nextThump = 0; private nextWhoosh = 0;
  private readonly ac: BaseAudioContext; private readonly out: AudioNode; private readonly hiss: AudioBuffer;
  private readonly hit: (name: string, level: number, rate: number) => void;

  constructor(ac: BaseAudioContext, out: AudioNode, bank: Map<string, AudioBuffer>, hiss: AudioBuffer, hit: (name: string, level: number, rate: number) => void) {
    this.ac = ac; this.out = out; this.hiss = hiss; this.hit = hit;
    const l = (name: string, into: AudioNode = out) => loop(ac, bank.get('car_' + name)!, into);
    this.motors = BANDS.map(b => l('motor' + b)); this.intake = l('intake'); this.whine = l('whine'); this.wind = l('wind'); this.horn = l('horn'); this.skid = l('skid');
    const colour = filter(ac, out, 'lowpass', 4000); this.roll = l('gravel', colour); this.rollColour = knob(colour.frequency, 4000);
    const made = (type: BiquadFilterType, hz: number, q: number): Knob => {
      const g = gain(ac, out, 0), s = ac.createBufferSource(); s.buffer = hiss; s.loop = true; s.connect(filter(ac, g, type, hz, q)); s.start(0, Math.random());
      return knob(g.gain, 0);
    };
    this.squeal = made('bandpass', 2100, 14); this.spray = made('highpass', 3800, .7); this.rush = made('bandpass', 750, .6);
  }

  update(dt: number, car: CarState, running: boolean): void {
    const t = this.ac.currentTime, speed = Math.abs(car.speed) / SPEED, alive = car.wrecked ? 0 : 1, tune = PITCH[car.spec], rpm = car.rpm;
    this.load = lerp(this.load, car.throttle, 1 - Math.exp(-dt * LOAD));
    this.shift = car.shifting ? 1 : Math.max(0, this.shift - dt * 8);
    const level = (BASE + this.load * PULL + (1 - this.load) * Math.min(1, speed) * RUMBLE) * (1 - this.shift * DIP) * alive;
    for (let i = 0; i < 4; i++) { const m = this.motors[i]!, b = blend(rpm, i); to(m.gain, mixed(b * level), t); if (b > 0) to(m.rate, pitched(rpm / BANDS[i]! * tune), t, .02); }
    to(this.intake.gain, mixed(this.load * INTAKE * (1 - this.shift) * alive), t); to(this.intake.rate, pitched(rpm / INTAKE_RPM * tune), t);
    to(this.whine.gain, mixed(speed * WHINE * alive), t); to(this.whine.rate, pitched(WHINE_PITCH + speed * WHINE_RISE), t);
    to(this.wind.gain, mixed(speed * speed * WIND), t, .1); to(this.wind.rate, pitched(WIND_PITCH + speed * WIND_RISE), t, .1);
    to(this.horn.gain, car.horn && alive ? HORN * GAIN : 0, t, .012);
    // ---- the four wheels
    let touching = 0, roll = 0, rate = 0, colour = 0, loose = 0, hard = 0, slip = 0, water = 0, press = 0;
    for (let i = 0; i < 4; i++) {
      const w = car.wheels[i]!; if (!w.contact) continue;
      const r = ROLL[w.surface]; touching++; roll += r[0]; rate += r[1]; colour += r[2]; press = Math.max(press, w.load); water = Math.max(water, w.water); slip = Math.max(slip, w.slip);
      if (w.surface === 'asphalt') hard++; else loose++;
    }
    const n = touching || 1, slide = clamp((slip - .12) / .6, 0, 1), soft = loose / n, moving = Math.min(1, speed * 6);
    to(this.roll.gain, mixed(Math.min(1, speed) * roll / n * 1.25) * (touching / 4), t, .05);
    if (touching) { to(this.roll.rate, pitched(rate / n + speed * .8), t, .05); to(this.rollColour, colour / n * (1 + speed), t, .08); }
    to(this.skid.gain, mixed(slide * lerp(SKID, SKID_SOFT, soft) * (1 + soft)) * Math.max(moving, slide * .5), t);
    to(this.skid.rate, pitched(lerp(SKID_PITCH, SOFT_PITCH, soft) + speed * SKID_RISE), t);
    // on a hard road sliding tyres squeal; on loose ground they throw stones
    to(this.squeal, hard >= 2 ? slide * .16 * Math.max(moving, slide * .4) : 0, t);
    to(this.spray, water > .03 ? 0 : soft * slide * .11, t, .05);          // slip covers wheelspin too
    to(this.rush, Math.min(1, water * 4) * Math.min(1, speed * 3) * .35, t, .06);
    // ---- single events read from the state
    if (press > 1.75 && this.press <= 1.75 && t > this.nextThump) { this.hit('car_thump', Math.min(.35, (press - 1.5) * .2), .9 + Math.random() * .25); this.nextThump = t + .16; }
    this.press = press;
    // overrun: off the throttle at high revs the exhaust crackles for a moment
    this.heat = car.throttle > .6 && rpm > car.redline * .6 ? 1.4 : this.heat - dt;
    if (alive && this.heat > 0 && car.throttle < .1 && rpm > car.redline * .45 && t > this.nextPop) {
      burst(this.ac, this.hiss, this.out, .05 + Math.random() * .16, 500 + Math.random() * 900, 250, .002, .03 + Math.random() * .03, 'bandpass', t, 1.4);
      this.nextPop = t + .04 + Math.random() * .16;
    }
    // stored slide energy being spent: a rising rush of air
    if (running && !car.drifting && car.boost < this.boost - .004 && t > this.nextWhoosh) { burst(this.ac, this.hiss, this.out, .22, 350, 3200, .18, .55, 'bandpass', t, 1.6); this.nextWhoosh = t + 1.5; }
    this.boost = car.boost;
  }
  silence(): void {
    const t = this.ac.currentTime;
    for (const l of [...this.motors, this.intake, this.whine, this.wind, this.horn, this.roll, this.skid]) to(l.gain, 0, t, .02);
    for (const k of [this.squeal, this.spray, this.rush]) to(k, 0, t, .02);
    this.load = this.heat = this.boost = this.press = 0;
  }
}

interface Voice { id: number; motors: Loop[]; out: Knob; pan: Knob; colour: Knob }
export class Rivals {
  private readonly voices: Voice[]; private readonly best = [-1, -1, -1]; private readonly far = [0, 0, 0];
  private readonly ac: BaseAudioContext;

  constructor(ac: BaseAudioContext, out: AudioNode, bank: Map<string, AudioBuffer>) {
    this.ac = ac;
    this.voices = [0, 1, 2].map(() => {
      const pan = ac.createStereoPanner(); pan.connect(out);
      const level = gain(ac, pan, 0), colour = filter(ac, level, 'lowpass', 6000);
      return { id: -1, motors: BANDS.map(b => loop(ac, bank.get('car_motor' + b)!, colour)), out: knob(level.gain, 0), pan: knob(pan.pan, 0), colour: knob(colour.frequency, 6000) };
    });
  }

  update(cars: CarState[], me: CarState): void {
    const t = this.ac.currentTime, best = this.best, far = this.far;
    for (let k = 0; k < 3; k++) { best[k] = -1; far[k] = RANGE; }
    // the three nearest, by insertion
    for (let i = 0; i < cars.length; i++) {
      const c = cars[i]!; if (c === me) continue;
      let d = Math.hypot(c.px - me.px, c.pz - me.pz), id = i;
      for (let k = 0; k < 3; k++) if (d < far[k]!) { const dk = far[k]!, ik = best[k]!; far[k] = d; best[k] = id; d = dk; id = ik; }
    }
    // a voice stays with its car; a freed voice takes a new one
    for (let j = 0; j < 3; j++) { const v = this.voices[j]!; if (v.id >= 0 && !best.includes(v.id)) { to(v.out, 0, t, .08); v.id = -1; } }
    const fx = -2 * (me.qx * me.qz + me.qw * me.qy), fz = -(1 - 2 * (me.qx * me.qx + me.qy * me.qy));
    for (let k = 0; k < 3; k++) {
      const id = best[k]!; if (id < 0) continue;
      let voice: Voice | undefined; for (let j = 0; j < 3; j++) if (this.voices[j]!.id === id) voice = this.voices[j];
      if (!voice) for (let j = 0; j < 3 && !voice; j++) if (this.voices[j]!.id < 0) { voice = this.voices[j]!; voice.id = id; }
      if (!voice) continue;
      const c = cars[id]!, dx = c.px - me.px, dz = c.pz - me.pz, d = Math.max(.5, Math.hypot(dx, dz));
      // Doppler from the speed at which the gap closes
      const closing = -((c.vx - me.vx) * dx + (c.vz - me.vz) * dz) / d, doppler = clamp(343 / (343 - closing), .85, 1.18), near = Math.max(0, 1 - d / RANGE);
      to(voice.out, c.wrecked ? 0 : RIVAL * near * near * (.6 + .4 * c.throttle), t, .06);
      to(voice.pan, clamp((dx * -fz + dz * fx) / d, -1, 1) * .85, t, .05);
      to(voice.colour, 900 + 9000 * near * near, t, .1);
      for (let i = 0; i < 4; i++) { const m = voice.motors[i]!, b = blend(c.rpm, i); to(m.gain, b, t, .04); if (b > 0) to(m.rate, pitched(c.rpm / BANDS[i]! * PITCH[c.spec] * (.97 + (c.id % 4) * .022)) * doppler, t, .03); }
    }
  }
  silence(): void { for (const v of this.voices) { to(v.out, 0, this.ac.currentTime, .02); v.id = -1; } }
}
