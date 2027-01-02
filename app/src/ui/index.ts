import type {
  CarId,
  CarState,
  Hour,
  MapId,
  RaceOptions,
  RaceState,
  ResultRow,
  Settings,
  SimEvent,
  Weather,
} from '../core/types.ts';
export type Screen =
  | 'menu'
  | 'map'
  | 'hud'
  | 'pause'
  | 'settings'
  | 'controls'
  | 'results'
  | 'wrecked'
  | 'replay'
  | 'loading'
  | 'offline'
  | 'lowGpu'
  | 'webgl';
export interface UiHooks {
  start(options: RaceOptions): void;
  resume(): void;
  restart(): void;
  quit(): void;
  replay(): void;
  previewCar(id: CarId): void;
  previewStage(map: MapId, weather: Weather, hour: Hour): void;
  settingsChanged(settings: Settings): void;
  pause?(): void;
  camera?(): void;
  reset?(): void;
  seek?(time: number): void;
  sound?(name: 'move' | 'ok' | 'back' | 'start'): void;
}
export interface ResultInfo {
  drift?: number;
  startRank?: number;
  ghost?: boolean;
}
import { CAR_IDS, CARS } from '../sim/specs.ts';
import { bind, drive } from './input.ts';
import { loadOptions, record, saveOptions, saveSettings, selections } from './store.ts';
import { bindings, clock, escapeText, signed, t } from './text.ts';
import { icon } from './icons.ts';
import { route } from './route.ts';
import { Hud } from './hud.ts';
import './ui.css';
export class Ui {
  root: HTMLElement;
  settings: Settings;
  hooks: UiHooks;
  screen: Screen = 'loading';
  options = loadOptions();
  private previous: Screen = 'menu';
  private display?: Hud;
  private cursor = 0;
  private summary = '';
  private finish: Screen = 'results';
  private volume = 0.8;
  private ghost = false;
  private duration = 0;
  private time = 0;
  private boot = document.getElementById('boot') ?? this.makeBoot();
  private makeBoot() {
    const el = document.createElement('div');
    el.id = 'boot';
    el.innerHTML =
      '<b>' +
      t.title.toUpperCase() +
      ' ' +
      t.rally.toUpperCase() +
      '</b><div><span>' +
      t.loading +
      '</span><strong></strong></div><i><em></em></i>';
    document.body.append(el);
    return el;
  }
  constructor(root: HTMLElement, settings: Settings, hooks: UiHooks) {
    this.root = root;
    this.settings = settings;
    this.hooks = hooks;
    bind(root, (k) => this.key(k));
    root.onclick = (e) => {
      const el = e.target as HTMLElement,
        b = el.closest('button');
      if (!b?.dataset.action) return;
      this.cursor = this.buttons().indexOf(b);
      this.act(b.dataset.action, Number(el.closest<HTMLElement>('[data-dir]')?.dataset.dir || 0));
    };
    root.addEventListener('focusin', (e) => {
      const i = this.buttons().indexOf(e.target as HTMLButtonElement);
      if (i >= 0) {
        this.cursor = i;
        this.highlight();
      }
    });
    root.oninput = (e) => {
      if (e.target instanceof HTMLInputElement) this.hooks.seek?.(+e.target.value);
    };
  }
  private buttons() {
    return Array.from(this.root.querySelectorAll<HTMLButtonElement>('button[data-action]'));
  }
  private highlight() {
    this.buttons().forEach((b, i) => b.classList.toggle('active', i === this.cursor));
  }
  private key(k: string) {
    const s = this.screen,
      h = this.hooks;
    if (k === 'KeyM') {
      if (this.settings.master) this.volume = this.settings.master;
      this.settings.master = this.settings.master ? 0 : this.volume;
      this.changed();
      if (s === 'settings') this.draw();
      return;
    }
    if (s === 'loading') return;
    if (k === 'Backspace' && (s === 'hud' || s === 'pause')) return this.act('restart');
    if (s === 'hud') {
      if (k === 'KeyP' || k === 'Escape') this.act('pause');
      if (k === 'KeyR') h.reset?.();
      if (k === 'KeyC') h.camera?.();
      return;
    }
    if (s === 'replay' && (k === 'ArrowLeft' || k === 'ArrowRight'))
      return h.seek?.(Math.max(0, Math.min(this.duration, this.time + (k === 'ArrowLeft' ? -5 : 5))));
    if (k === 'Escape' || (k === 'KeyP' && s === 'pause')) return this.act('back');
    const a = this.buttons();
    if (!a.length) return;
    if (k === 'ArrowDown' || k === 'ArrowUp') {
      this.cursor = (this.cursor + a.length + (k === 'ArrowDown' ? 1 : -1)) % a.length;
      a[this.cursor].focus({ preventScroll: true });
      this.highlight();
      h.sound?.('move');
    }
    const id = a[this.cursor]?.dataset.action;
    if (!id) return;
    if (k === 'Enter' || k === 'Space') this.act(id);
    if ((k === 'ArrowRight' || k === 'ArrowLeft') && id in selections) this.act(id, k === 'ArrowRight' ? 1 : -1);
  }
  private changed() {
    saveSettings(this.settings);
    this.hooks.settingsChanged(this.settings);
  }
  private act(id: string, dir = 0) {
    const h = this.hooks,
      o = this.options,
      s = this.screen;
    h.sound?.(id === 'back' ? 'back' : id === 'start' ? 'start' : dir ? 'move' : 'ok');
    if (id === 'map' && !dir) {
      this.show(s === 'menu' ? 'map' : 'menu');
      return;
    }
    if (id in selections) {
      const list: unknown[] = selections[id as keyof typeof selections],
        obj = id in o ? o : this.settings;
      Reflect.set(obj, id, list[(list.indexOf(Reflect.get(obj, id)) + list.length + (dir || 1)) % list.length]);
      if (obj === o) {
        saveOptions(o);
        if (id === 'car') h.previewCar(o.car);
        if (['map', 'weather', 'hour'].includes(id)) h.previewStage(o.map, o.weather, o.hour);
      } else this.changed();
      this.draw();
      return;
    }
    switch (id) {
      case 'settings':
      case 'controls':
        this.previous = s;
        this.show(id);
        break;
      case 'start':
        this.show('loading');
        h.start({ ...o });
        break;
      case 'pause':
        this.show('pause');
        h.pause?.();
        break;
      case 'resume':
        this.show('hud');
        h.resume();
        break;
      case 'restart':
      case 'again':
        this.display = undefined;
        this.show('hud');
        h.restart();
        break;
      case 'quit':
        this.show('menu');
        h.quit();
        break;
      case 'replay':
        this.show('replay');
        h.replay();
        break;
      case 'retry':
        location.reload();
        break;
      case 'low':
        this.settings.quality = 'low';
        this.changed();
        this.show('menu');
        break;
      case 'select':
        this.show('menu');
        break;
      case 'back':
        if (s === 'pause') this.act('resume');
        else if (s === 'settings' || s === 'controls') this.show(this.previous);
        else if (s === 'map') this.show('menu');
        else if (s === 'replay') {
          h.seek?.(this.duration);
          this.show(this.finish);
        } else if (s === 'results' || s === 'wrecked') this.act('quit');
    }
  }
  show(screen: Screen) {
    this.screen = screen;
    this.cursor = 0;
    drive(screen === 'hud');
    this.root.inert = screen === 'loading';
    if (screen === 'loading' || screen === 'menu' || screen === 'results' || screen === 'wrecked')
      this.display = undefined;
    this.draw();
    if (['webgl', 'offline', 'lowGpu'].includes(screen)) this.ready();
  }
  private draw() {
    const s = this.screen,
      r = this.root,
      o = this.options,
      c = CARS[o.car],
      b = this.boot;
    r.className = s;
    const art = 'ui/' + o.map + '-' + o.weather + '.webp';
    if (s === 'loading') {
      const picture = new Image();
      picture.src = art;
      picture
        .decode()
        .then(() => {
          if (this.screen === 'loading' && art === 'ui/' + o.map + '-' + o.weather + '.webp')
            b.style.backgroundImage = 'linear-gradient(transparent 45%,#121717ed),url(' + art + ')';
        })
        .catch(() => {});
      b.style.opacity = '1';
      b.querySelector('b')!.textContent = o.map.toUpperCase();
      this.loading(0, 0, t.loading);
      return;
    }
    if (s === 'hud') {
      if (!this.display) {
        const box = document.createElement('div');
        this.display = new Hud(box, o.map);
      }
      r.replaceChildren(this.display.root);
      return;
    }
    const button = (id: string, img = '', cls = '') =>
      `<button class="${cls}" data-action="${id}">${img ? icon(img) : ''}${t[id]}</button>`;
    const row = (k: string) => {
      const v = Reflect.get(k in o ? o : this.settings, k);
      const name =
        k === 'manual'
          ? v
            ? t.manual
            : t.auto
          : typeof v === 'boolean'
            ? v
              ? t.on
              : t.off
            : k === 'car'
              ? c.title
              : k === 'master' || k === 'music'
                ? Math.round(v * 100) + '%'
                : k === 'rivals' && !v
                  ? t.trial
                  : v;
      return `<button class="row" data-action="${k}">${k in o ? icon(k) : ''}${t[k]}<span data-dir="-1">${icon('left')}</span><b>${name}</b><span data-dir="1">${icon('right')}</span></button>`;
    };
    const rows = (keys: string) => keys.split(' ').map(row).join('');
    const back = button('back', 'back'),
      title = '<h1>' + t[s] + '</h1>';
    let content = '';
    if (s === 'menu') {
      const best = record(o);
      content = `<div class="brand"><small>${t.region}</small><h1>${t.title}<br><i>${t.rally}</i></h1></div>
 <main>${button(o.rivals ? 'start' : 'trial', 'laps', 'primary').replace('action="trial"', 'action="start"')}${rows('map car weather hour rivals difficulty laps')}
 <footer>${button('settings', 'settings')}${button('controls', 'controls')}</footer></main>
 <aside><small>${icon('record')} ${t.record} &nbsp; ${best ? clock(best) : t.empty}</small>
 <h2>${c.title} <i style="background-position:${(CAR_IDS.indexOf(o.car) * 100) / 3}% center"></i></h2>
 ${c.power} ${t.hp}　/　${c.mass} ${t.mass}　/　${c.top} ${t.speed}
 ${o.rivals ? '' : '<p>' + (this.ghost ? t.ghostReady : t.ghostNone) + '</p>'}</aside><div class="guide">${t.guide}</div>`;
    } else if (s === 'map') {
      content = `<div class="poster" style="background-image:url(${art})"></div><section>${title}${row('map')}<article></article><footer>${button('select', 'laps', 'primary')}${back}</footer></section>`;
      route(o.map)
        .then((m) => {
          const a = r.querySelector('article');
          if (a && m.file.id === o.map) a.innerHTML = m.svg();
        })
        .catch(() => {
          const a = r.querySelector('article');
          if (a) a.textContent = t.offline;
        });
    } else if (s === 'pause')
      content =
        '<section>' +
        title +
        button('resume', 'play', 'primary') +
        button('restart', 'reset') +
        button('settings', 'settings') +
        button('controls', 'controls') +
        button('quit', 'back') +
        '</section>';
    else if (s === 'settings')
      content =
        '<section>' + title + rows('quality master music voices shake manual camera showFps') + back + '</section>';
    else if (s === 'controls')
      content =
        '<section>' +
        title +
        '<table><tr><th></th><th>' +
        t.keys +
        '</th><th>' +
        t.pad +
        '</th></tr>' +
        bindings.map(([k, a, p]) => '<tr><td>' + t[k] + '</td><td>' + a + '</td><td>' + p + '</td></tr>').join('') +
        '</table><p>' +
        t.touch +
        '</p><p><a href="credits.html" target="_blank" rel="noopener">' + t.credits + '</a></p>' +
        back +
        '</section>';
    else if (s === 'results' || s === 'wrecked')
      content =
        '<section>' +
        title +
        this.summary +
        '<footer>' +
        button('again', 'reset', 'primary') +
        button('replay', 'play') +
        button('quit', 'back') +
        '</footer></section>';
    else if (s === 'replay')
      content =
        '<footer>' +
        button('back', 'back').replace(t.back, t.exit) +
        '<input aria-label="' +
        t.replay +
        '" type="range" min="0" step=".01"><b></b></footer>';
    else
      content =
        '<section>' +
        title +
        '<p>' +
        t[s + 'Info'] +
        '</p>' +
        button(s === 'lowGpu' ? 'low' : 'retry', 'reset', 'primary') +
        '</section>';
    r.innerHTML = content;
    this.highlight();
  }
  loading(done: number, totalMB: number, label: string) {
    const b = this.boot;
    b.querySelector('span')!.textContent = label;
    b.querySelector('strong')!.textContent = totalMB ? done.toFixed(1) + ' / ' + totalMB.toFixed(1) + ' ' + t.mb : '';
    b.querySelector('em')!.style.transform = 'scaleX(' + Math.min(1, done / (totalMB || 1)) + ')';
  }
  ready() {
    this.boot.style.opacity = '0';
  }
  setGhost(v: boolean) {
    this.ghost = v;
    if (this.screen === 'menu') this.draw();
  }
  hud(car: CarState, race: RaceState, cars: CarState[], dt: number) {
    if (this.screen === 'hud') this.display?.update(car, race, cars, dt, this.settings.showFps);
  }
  event(e: SimEvent, _cars: CarState[]) {
    this.display?.event(e);
  }
  results(rows: ResultRow[], race: RaceState, info: ResultInfo = {}) {
    const player = rows.find((q) => q.player),
      rank = player?.rank || race.rank;
    this.finish = race.phase === 'wrecked' || player?.wrecked ? 'wrecked' : 'results';
    if (race.bestLap) record(this.options, race.bestLap);
    this.ghost = info.ghost ?? this.ghost;
    this.summary = `${rank <= 3 && this.finish === 'results' ? '<img alt="" class="medal m' + rank + '" src="ui/medal.webp">' : ''}
 <p>${t.record}　${race.bestLap ? clock(race.bestLap) : '—'}　　 ${t.places}　${signed((info.startRank ?? Math.min(4, race.cars)) - rank)}　　 ${t.drift}　${Math.round(info.drift || 0)}</p>
 <table><tr>${['#', t.driver, t.car, t.record, t.penalty, t.time].map((k) => '<th>' + k + '</th>').join('')}</tr>
 ${rows.map((q) => `<tr class="${q.player ? 'player' : ''}"><td>${q.rank}</td><td>${escapeText(q.name)}</td><td>${CARS[q.car].title}</td><td>${q.bestLap ? clock(q.bestLap) : '—'}</td><td>${signed(q.penalty)}</td><td>${q.wrecked ? t.dnf : (q.estimated ? '~' : '') + clock(q.time)}</td></tr>`).join('')}</table><small>${rows.some((q) => q.estimated) ? t.estimated : ''}</small>`;
    this.show(this.finish);
  }
  replayTime(time: number, duration: number) {
    this.time = time;
    this.duration = duration;
    const input = this.root.querySelector('input');
    if (input) {
      input.max = String(duration);
      input.value = String(time);
      this.root.querySelector('b')!.textContent = clock(time) + ' / ' + clock(duration);
    }
  }
}
