import type { Object3D, PerspectiveCamera, Scene, Texture, Vector3, WebGLRenderer } from 'three';
import type { GLTF } from 'three/addons/loaders/GLTFLoader.js';
import type { Ground } from '../map/ground.ts';
import type { Hour, MapId, Settings, Weather } from './types.ts';

/** What every view module gets. Nothing else is global. */
export interface Context {
  renderer: WebGLRenderer; scene: Scene; camera: PerspectiveCamera; ground: Ground;
  map: MapId; weather: Weather; hour: Hour; settings: Settings;
  /** Unit vector from the ground towards the sun (or the bright part of a cloudy sky). */
  sun: Vector3;
  /** 0..1: how much direct sun reaches this place (terrain shadow, baked). */
  sunAt(x: number, z: number): number;
  assets: Assets;
  /** Call once for every mesh tree you add to the scene. It gives materials the shared sun, sky light, haze, wetness and colour grading.
   *  `cast` (default true) also draws the tree into the near shadow map. */
  adopt<T extends Object3D>(object: T, options?: { cast?: boolean }): T;
  /** Seconds since the page opened; the same number the shaders use. */
  time(): number;
}
export interface Assets {
  /** Files below public/. GLB may use meshopt compression, quantisation, KTX2 and WebP. */
  gltf(url: string): Promise<GLTF>;
  /** WebP, PNG, JPG or KTX2. `color` = sRGB (default true). Mipmaps and anisotropy are set. */
  texture(url: string, options?: { color?: boolean; repeat?: boolean }): Promise<Texture>;
  bytes(url: string): Promise<ArrayBuffer>;
  json<T>(url: string): Promise<T>;
}
/** Every view module follows this shape. `update` runs once per drawn frame. */
export interface View { dispose(): void }
