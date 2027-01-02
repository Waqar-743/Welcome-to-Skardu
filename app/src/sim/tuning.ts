import type { Surface } from '../core/types.ts'
export const dt=1/120 // fixed integration interval
export const tyre:Record<Surface, [number,number,number,number,number]>={
  // peak g, sliding fraction, rolling deceleration, wet multiplier, snow multiplier
  asphalt:[1.28,.80,.19,.79,.46], dirt:[1.04,.77,.49,.82,.54],
  gravel:[.89,.73,.81,.86,.59], sand:[.78,.72,1.18,.93,.68],
  mud:[.65,.67,2.6,.78,.76], grass:[.72,.69,1.22,.69,.68],
  rock:[.84,.64,1.12,.70,.57], water:[.63,.61,1.55,.94,.80]
}
export const tune={
  spring:158, // spring rate per sprung kg
  bump:13, rebound:19, // damping per kg
  bar:39, // anti-roll rate per kg
  travel:.24, // maximum wheel droop
  loadFall:.13, // grip loss per extra static load
  sink:.009, berm:.29, // sand drag per speed squared, extra lateral grip
  ford:.029, dry:3, // water drag per depth and speed squared, seconds to dry
  gears:[0,58,91,128,162,201], // road speed at redline
  torque:8.05, peakRpm:.67, torqueDrop:.48, // first-gear acceleration and normalized torque parabola
  rear:.56, // fraction of engine torque
  gap:.105, clutch:3300, // shift time and launch rpm
  engineBrake:.86, abs:.703, // coast deceleration and braking adhesion limit
  traction:.68, // wheelspin suppression
  lock:.58, fade:.0075, ramp:5.6, returnRate:8, // lock, speed squared falloff, digital rates
  kick:2.15, angle:.64, catch:6.8, hold:4, // entry rate, target radians, release rate, washout seconds
  donut:2.9, spin:2.6, // slow circles and drift washout yaw rates
  minBurst:.6, extraBurst:.9, // seconds of exit assist
  charge:.026, push:4.6, // energy per radian metre and exit acceleration
  trim:.9, // pitch torque in flight per unit inertia
  badLanding:8, // vertical impact threshold in m/s
  draft:.09, aero:.00091, // maximum speed gain, quadratic drag
  bounce:.22, friction:.32, // restitution and tangent impulse fraction
  powerLoss:.36, smokeHealth:55, pull:.012, // engine derating below threshold and steering bias
  rollHit:23, damage:1.15, // rollover threshold and health lost per m/s
  catchUp:.055, hardPower:.06, hardGrip:.085, // maximum gap bonus, hard assists
  contactGap:1.2, // seconds between hit events for one pair
  reset:2, shortcut:150, // time penalty and maximum skipped road
}
