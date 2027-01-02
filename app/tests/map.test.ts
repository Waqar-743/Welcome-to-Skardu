import test from 'node:test'; import assert from 'node:assert/strict';
import { nodeGround } from './node.ts';
for (const id of ['sarfaranga', 'deosai'] as const) test(`${id}: ground, track and rocks agree`, async () => {
  const t0 = performance.now(), g = await nodeGround(id), t = g.track; console.log(id, 'loaded in', Math.round(performance.now() - t0), 'ms', g.rocks.length, 'rocks');
  let worst = 0; for (let s = 0; s < t.length; s += 10) { const p = t.at(s), q = t.locate(p.x, p.z, s), r = t.at(s, 3), l = t.locate(r.x, r.z); worst = Math.max(worst, Math.abs(g.height(p.x, p.z) - p.y)); assert.ok(Math.abs(t.gap(q.s, s)) < 1.5); assert.ok(Math.abs(l.lateral - 3) < .25, `${s} ${l.lateral}`); }
  console.log('largest height difference on the line', worst.toFixed(2)); assert.ok(worst < 1.2);
  const seen = new Set<string>(); for (let s = 0; s < t.length; s += 5) for (const a of [0, 15]) { const p = t.at(s, a); seen.add(g.surface(p.x, p.z, s, a)); } console.log([...seen]);
  for (const r of g.rocks) assert.ok(t.locate(r.x, r.z).distance > t.halfWidth + 2);
});
