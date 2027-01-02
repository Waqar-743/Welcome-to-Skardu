import type { CarState, RaceState, SimEvent, MapId } from '../core/types.ts';
import { clock, signed, t } from './text.ts';
import { icon } from './icons.ts';
import { route, type Route } from './route.ts';

const messageSeconds = 3; // co-driver sign lifetime
export class Hud {
  root: HTMLElement;
  nodes: Record<string, HTMLElement> = {};
  map?: Route;
  mapCtx: CanvasRenderingContext2D;
  elapsed = 0;
  until: Record<string, number> = {};
  flash = 0;
  frames = 0;
  frameTime = 0;
  constructor(root: HTMLElement, id: MapId) {
    this.root = root;
    root.innerHTML = `<div class="damage"></div><div class="position"><small>${t.rank}</small><b id="rank"></b><span id="lap"></span></div>
 <div class="timing"><b id="time"></b><span id="split"></span><span id="penalty"></span><span id="fps"></span></div>
 <div id="note"></div><div id="warning"></div><div id="count"></div><div id="near"></div>
 <div class="mini"><canvas width="200" height="200"></canvas><canvas width="200" height="200"></canvas></div>
 <div class="dash"><svg viewBox="0 0 200 160"><path d="M22 140A88 88 0 1 1 178 140" stroke="#fff4"/><path id="rpm" pathLength="100" d="M22 140A88 88 0 1 1 178 140" stroke="#ffbd37"/></svg>
 <strong id="speed"></strong><div>${t.speed} <b id="gear"></b></div><i><em id="boost"></em></i><small>${t.boost}</small></div>
 <div class="health"><svg viewBox="0 0 40 72"><rect x="7" y="5" width="26" height="62" rx="8" fill="#121918"/><path d="M10 17h20l-3 10H13Zm3 29h14l3 10H10Z" fill="#fff8"/><path id="d0" d="M10 4h20"/><path id="d1" d="M10 68h20"/><path id="d2" d="M5 14v44"/><path id="d3" d="M35 14v44"/></svg><span id="health"></span></div>
 <div class="slide"><b id="drift"></b><i><em id="angle"></em></i></div>
 <div class="touch"><button data-key="ArrowLeft" aria-label="${t.left}">${icon('left')}</button><button data-key="ArrowRight" aria-label="${t.right}">${icon('right')}</button><button data-key="ArrowDown">${t.brake}</button><button data-key="Space">${t.drift}</button><button data-action="pause" aria-label="${t.pause}">${icon('pause')}</button><button data-key="KeyR" aria-label="${t.reset}">${icon('reset')}</button></div>`;
    for (const e of root.querySelectorAll<HTMLElement>('[id]')) this.nodes[e.id] = e;
    const canvases = root.querySelectorAll('canvas');
    this.mapCtx = canvases[1].getContext('2d')!;
    route(id)
      .then((m) => {
        this.map = m;
        const ctx = canvases[0].getContext('2d')!,
          line = new Path2D(m.line);
        ctx.lineJoin = 'round';
        ctx.lineWidth = 9;
        ctx.strokeStyle = '#101614';
        ctx.stroke(line);
        ctx.lineWidth = 4;
        ctx.strokeStyle = 'white';
        ctx.stroke(line);
      })
      .catch(() => {});
  }
  set(k: string, v: string) {
    const n = this.nodes[k];
    if (n.textContent !== v) n.textContent = v;
  }
  message(k: string, v: string, sec = messageSeconds) {
    this.set(k, v);
    this.until[k] = this.elapsed + sec;
  }
  event(e: SimEvent) {
    if ('car' in e && e.car !== 0) return;
    switch (e.type) {
      case 'note': {
        const side = e.note.includes('left') ? 'left' : e.note.includes('right') ? 'right' : '';
        this.nodes.note.className = side;
        this.message('note', e.note.replaceAll('_', ' ').replace('left', t.left).replace('right', t.right));
        break;
      }
      case 'count':
        this.message('count', e.value ? String(e.value) : t.go, 0.85);
        this.nodes.count.animate(
          [{ transform: 'translate(-50%,-50%) scale(1.5)' }, { transform: 'translate(-50%,-50%)' }],
          240,
        );
        break;
      case 'warning':
        this.message('warning', t[e.kind]);
        break;
      case 'checkpoint':
        if (e.delta != null) this.message('split', t.split + ' ' + signed(+e.delta.toFixed(2)));
        break;
      case 'lap':
        this.message('split', (e.best ? t.new : t.lap) + ' ' + clock(e.time));
        break;
      case 'drift':
        this.message('drift', e.grade + '  +' + Math.round(e.score), 1.6);
        break;
      case 'hit':
        this.flash = Math.min(1, e.strength / 10);
        break;
    }
  }
  private lastRpm = -1;
  private lastBoost = -1;
  private lastAngle = -1;

