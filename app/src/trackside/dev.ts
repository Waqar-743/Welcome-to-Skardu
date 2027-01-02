/** Sandbox: ?dev=trackside&map=deosai&weather=rain&hour=noon&quality=high&at=1200
 *  off=1 leaves the stage out (to measure its cost), ahead=12&speed=60 puts a car in front that drives on, go=1 starts the clock. */
import type { Context } from '../core/context.ts';
import type { CarState } from '../core/types.ts';
import { Trackside } from './index.ts';

export async function run(ctx: Context): Promise<{ update(dt: number): void } | undefined> {
  const query = new URLSearchParams(location.search), n = (k: string, d: number) => Number(query.get(k) ?? d);
  if (query.has('off')) return undefined;
  const started = performance.now(), stage = await Trackside.create(ctx), t = ctx.ground.track;
  let s = n('at', 0) + n('ahead', 12); const speed = n('speed', 0), lane = n('lane', 0);
  const car = { id: 0, player: true, px: 0, py: 0, pz: 0, qx: 0, qy: 0, qz: 0, qw: 1, vx: 0, vy: 0, vz: 0, speed } as CarState;
  const drive = (dt: number): void => {
    s += speed / 3.6 * dt; const p = t.at(s, lane), yaw = Math.atan2(-p.dx, -p.dz);
    car.px = p.x; car.pz = p.z; car.py = ctx.ground.height(p.x, p.z); car.qy = Math.sin(yaw / 2); car.qw = Math.cos(yaw / 2); car.vx = p.dx * speed / 3.6; car.vz = p.dz * speed / 3.6;
  };
  if (query.has('go')) { stage.event({ type: 'count', value: 3 }); stage.event({ type: 'count', value: 0 }); }
  drive(0); stage.update(0, car);
  Object.assign(window.rally, { trackside: stage, built: Math.round(performance.now() - started), solids: stage.solids().length });
  return { update(dt) { drive(dt); stage.update(dt, car); } };
}
