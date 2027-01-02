/** Small WebAudio helpers: parameters that are only touched when they change, loops, one-shots and made sounds. */

/** A parameter with the last value asked for, so that a steady value costs nothing per frame. */
export interface Knob { p: AudioParam; v: number }
export const knob = (p: AudioParam, v: number): Knob => { p.value = v; return { p, v }; };
/** Glides towards v; `tau` seconds. Never jumps, so it cannot click. */
export function to(k: Knob, v: number, t: number, tau = .03): void {
  if (Math.abs(v - k.v) <= .004 * Math.abs(k.v) + 1e-4) return;
  k.v = v; k.p.setTargetAtTime(v, t, tau);
}
export function gain(ac: BaseAudioContext, out: AudioNode, value: number): GainNode { const g = ac.createGain(); g.gain.value = value; g.connect(out); return g; }
export function filter(ac: BaseAudioContext, out: AudioNode, type: BiquadFilterType, hz: number, q = .7): BiquadFilterNode {
  const f = ac.createBiquadFilter(); f.type = type; f.frequency.value = hz; f.Q.value = q; f.connect(out); return f;
}
/** A loop that runs all the time, silent until asked. Files are padded with PAD s of their own wrapped ends (tools/trackside/audio.py). */
export const PAD = .1;
export interface Loop { gain: Knob; rate: Knob }
export function loop(ac: BaseAudioContext, buffer: AudioBuffer, out: AudioNode, pad = PAD): Loop {
  const src = ac.createBufferSource(), g = gain(ac, out, 0);
  src.buffer = buffer; src.loop = true; src.loopStart = pad; src.loopEnd = buffer.duration - pad; src.connect(g);
  src.start(0, pad + Math.random() * Math.max(0, buffer.duration - 2 * pad));
  return { gain: knob(g.gain, 0), rate: knob(src.playbackRate, 1) };
}
/** Plays a recording once with a 3 ms fade in. */
export function shot(ac: BaseAudioContext, buffer: AudioBuffer | undefined, out: AudioNode, level: number, rate = 1, when = ac.currentTime): void {
  if (!buffer || level <= .001) return;
  const src = ac.createBufferSource(), g = gain(ac, out, 0);
  src.buffer = buffer; src.playbackRate.value = rate; src.connect(g); g.gain.setValueAtTime(0, when); g.gain.linearRampToValueAtTime(level, when + .003);
  src.onended = () => g.disconnect(); src.start(when);
}
/** Two seconds of noise, the raw material of spray, squeal, splash and whoosh. */
export function noise(ac: BaseAudioContext): AudioBuffer {
  const b = ac.createBuffer(1, ac.sampleRate * 2, ac.sampleRate), d = b.getChannelData(0);
  for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  return b;
}
/** Drops drumming on a thin roof: short decaying ticks at random. */
export function patter(ac: BaseAudioContext): AudioBuffer {
  const sr = ac.sampleRate, b = ac.createBuffer(1, sr * 2, sr), d = b.getChannelData(0);
  for (let n = 0; n < 520; n++) {
    const at = Math.floor(Math.random() * d.length), f = (900 + Math.random() * 2600) * 2 * Math.PI / sr, a = .08 + Math.random() ** 3 * .6;
    for (let i = 0; i < sr * .012; i++) d[(at + i) % d.length]! += Math.sin(i * f) * Math.exp(-i / (sr * .0022)) * a;
  }
  return b;
}
/** A burst of filtered noise whose colour slides from f0 to f1. */
export function burst(ac: BaseAudioContext, src: AudioBuffer, out: AudioNode, level: number, f0: number, f1: number, attack: number, decay: number, type: BiquadFilterType = 'bandpass', when = ac.currentTime, q = .9): void {
  if (level <= .001) return;
  const s = ac.createBufferSource(), g = gain(ac, out, 0), f = filter(ac, g, type, f0, q);
  s.buffer = src; s.connect(f); f.frequency.setValueAtTime(f0, when); f.frequency.exponentialRampToValueAtTime(f1, when + attack + decay);
  g.gain.setValueAtTime(0, when); g.gain.linearRampToValueAtTime(level, when + attack); g.gain.setTargetAtTime(0, when + attack, decay / 4);
  s.onended = () => g.disconnect(); s.start(when, Math.random() * Math.max(0, src.duration - attack - decay * 1.4)); s.stop(when + attack + decay * 1.3);
}
/** A soft struck note. */
export function tone(ac: BaseAudioContext, out: AudioNode, hz: number, level: number, decay: number, when = ac.currentTime, type: OscillatorType = 'sine', slide = 1): void {
  const o = ac.createOscillator(), g = gain(ac, out, 0);
  o.type = type; o.frequency.setValueAtTime(hz, when); if (slide !== 1) o.frequency.exponentialRampToValueAtTime(hz * slide, when + decay); o.connect(g);
  g.gain.setValueAtTime(0, when); g.gain.linearRampToValueAtTime(level, when + .006); g.gain.setTargetAtTime(0, when + .006, decay / 4);
  o.onended = () => g.disconnect(); o.start(when); o.stop(when + decay * 1.4);
}
