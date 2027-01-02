import { LinearMipmapLinearFilter, NoColorSpace, RepeatWrapping, SRGBColorSpace, TextureLoader, type Texture, type WebGLRenderer } from 'three';
import { GLTFLoader, type GLTF } from 'three/addons/loaders/GLTFLoader.js';
import { KTX2Loader } from 'three/addons/loaders/KTX2Loader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import type { Assets } from './context.ts';
/** Loads each file once and counts progress for the loading screen. */
export class AssetStore implements Assets {
  loaded = 0; wanted = 0; onProgress: (done: number, total: number) => void = () => {};
  readonly ktx2 = new KTX2Loader(); private readonly gltfs = new GLTFLoader(); private readonly images = new TextureLoader(); private readonly cache = new Map<string, Promise<unknown>>(); private readonly anisotropy: number;
  constructor(renderer: WebGLRenderer) {
    this.ktx2.setTranscoderPath('basis/').detectSupport(renderer); this.gltfs.setKTX2Loader(this.ktx2); this.gltfs.setMeshoptDecoder(MeshoptDecoder); this.anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy());
  }
  private once<T>(key: string, make: () => Promise<T>): Promise<T> {
    let p = this.cache.get(key) as Promise<T> | undefined;
    if (!p) { this.wanted++; p = make(); this.cache.set(key, p); p.then(() => { this.loaded++; this.onProgress(this.loaded, this.wanted); }, () => this.cache.delete(key)); }
    return p;
  }
  gltf(url: string): Promise<GLTF> { return this.once(url, () => this.gltfs.loadAsync(url)); }
  texture(url: string, { color = true, repeat = false } = {}): Promise<Texture> {
    return this.once(`${url}|${color}|${repeat}`, async () => {
      const t: Texture = url.endsWith('.ktx2') ? await this.ktx2.loadAsync(url) : await this.images.loadAsync(url);
      t.colorSpace = color ? SRGBColorSpace : NoColorSpace; if (repeat) t.wrapS = t.wrapT = RepeatWrapping; t.anisotropy = this.anisotropy; if (!url.endsWith('.ktx2')) t.minFilter = LinearMipmapLinearFilter; t.needsUpdate = true; return t;
    });
  }
  bytes(url: string): Promise<ArrayBuffer> {
    return this.once(url, async () => {
      for (let attempt = 0; ; attempt++) try { const r = await fetch(url); if (!r.ok) throw new Error(`${url}: ${r.status}`); return await r.arrayBuffer(); } catch (e) { if (attempt === 3) throw e; await new Promise(k => setTimeout(k, 500 * 2 ** attempt)); }
    });
  }
  async json<T>(url: string): Promise<T> { return JSON.parse(new TextDecoder().decode(await this.bytes(url))) as T; }
  /** Drops cached downloads whose path starts with the prefix (used when the map changes). */
  forget(prefix: string): void { for (const k of this.cache.keys()) if (k.startsWith(prefix)) this.cache.delete(k); }
}
