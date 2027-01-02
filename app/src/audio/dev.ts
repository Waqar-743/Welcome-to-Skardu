/** Sandbox and test: ?dev=audio renders a scripted 20 s drive through the real Sound class into an OfflineAudioContext,
 *  measures peak, loudness and clicks, draws the waveform and spectrum on the page and keeps a WAV in window.rally.wav. */
import type { Context } from '../core/context.ts';
import type { CarState, RaceState, SimEvent, Surface } from '../core/types.ts';
import { Sound } from './index.ts';

const SECONDS = 20, RATE = 48000, STEP = 1 / 30;

export async function run(ctx: Context): Promise<undefined> {
  Object.assign(window.rally, { audio: render(ctx) });
  return undefined;
}

function fakeCar(id: number): CarState {
  const wheel = () => ({ x: 0, y: 0, z: 0, drop: 0, steer: 0, spin: 0, load: 1, slip: 0, contact: true, surface: 'dirt' as Surface, water: 0 });
  return { id, spec: id ? 'pickup' : 'jeep', player: !id, px: 0, py: 0, pz: 0, qx: 0, qy: 0, qz: 0, qw: 1, vx: 0, vy: 0, vz: 0, speed: 0, rpm: 900, redline: 5600, gear: 1, shifting: false, throttle: 0, brake: 0, steer: 0, drifting: false, boost: 0, horn: false, wrecked: false, wheels: [wheel(), wheel(), wheel(), wheel()] } as unknown as CarState;
}

async function render(ctx: Context): Promise<unknown> {
  const ac = new OfflineAudioContext(2, SECONDS * RATE, RATE), sound = new Sound({ ...ctx.settings, master: .8, music: .5, voices: true }, ac);
  const loading = performance.now(); await sound.load(ctx); const loadMs = Math.round(performance.now() - loading);
  sound.music(true);
  const me = fakeCar(0), rival = fakeCar(1), cars = [me, rival], race = { phase: 'grid' } as RaceState, t = ctx.ground.track;
  const events: [number, SimEvent][] = [
    [1, { type: 'count', value: 3 }], [2, { type: 'count', value: 2 }], [3, { type: 'count', value: 1 }], [4, { type: 'count', value: 0 }],
    [6, { type: 'gear', car: 0, gear: 2 }], [7.6, { type: 'gear', car: 0, gear: 3 }],
    [8.6, { type: 'note', note: 'left_3' }], [8.7, { type: 'note', note: 'crest' }], [8.8, { type: 'note', note: 'right_5' }],
    [11.4, { type: 'drift', score: 900, grade: 'perfect', time: 1.4 }], [12.3, { type: 'land', car: 0, strength: 6, air: .8 }], [13.2, { type: 'splash', car: 0, strength: 7 }],
    [14.2, { type: 'checkpoint', car: 0, index: 1, time: 14, delta: -1.2 }], [15.2, { type: 'hit', car: 0, other: -1, strength: 11, x: 0, y: 0, z: 0, nx: 1, nz: 0 }],
    [17, { type: 'warning', kind: 'wrong_way' }],
  ];
  let s = -6, sent = 0;
  const step = (now: number): void => {
    const speed = now < 4 ? 0 : now < 9.5 ? (now - 4) * 20 : now < 16.6 ? 110 : Math.max(20, 110 - (now - 16.6) * 40);
    s += speed / 3.6 * STEP; const p = t.at(t.wrap(s)), yaw = Math.atan2(-p.dx, -p.dz);
    me.px = p.x; me.pz = p.z; me.qy = Math.sin(yaw / 2); me.qw = Math.cos(yaw / 2); me.vx = p.dx * speed / 3.6; me.vz = p.dz * speed / 3.6; me.speed = speed;
    me.throttle = now < 1 ? 0 : now < 4 ? (now % 1 < .5 ? .7 : 0) : now < 16.6 ? 1 : 0;
    const geared = now < 4 ? 900 + me.throttle * 2600 : now < 6 ? 1800 + (now - 4) * 1700 : now < 7.6 ? 3000 + (now - 6) * 1500 : now < 16.6 ? 3300 + Math.min(1, (now - 7.6) / 4) * 1900 : Math.max(1100, 5200 - (now - 16.6) * 1500);
    me.rpm = geared; me.shifting = (now >= 6 && now < 6.2) || (now >= 7.6 && now < 7.8);
    const sliding = now > 10 && now < 11.4; me.drifting = sliding; me.boost = sliding ? (now - 10) / 1.4 : now < 12.3 && now >= 11.4 ? Math.max(0, 1 - (now - 11.4) * 1.2) : 0;
    me.horn = now > 16 && now < 16.45;
    for (const w of me.wheels) { w.surface = now > 13 && now < 13.9 ? 'water' : now > 9.5 ? 'gravel' : 'dirt'; w.water = w.surface === 'water' ? .2 : 0; w.slip = sliding ? .85 : 0; w.contact = !(now > 11.8 && now < 12.3); w.load = now >= 12.3 && now < 12.45 ? 2.2 : 1; }
    // a rival comes from behind on the left, passes and pulls away
    const gap = -30 + (now - 6) * 8, q = t.at(t.wrap(s + gap), -3); rival.px = q.x; rival.pz = q.z; rival.vx = q.dx * (speed / 3.6 + 8); rival.vz = q.dz * (speed / 3.6 + 8); rival.rpm = 4200; rival.throttle = .8;
    race.phase = now < 1 ? 'grid' : now < 4 ? 'countdown' : 'run';
    while (sent < events.length && events[sent]![0] <= now) sound.event(events[sent++]![1]);
    sound.update(STEP, cars, race, now > 17.6 && now < 18.8 ? 'cockpit' : 'chase');
    if (now >= 19.4 && now < 19.4 + STEP) sound.pause(true);
  };
  step(0);
  for (let i = 1; i < SECONDS / STEP; i++) { const at = i * STEP; void ac.suspend(at).then(() => { step(at); void ac.resume(); }); }
  const started = performance.now(), out = await ac.startRendering(), renderMs = Math.round(performance.now() - started);
  return report(out, sound, { loadMs, renderMs });
}

