import type { Settings, RaceOptions } from '../core/types.ts';
import { CAR_IDS } from '../sim/specs.ts';
const key = 'sarfaranga2';
function read(): Record<string, unknown> {
  try {
    const v = JSON.parse(localStorage.getItem(key) || '{}');
    if (v && typeof v === 'object') return v;
  } catch {}
  return {};
}
function write(patch: object) {
  try {
    localStorage.setItem(key, JSON.stringify({ ...read(), ...patch }));
  } catch {}
}
export const selections = {
  map: ['sarfaranga', 'deosai'],
  car: CAR_IDS,
  hour: ['morning', 'noon', 'evening'],
  weather: ['clear', 'rain', 'snow'],
  rivals: [0, 1, 2, 3, 4, 5],
  laps: [1, 2, 3, 4, 5],
  difficulty: ['easy', 'medium', 'hard'],
  quality: ['low', 'medium', 'high'],
  camera: ['chase', 'far', 'bonnet', 'cockpit'],
  master: Array.from({ length: 11 }, (_, i) => i / 10),
  music: Array.from({ length: 11 }, (_, i) => i / 10),
  voices: [true, false],
  shake: [true, false],
  manual: [true, false],
  showFps: [true, false],
};
function valid<T extends object>(fallback: T, raw: unknown): T {
  if (raw && typeof raw === 'object')
    for (const k of Object.keys(fallback)) {
      const v = Reflect.get(raw, k);
      if ((selections[k as keyof typeof selections] as unknown[]).includes(v)) Reflect.set(fallback, k, v);
    }
  return fallback;
}
export function loadSettings(): Settings {
  return valid<Settings>(
    {
      quality: 'medium',
      camera: 'chase',
      master: 0.8,
      music: 0.4,
      voices: true,
      shake: true,
      manual: false,
      showFps: false,
    },
    read().settings,
  );
}
/** False on the first visit: the game then picks the quality that suits the graphics chip. */
export const hasSettings = (): boolean => !!read().settings;
export function loadOptions(): RaceOptions {
  return valid<RaceOptions>(
    { map: 'sarfaranga', car: 'jeep', hour: 'evening', weather: 'clear', rivals: 5, laps: 2, difficulty: 'medium' },
    read().options,
  );
}
export function saveSettings(settings: Settings) {
  write({ settings });
}
export function saveOptions(options: RaceOptions) {
  write({ options });
}
export function record(o: RaceOptions, time = 0) {
  const k = [o.map, o.weather, o.car].join('-'),
    v = read()[k];
  const old = typeof v === 'number' && v > 0 ? v : 0;
  if (Number.isFinite(time) && time > 0 && (!old || time < old)) {
    write({ [k]: time });
    return time;
  }
  return old;
}
