import type { CarId, CarSpec } from '../core/types.ts';
/** Real dimensions. Physics and the 3D models both follow them, so a change here means a new model too. */
export const CARS: Record<CarId, CarSpec> = {
  jeep: { id: 'jeep', title: 'Kesar 17', kind: 'Open jeep', blurb: 'Light nose, quick turn-in, loves to slide.', power: 205, mass: 1420, grip: 103, top: 178, halfWidth: .86, halfLength: 1.96, height: 1.86, axleFront: 1.19, axleRear: 1.19, trackHalf: .75, wheelRadius: .39, ride: .39 },
  wagon: { id: 'wagon', title: 'Shigar 42', kind: 'Expedition wagon', blurb: 'Heavy and steady. Wins every shoving match.', power: 262, mass: 2060, grip: 100, top: 182, halfWidth: .96, halfLength: 2.38, height: 1.92, axleFront: 1.43, axleRear: 1.42, trackHalf: .81, wheelRadius: .41, ride: .41 },
  pickup: { id: 'pickup', title: 'Braldu 68', kind: 'Mountain pickup', blurb: 'Strong engine, light tail. Long, lazy drifts.', power: 250, mass: 1820, grip: 97, top: 186, halfWidth: .93, halfLength: 2.55, height: 1.84, axleFront: 1.52, axleRear: 1.55, trackHalf: .79, wheelRadius: .41, ride: .41 },
  compact: { id: 'compact', title: 'Kacho 23', kind: 'Small four-wheel drive', blurb: 'Short and nimble. Little power, late brakes.', power: 142, mass: 1060, grip: 101, top: 168, halfWidth: .78, halfLength: 1.72, height: 1.68, axleFront: 1.08, axleRear: 1.08, trackHalf: .67, wheelRadius: .34, ride: .34 },
};
export const CAR_IDS = Object.keys(CARS) as CarId[];