function report(out: AudioBuffer, sound: Sound, extra: Record<string, number>): unknown {
  const channels = [out.getChannelData(0), out.getChannelData(1)], n = out.length;
  let peak = 0, sum = 0, clipped = 0; const clicks: number[] = [], seconds: number[] = [];
  for (let s = 0; s < SECONDS; s++) {
    let part = 0;
    for (const d of channels) for (let i = s * RATE; i < (s + 1) * RATE; i++) { const a = Math.abs(d[i]!); if (a > peak) peak = a; if (a >= .999) clipped++; part += d[i]! * d[i]!; }
    sum += part; seconds.push(+(10 * Math.log10(part / (RATE * 2) + 1e-12)).toFixed(1));
  }
  // a click: a jump far above what the surrounding 20 ms do
  for (const d of channels) {
    for (let from = 0; from + 960 < n; from += 960) {
      let energy = 0, worst = 0, where = 0;
      for (let i = Math.max(2, from); i < from + 960; i++) { const j = Math.abs(d[i]! - 2 * d[i - 1]! + d[i - 2]!); energy += j * j; if (j > worst) { worst = j; where = i; } }
      const typical = Math.sqrt(Math.max(0, energy - worst * worst) / 959);
      if (worst > .12 && worst > 14 * typical) clicks.push(+(where / RATE).toFixed(3));
    }
  }
  const tail = channels[0]!.subarray(Math.floor(19.6 * RATE)); let quiet = 0; for (const v of tail) quiet = Math.max(quiet, Math.abs(v));
  const said = sound.speech?.said ?? [], overlaps = said.filter((x, i) => i > 0 && x.at < said[i - 1]!.until - .001).length;
  draw(channels[0]!, channels[1]!);
  // 16 bit stereo WAV as base64, for listening
  const pcm = new DataView(new ArrayBuffer(44 + n * 4)), text = (o: number, v: string) => { for (let i = 0; i < v.length; i++) pcm.setUint8(o + i, v.charCodeAt(i)); };
  text(0, 'RIFF'); pcm.setUint32(4, 36 + n * 4, true); text(8, 'WAVEfmt '); pcm.setUint32(16, 16, true); pcm.setUint16(20, 1, true); pcm.setUint16(22, 2, true); pcm.setUint32(24, RATE, true); pcm.setUint32(28, RATE * 4, true); pcm.setUint16(32, 4, true); pcm.setUint16(34, 16, true); text(36, 'data'); pcm.setUint32(40, n * 4, true);
  for (let i = 0; i < n; i++) for (let c = 0; c < 2; c++) pcm.setInt16(44 + i * 4 + c * 2, Math.max(-1, Math.min(1, channels[c]![i]!)) * 32767, true);
  let binary = ''; const bytes = new Uint8Array(pcm.buffer); for (let i = 0; i < bytes.length; i += 32768) binary += String.fromCharCode(...bytes.subarray(i, i + 32768));
  Object.assign(window.rally, { wav: btoa(binary) });
  return { peakDb: +(20 * Math.log10(peak)).toFixed(2), rmsDb: +(10 * Math.log10(sum / (n * 2))).toFixed(2), clippedSamples: clipped, clicks: clicks.length, clickTimes: clicks.slice(0, 20), secondsDb: seconds, peakAfterPause: +quiet.toFixed(5), said: said.map(x => `${x.name}@${x.at.toFixed(2)}`), overlaps, ...extra };
}

