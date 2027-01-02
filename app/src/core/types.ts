/** Shared contracts. Every team reads this file; only the lead changes it.
 *  1 unit = 1 m, +X east, +Z south, Y up. A car at rest with identity rotation faces -Z. */

export type MapId = 'sarfaranga' | 'deosai';
export type Weather = 'clear' | 'rain' | 'snow';
export type Difficulty = 'easy' | 'medium' | 'hard';
export type Hour = 'morning' | 'noon' | 'evening';
export type CarId = 'jeep' | 'wagon' | 'pickup' | 'compact';
export type CameraMode = 'chase' | 'far' | 'bonnet' | 'cockpit';
export type Quality = 'low' | 'medium' | 'high';
/** What a tyre stands on. */
export type Surface = 'asphalt' | 'dirt' | 'sand' | 'gravel' | 'grass' | 'rock' | 'mud' | 'water';

export interface RaceOptions {
  map: MapId; weather: Weather; hour: Hour; car: CarId;
  rivals: number;            // 0..5, 0 = time trial
  difficulty: Difficulty; laps: number;  // 1..5
  seed?: number;
}

/** One frame of driver input. Arrow keys and WASD only steer, gas and brake. `drift` is Space (or pad B): together with a direction it starts a slide. */
export interface Controls { throttle: number; brake: number; steer: number /* -1 left .. 1 right */; drift: boolean; shift: -1 | 0 | 1; horn: boolean }

export interface WheelState {
  x: number; y: number; z: number;      // contact point in the world (or the hub's foot while in the air)
  drop: number;                         // metres the hub hangs below (+) or above (-) its rest height
  steer: number;                        // radians, + = left (rotation about +Y)
  spin: number;                         // accumulated rolling angle, radians
  load: number;                         // 0..~2.5, 1 = resting load
  slip: number;                         // 0 rolling .. 1 fully sliding or spinning
  contact: boolean; surface: Surface; water: number /* metres of water at the wheel */;
}

/** Everything a renderer, the HUD or the sound may read about a car. Written by sim/, read-only for everyone else. */
export interface CarState {
  id: number;                // 0 = the player
  spec: CarId; name: string; number: number; player: boolean;
  /** Smoothed for the frame being drawn by RaceSim.interpolate(). */
  px: number; py: number; pz: number; qx: number; qy: number; qz: number; qw: number;
  vx: number; vy: number; vz: number;
  speed: number;             // km/h, signed forwards
  throttle: number; brake: number; steer: number;
  rpm: number; redline: number; gear: number /* -1 R, 0 N, 1..5 */; shifting: boolean;
  drifting: boolean; driftAngle: number /* signed radians between heading and travel */; driftTime: number; driftScore: number;
  airborne: boolean; airTime: number;
  boost: number;             // 0..1 stored slide energy, spent on the exit of a drift
  wheels: [WheelState, WheelState, WheelState, WheelState];  // FL FR RL RR
  health: number;            // 0..100
  damage: [number, number, number, number];                  // front, rear, left, right 0..1
  wrecked: boolean; horn: boolean; finished: boolean;
  /** Race bookkeeping */
  s: number; lateral: number; lap: number; checkpoint: number; rank: number; progress: number;
}

export interface CarSpec {
  id: CarId; title: string; kind: string; blurb: string;
  power: number /* hp */; mass: number /* kg */; grip: number /* 90..110 */; top: number /* km/h */;
  /** Half extents of the body box, wheelbase and track used by physics AND by the models. Metres. */
  halfWidth: number; halfLength: number; height: number;
  axleFront: number /* -z distance */; axleRear: number; trackHalf: number; wheelRadius: number; ride: number /* hub rest height above ground = wheelRadius */;
}

export type Phase = 'grid' | 'countdown' | 'run' | 'finished' | 'wrecked';
export interface RaceState {
  phase: Phase; countdown: number /* 3..0 */; time: number;
  lap: number; laps: number; checkpoint: number; checkpoints: number; rank: number; cars: number;
  lapTime: number; bestLap: number; lastLap: number; splits: number[];
  penalty: number; wrongWay: boolean; offRoute: boolean; slowMotion: number /* 0..1 */;
}
export interface ResultRow { rank: number; name: string; player: boolean; car: CarId; time: number; estimated: boolean; bestLap: number; penalty: number; wrecked: boolean }

/** Things that happened since the last drainEvents(). `car` is an index into RaceSim.cars. */
export type SimEvent =
  | { type: 'count'; value: 3 | 2 | 1 | 0 }                // 0 = GO
  | { type: 'hit'; car: number; other: number /* -1 = scenery */; strength: number /* m/s */; x: number; y: number; z: number; nx: number; nz: number }
  | { type: 'land'; car: number; strength: number; air: number }
  | { type: 'splash'; car: number; strength: number }
  | { type: 'gear'; car: number; gear: number }
  | { type: 'checkpoint'; car: number; index: number; time: number; delta: number | null }
  | { type: 'lap'; car: number; lap: number; time: number; best: boolean }
  | { type: 'finish'; car: number; rank: number; time: number }
  | { type: 'rank'; from: number; to: number }
  | { type: 'drift'; score: number; grade: 'good' | 'great' | 'perfect'; time: number }
  | { type: 'note'; note: string /* left_3, crest, ford ... = audio file name */ }
  | { type: 'warning'; kind: 'wrong_way' | 'shortcut' | 'false_start' | 'edge' | 'missed'; }
  | { type: 'wreck'; car: number } | { type: 'reset'; car: number };

export interface Settings {
  quality: Quality; camera: CameraMode; master: number; music: number; voices: boolean; shake: boolean; manual: boolean; showFps: boolean;
}
export const clamp = (v: number, a: number, b: number): number => v < a ? a : v > b ? b : v;
export const lerp = (a: number, b: number, t: number): number => a + (b - a) * t;
export const smooth = (a: number, b: number, v: number): number => { const t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
/** Small seeded generator: the same seed gives the same race and the same scenery everywhere. */
export function random(seed: number): () => number {
  let a = seed >>> 0;
  return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
