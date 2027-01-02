// Draw calls and triangles of the stage alone, without a browser: builds Trackside in Node with blank textures and
// counts what three would submit from a few places. node --experimental-strip-types tools/trackside/measure.mjs [medium]
import fs from 'node:fs';
import { Frustum, Matrix4, PerspectiveCamera, Scene, Sphere, Texture, Vector3 } from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import { loadGround } from '../../src/map/ground.ts';
import { Trackside } from '../../src/trackside/index.ts';

const pub = new URL('../../public/', import.meta.url), file = u => { const b = fs.readFileSync(new URL(u, pub)); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); };
const loader = new GLTFLoader().setMeshoptDecoder(MeshoptDecoder);
const quality = process.argv[2] ?? 'medium';
const assets = { bytes: async u => file(u), json: async u => JSON.parse(fs.readFileSync(new URL(u, pub), 'utf8')), texture: async () => new Texture(), gltf: u => new Promise((ok, no) => loader.parse(file(u), '', ok, no)) };
const VIEWS = { sarfaranga: [['grid', -18, 0, 0], ['start', 0, 0, 0], ['camp', 10, -3, 62], ['crowd', 426, 0, 28], ['open', 1200, 0, 0], ['river', 520, 0, 0], ['orchard', 3620, 0, 0]], deosai: [['grid', -18, 0, 0], ['ford', 970, 0, 0], ['rocks', 4625, 0, 0], ['hairpin', 1650, 0, 0]] };

for (const [map, views] of Object.entries(VIEWS)) {
  const ground = await loadGround(map, async f => file(f)), camera = new PerspectiveCamera(62, 1366 / 768, .25, 42000), scene = new Scene();
  const ctx = { map, weather: 'clear', ground, camera, scene, assets, sun: new Vector3(.4, .6, .5).normalize(), settings: { quality }, renderer: { initTexture() {} }, adopt: (o, { cast = true } = {}) => { o.castShadow = cast; return o; } };
  const started = performance.now(), stage = await Trackside.create(ctx);
  console.log(`${map}: built in ${(performance.now() - started).toFixed(0)} ms, ${stage.solids().length} solids`);
  for (const [name, s, lateral, yaw] of views) {
    const t = ground.track, p = t.at(t.wrap(s), lateral), y = ground.height(p.x, p.z) + 2.2, a = Math.atan2(p.dx, -p.dz) + yaw * Math.PI / 180;
    camera.position.set(p.x, y, p.z); camera.lookAt(p.x + Math.sin(a), y - .07, p.z - Math.cos(a)); camera.updateMatrixWorld();
    const car = { px: p.x, py: y - 2.2, pz: p.z, qx: 0, qy: 0, qz: 0, qw: 1, vx: 0, vy: 0, vz: 0, speed: 0, player: true };
    stage.update(0, car);
    const frustum = new Frustum().setFromProjectionMatrix(new Matrix4().multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse));
    const near = new Sphere(new Vector3(p.x + Math.sin(a) * 18, y - 2, p.z - Math.cos(a) * 18), 48);   // roughly the shadow square
    const parts = {}, world = new Sphere(), m = new Matrix4(); let draws = 0, tris = 0, shadowDraws = 0, shadowTris = 0;
    const count = (label, object) => {
      const g = object.geometry; let main = 0, shadow = 0;
      if (object.isBatchedMesh) {
        for (let i = 0; i < object._instanceInfo.length; i++) {
          const info = object._instanceInfo[i]; if (!info.active || !info.visible) continue;
          const range = object._geometryInfo[info.geometryIndex]; object.getMatrixAt(i, m); object.getBoundingSphereAt(info.geometryIndex, world).applyMatrix4(m);
          if (frustum.intersectsSphere(world)) main += range.count / 3; if (near.intersectsSphere(world)) shadow += range.count / 3;
        }
      } else {
        const n = (g.index ? g.index.count : g.attributes.position.count) / 3 * (object.isInstancedMesh ? object.count : 1);
        if (!g.boundingSphere) g.computeBoundingSphere();
        const seen = object.frustumCulled === false || frustum.intersectsSphere(world.copy(g.boundingSphere).applyMatrix4(object.matrixWorld));
        if (seen) main = n; if (object.frustumCulled === false || near.intersectsSphere(world)) shadow = n;
      }
      if (main) { draws++; tris += main; const part = parts[label] ??= [0, 0]; part[0]++; part[1] += main; }
      if (shadow && object.castShadow) { shadowDraws++; shadowTris += shadow; }
    };
    scene.updateMatrixWorld(true);
    const names = new Map([[stage.people.batch, 'people'], [stage.people.cards, 'cut-outs'], [stage.people.blobs, 'blobs'], [stage.rocks.mesh, 'stones'], [stage.soft, 'posts'], ...stage.plants.map((q, i) => [q.mesh, i ? 'meadow' : 'scrub']), ...stage.chunks.map(c => [c.mesh, 'furniture']), ...(stage.trees ? [[stage.trees.near, 'trees'], [stage.trees.far, 'tree cut-outs']] : [])]);
    scene.traverseVisible(o => { if (o.isMesh) count(names.get(o) ?? 'other', o); });
    console.log(`  ${name.padEnd(8)} ${String(draws).padStart(2)} draws ${(tris / 1000).toFixed(1).padStart(6)}k | shadow ${shadowDraws} draws ${(shadowTris / 1000).toFixed(1)}k | ` + Object.entries(parts).map(([k, v]) => `${k} ${(v[1] / 1000).toFixed(1)}`).join(', '));
  }
  stage.dispose();
}
