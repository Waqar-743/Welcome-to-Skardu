import { Ui, type Screen } from './index.ts';
import type { Context } from '../core/context.ts';
import type { CarState, RaceState, ResultRow } from '../core/types.ts';
import { route } from './route.ts';
import { loadOptions, loadSettings } from './store.ts';
import { CAR_IDS } from '../sim/specs.ts';
import { t } from './text.ts';
export async function run(ctx?: Context) {
  const query = new URLSearchParams(location.search),
    o = loadOptions(),
    m = await route(o.map);
  const ui: Ui = new Ui(document.getElementById('ui')!, ctx?.settings ?? loadSettings(), {
    start() {
      ui.show('hud');
      ui.ready();
    },
    resume() {},
    restart() {},
    quit() {},
    replay() {
      ui.replayTime(7, 60);
    },
    previewCar() {},
    previewStage() {},
    settingsChanged() {},
    seek(v) {
      ui.replayTime(v, 60);
    },
  });
  const race = {
    time: 93.52,
    phase: 'run',
    rank: 2,
    cars: 6,
    lap: 2,
    laps: 3,
    bestLap: 81.23,
    penalty: 2,
  } as RaceState;
  const cars = Array.from({ length: 6 }, (_, i) => {
    const j = [330, 334, 92, 210, 420, 540][i];
    return {
      px: m.file.x[j],
      pz: m.file.z[j],
      qx: 0,
      qy: 0,
      qw: 1,
      qz: 0,
      speed: 128,
      gear: 4,
      drifting: true,
      driftScore: 872,
      driftAngle: 0.56,
      redline: 7000,
      rpm: 5650,
      health: 83,
      damage: [0.7, 0, 0.3, 0],
      boost: 0.6,
    } as CarState;
  });
  const rows: ResultRow[] = ['Ali', 'WAQAR AHMED', 'Hassan', 'Saad', 'Zain', 'Aman'].map((name, i) => ({
    name,
    rank: i + 1,
    player: i === 1,
    car: CAR_IDS[i % 4],
    bestLap: 80.23 + i,
    time: 243.7 + i * 4,
    estimated: i > 1,
    penalty: i === 1 ? 2 : 0,
    wrecked: false,
  }));
  const update = (dt: number) => ui.hud(cars[0], race, cars, ctx ? 0 : dt);
  function show(s: string) {
    ui.ready();
    if (s === 'boot') {
      const b = document.getElementById('boot')!;
      b.style.backgroundImage = '';
      b.style.opacity = '1';
      b.querySelector('b')!.textContent = (t.title + ' ' + t.rally).toUpperCase();
      ui.loading(0, 0, t.loading);
      return;
    }
    if (s === 'hud' || s === 'warning' || s === 'countdown') ui.show('menu');
    if (s === 'results' || s === 'wrecked') {
      race.phase = s === 'wrecked' ? 'wrecked' : 'finished';
      ui.results(rows, race, { drift: 1234, startRank: 5 });
      return;
    }
    if (s === 'countdown' || s === 'warning') ui.show('hud');
    else ui.show(s as Screen);
    if (s === 'loading') ui.loading(7.3, 11, t.loading);
    if (s === 'replay') ui.replayTime(74, 165);
    ui.event({ type: 'note', note: 'left_3' }, cars);
    ui.event({ type: 'checkpoint', car: 0, index: 1, time: 23, delta: -0.42 }, cars);
    if (s === 'countdown') ui.event({ type: 'count', value: 3 }, cars);
    if (s === 'warning') ui.event({ type: 'warning', kind: 'wrong_way' }, cars);
    update(0.016);
  }
  show(query.get('screen') || 'menu');
  return { update, show };
}