  update(c: CarState, r: RaceState, cars: CarState[], dt: number, fps: boolean) {
    this.elapsed += dt;
    for (const k in this.until)
      if (this.elapsed >= this.until[k]) {
        this.set(k, '');
        delete this.until[k];
      }
    if (r.wrongWay || r.offRoute) this.message('warning', r.wrongWay ? t.wrong_way : t.shortcut, 0.25);
    this.set('speed', String(Math.round(Math.abs(c.speed))));
    this.set('gear', c.gear < 0 ? t.reverse : c.gear ? String(c.gear) : t.neutral);
    this.set('rank', r.cars > 1 ? r.rank + ' / ' + r.cars : t.trial);
    this.set('lap', t.lap + ' ' + Math.min(r.lap, r.laps) + ' / ' + r.laps);
    this.set('time', clock(r.time));
    this.set('penalty', r.penalty ? '+' + r.penalty.toFixed(1) : '');
    this.set('health', Math.round(c.health) + '%');
    for (let i = 0; i < 4; i++) {
      const path = this.nodes['d' + i],
        v = c.damage[i] > 0.65 ? '#ff5341' : c.damage[i] > 0.2 ? '#ffbd37' : '#fff';
      if (path.getAttribute('stroke') !== v) path.setAttribute('stroke', v);
    }
    if (this.flash > 0) {
      this.flash = Math.max(0, this.flash - dt * 2);
      (this.root.firstElementChild as HTMLElement).style.opacity = String(this.flash);
    }
    const n = this.nodes;
    const rpm = Math.round((100 * c.rpm) / c.redline);
    if (rpm !== this.lastRpm) {
      n.rpm.style.strokeDasharray = rpm + ' 100';
      this.lastRpm = rpm;
    }
    const boost = Math.round(c.boost * 100);
    if (boost !== this.lastBoost) {
      n.boost.style.transform = 'scaleX(' + boost / 100 + ')';
      this.lastBoost = boost;
    }
    if (!this.until.drift || c.drifting)
      this.set(
        'drift',
        t.drift +
          '  ' +
          Math.round(c.driftScore) +
          (c.drifting ? '   ' + Math.round((c.driftAngle * 180) / Math.PI) + '°' : ''),
      );
    const angle = c.drifting ? Math.round(100 * Math.min(1, Math.abs(c.driftAngle))) : 0;
    if (angle !== this.lastAngle) {
      n.angle.style.transform = 'scaleX(' + angle / 100 + ')';
      this.lastAngle = angle;
    }
    const f = -2 * (c.qx * c.qz + c.qw * c.qy),
      g = 2 * (c.qx * c.qx + c.qy * c.qy) - 1;
    let arrow = '',
      dist = 144;
    const ctx = this.mapCtx,
      m = this.map;
    ctx.clearRect(0, 0, 200, 200);
    for (let i = cars.length - 1; i >= 0; i--) {
      const q = cars[i],
        x = q.px - c.px,
        z = q.pz - c.pz,
        d = x * x + z * z;
      if (i && d < dist && x * f + z * g < 2) {
        dist = d;
        const side = z * f - x * g;
        arrow = Math.abs(side) < 2 ? 'rear' : side < 0 ? 'left' : 'right';
      }
      if (m) {
        ctx.beginPath();
        ctx.arc(m.x(q.px), m.z(q.pz), i ? 5 : 7, 0, Math.PI * 2);
        ctx.fillStyle = i ? 'white' : '#ffbd37';
        ctx.lineWidth = 2;
        ctx.stroke();
        ctx.fill();
      }
    }
    if (n.near.className !== arrow) n.near.className = arrow;
    this.frames++;
    this.frameTime += dt;
    if (this.frameTime > 0.5) {
      this.set('fps', fps ? Math.round(this.frames / this.frameTime) + ' ' + t.fps : '');
      this.frames = this.frameTime = 0;
    }
  }
}