/** Waveform above, spectrum below, over the whole page. */
function draw(left: Float32Array, right: Float32Array): void {
  const W = 1366, H = 768, canvas = document.createElement('canvas'); canvas.width = W; canvas.height = H; canvas.style.cssText = 'position:fixed;inset:0;width:100%;height:100%;z-index:9';
  const g = canvas.getContext('2d')!; g.fillStyle = '#101014'; g.fillRect(0, 0, W, H);
  const per = Math.floor(left.length / W), SIZE = 1024, image = g.createImageData(W, 500);
  g.fillStyle = '#7fd0ff';
  for (let x = 0; x < W; x++) { let lo = 0, hi = 0; for (let i = x * per; i < (x + 1) * per; i++) { const v = (left[i]! + right[i]!) / 2; if (v < lo) lo = v; if (v > hi) hi = v; } g.fillRect(x, 120 - hi * 118, 1, Math.max(1, (hi - lo) * 118)); }
  const re = new Float32Array(SIZE), im = new Float32Array(SIZE);
  for (let x = 0; x < W; x++) {
    const from = Math.min(left.length - SIZE, x * per);
    for (let i = 0; i < SIZE; i++) { re[i] = (left[from + i]! + right[from + i]!) / 2 * (.5 - .5 * Math.cos(2 * Math.PI * i / SIZE)); im[i] = 0; }
    fft(re, im);
    for (let y = 0; y < 500; y++) {
      // 40 Hz .. 16 kHz, logarithmic
      const bin = Math.min(SIZE / 2 - 1, Math.round(40 * 400 ** (1 - y / 500) / RATE * SIZE)), db = 20 * Math.log10(Math.hypot(re[bin]!, im[bin]!) / (SIZE / 4) + 1e-7), v = Math.max(0, Math.min(1, (db + 90) / 70)), o = (y * W + x) * 4;
      image.data[o] = 255 * Math.min(1, v * 1.8); image.data[o + 1] = 255 * v * v; image.data[o + 2] = 90 * (1 - v) * (v > .02 ? 1 : 0) + 255 * v ** 5; image.data[o + 3] = 255;
    }
  }
  g.putImageData(image, 0, 250);
  g.fillStyle = '#fff'; g.font = '14px monospace'; for (let s = 0; s <= SECONDS; s += 2) g.fillText(s + ' s', s / SECONDS * (W - 30), 246);
  for (const hz of [100, 500, 2000, 8000]) g.fillText(hz + ' Hz', 4, 250 + 500 * (1 - Math.log(hz / 40) / Math.log(400)));
  document.body.appendChild(canvas);
}
function fft(re: Float32Array, im: Float32Array): void {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) { let bit = n >> 1; for (; j & bit; bit >>= 1) j ^= bit; j ^= bit; if (i < j) { const a = re[i]!; re[i] = re[j]!; re[j] = a; const b = im[i]!; im[i] = im[j]!; im[j] = b; } }
  for (let len = 2; len <= n; len <<= 1) {
    const a = -2 * Math.PI / len;
    for (let i = 0; i < n; i += len) for (let k = 0; k < len / 2; k++) {
      const c = Math.cos(a * k), s = Math.sin(a * k), p = i + k, q = p + len / 2, x = re[q]! * c - im[q]! * s, y = re[q]! * s + im[q]! * c;
      re[q] = re[p]! - x; im[q] = im[p]! - y; re[p] = re[p]! + x; im[p] = im[p]! + y;
    }
  }
}
