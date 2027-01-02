import type { StageFile } from '../map/track.ts';
import type { MapId } from '../core/types.ts';
import { t } from './text.ts';
const cache = new Map<MapId, Promise<Route>>();
export function route(id: MapId) {
  if (!cache.has(id))
    cache.set(
      id,
      fetch('data/' + id + '/stage.json')
        .then((r) => r.json())
        .then((s) => new Route(s))
        .catch((e) => {
          cache.delete(id);
          throw e;
        }),
    );
  return cache.get(id)!;
}
export class Route {
  file: StageFile;
  line = '';
  x: (v: number) => number;
  z: (v: number) => number;
  constructor(s: StageFile) {
    this.file = s;
    const a = Math.min(...s.x),
      b = Math.max(...s.x),
      c = Math.min(...s.z),
      d = Math.max(...s.z),
      scale = 180 / Math.max(b - a, d - c);
    this.x = (v) => 100 + (v - (a + b) / 2) * scale;
    this.z = (v) => 100 + (v - (c + d) / 2) * scale;
    for (let i = 0; i < s.x.length; i += 5)
      this.line += (i ? 'L' : 'M') + this.x(s.x[i]).toFixed(1) + ' ' + this.z(s.z[i]).toFixed(1);
    this.line += 'Z';
  }
  svg() {
    const s = this.file,
      low = Math.min(...s.y),
      high = Math.max(...s.y);
    const y = (i: number) => 90 - (70 * (s.y[i] - low)) / (high - low || 1);
    let profile = '';
    for (let i = 0; i < s.y.length; i += 4)
      profile += (i ? 'L' : 'M') + ((500 * i) / s.y.length).toFixed(1) + ' ' + y(i).toFixed(1);
    const points: [string, number][] = s.fords.length
      ? [
          [t.ford, s.fords[0].s0],
          [t.hairpin, s.hairpins[0]],
          [t.rocks, s.boulders[0].s0],
        ]
      : [
          [t.jump, s.jumps[0]],
          [t.crest, s.crests[2]],
          [t.bumps, s.bumps.at(-1)!],
        ];
    const dot = (i: number, r: number) =>
      '<circle cx="' + this.x(s.x[i]) + '" cy="' + this.z(s.z[i]) + '" r="' + r + '"/>';
    return `<div class="survey"><svg viewBox="0 0 200 200"><image href="ui/${s.id}-relief.webp" width="200" height="200" opacity=".55"/><path d="${this.line}" transform="translate(0 3)" stroke="#0008"/><path d="${this.line}" stroke="white"/>${s.checkpoints.map((v) => dot(Math.round(v / s.step), 2)).join('')}${dot(0, 5)}</svg>
 <div>${s.subtitle}<h2>${(s.length / 1000).toFixed(2)} ${t.km}</h2>${Math.round(low + s.base)} – ${Math.round(high + s.base)} ${t.m}</div></div>
 <svg class="profile" viewBox="0 0 500 125"><path d="${profile}L500 96H0Z" fill="#ffffff30"/><path d="${profile}" stroke="white"/>${points
   .map(([label, v]) => {
     const x = (500 * v) / s.length;
     return `<path stroke="#ffbd37" d="M${x} ${y(Math.round(v / s.step))}V100"/><text x="${Math.max(40, Math.min(460, x))}" y="119">${label}</text>`;
   })
   .join('')}</svg>`;
  }
}
