# Sarfaranga Rally 2: architecture

A browser rally on two real maps of Gilgit-Baltistan, rewritten from Godot to **TypeScript, Three.js (WebGL 2) and GLSL**, built by Vite. All code is new. The Godot version in `../game` stays as reference and as the source of surveyed map data; never edit it.

**Goal from the owner:** clearly better picture (+50 %) and clearly faster (+50 %) than the Godot version, never below +25 % in any important part: graphics, gameplay, design, loading, frame time. Measured, not claimed.
Target PC: i5-8365U, Intel UHD 620, 8 GB, 1366x768, Chrome, 60 FPS on Medium.
Godot baseline: 148 MB first download, 24 s to the menu, 10-14 ms CPU per frame, 134-151 draw calls, 700-800 k triangles.

## Layers
| Folder | Owner | Content |
|---|---|---|
| `src/core`, `src/map`, `src/gfx`, `src/world`, `src/main.ts` | LEAD | contracts, map data, renderer, light, ground, sky, water, grass, post, integration |
| `src/sim`, `tests/sim*` | SIM | car physics, drift rules, collisions, damage, rivals, race rules, replay. **No three.js, no DOM**: it must run in Node |
| `src/cars`, `src/fx`, `public/models/cars`, `public/fx`, `tools/cars` | CARS | car models, drivers, cameras, dust, water spray, smoke, skid marks, damage look |
| `src/ui`, `public/ui`, `index.html` styles, `tools/ui` | UI | menus, HUD, results, icons, key art, input of keys, pad and touch |
| `src/trackside`, `src/audio`, `public/models/trackside`, `public/audio`, `tools/trackside` | STAGE | gates, banners, crowd, tents, trees, rocks, lorries, marshals, all sound |

Read `src/core/types.ts`, `src/core/context.ts`, `src/map/*.ts`, `src/sim/specs.ts` first: they are the contract. Only the lead edits them; put wishes in your report.

## Exports the lead calls
```ts
// src/sim/index.ts
class RaceSim {
  constructor(ground: Ground, options: RaceOptions);
  readonly cars: CarState[]; readonly race: RaceState;       // cars[0] is the player
  step(input: Controls): void;                               // exactly 1/120 s
  interpolate(alpha: number): void;                          // writes smoothed px..qw, wheels for drawing; alpha 0..1 between the last two steps
  drainEvents(): SimEvent[];
  results(): ResultRow[];
  startCountdown(): void; resetPlayer(): void; setAutopilot(on: boolean): void;
  readonly replay: Replay;                                   // records while racing; replay.seek(t) writes into cars[]
  setGhost(data: ArrayBuffer | null): void; ghostData(): ArrayBuffer | null;
}
// src/cars/index.ts
class CarsView { static create(ctx: Context, cars: CarState[]): Promise<CarsView>; update(dt: number, mode: CameraMode): void; dispose(): void }
class CarCamera { constructor(ctx: Context); mode: CameraMode; update(dt: number, car: CarState, lookBack: boolean): void; orbit(t: number, car: CarState): void; replay(t: number, car: CarState, dt: number): void; shake(strength: number): void }
// src/fx/index.ts
class Effects { static create(ctx: Context, cars: CarState[]): Promise<Effects>; update(dt: number): void; event(e: SimEvent): void; dispose(): void }
// src/trackside/index.ts
class Trackside { static create(ctx: Context): Promise<Trackside>; update(dt: number, focus: CarState): void; event(e: SimEvent): void; dispose(): void }
// src/audio/index.ts
class Sound { constructor(settings: Settings); unlock(): void /* first key or click */; load(ctx: Context): Promise<void>; update(dt: number, cars: CarState[], race: RaceState, camera: CameraMode): void; event(e: SimEvent): void; ui(name: 'move' | 'ok' | 'back' | 'start'): void; music(on: boolean): void; pause(on: boolean): void; stop(): void }
// src/ui/index.ts
class Ui { constructor(root: HTMLElement, settings: Settings, hooks: UiHooks); ... }   // UI team defines UiHooks: start(options), resume, restart, quit, replay, previewCar(id), previewStage(map, weather, hour), settingsChanged
```
Each team may add methods; the ones above must exist with these names.

## Working alone
`src/main.ts` opens a team sandbox with `?dev=NAME`: it imports `src/NAME/dev.ts` and calls `run(ctx: Context)`, which may return `{ update(dt) }`. In it you get the real map, sky and light. Options in the query: `map=deosai&weather=rain&hour=noon&quality=high&at=1200` (camera at that track metre). Set `window.rally.ready` is done for you after `run` resolves. Sandboxes are dropped from production builds only if unused, so keep them small.

## Rendering rules
* Use `MeshStandardMaterial` (cars: `MeshPhysicalMaterial` is allowed for the player's paint only), `MeshLambertMaterial` or `MeshBasicMaterial` and pass the tree to `ctx.adopt()`. Own `ShaderMaterial`s: include the chunks from `src/gfx/shared.ts` (haze and grading) exactly as the examples there show. Light comes from one sun with a shadow map near the camera, an environment map and baked terrain shadow. **No other lights, ever.**
* Units are metres, textures sRGB for colour. One surface = one draw call: merge, atlas, instance. Foliage uses `alphaTest` (or `alphaHash` off), never sorting. Particles: one InstancedMesh per kind, updated on the GPU from spawn data wherever possible.
* Budgets on Medium: whole frame <= 110 draw calls and <= 450 k triangles. CARS <= 24 draws / 150 k with six cars, FX <= 8 draws, STAGE <= 25 draws / 100 k. No allocation per frame. JS per frame: SIM <= 1.5 ms for two steps with six cars, each view <= 0.5 ms on a laptop CPU.
* Download budgets: cars 6 MB, fx 1 MB, trackside 5 MB, audio 3 MB, ui 2.5 MB. Meshes as GLB with meshopt + quantisation (`npx @gltf-transform/cli optimize` or `meshopt`), textures WebP or KTX2.
* Nothing may compile or upload for the first time during a race: create everything in `create()`; the lead warms the scene up before the start.

## Quality bar
Realistic late-season light in the high Karakoram. Banned: toy colours, flat untextured surfaces, box people, clean showroom look, visible repetition, hard sprite edges, floating objects. Look at your own pictures and iterate; what you have not seen in the game is not done.

## Content rules
No real brands, logos, badges or car names. No real people. **No Urdu speech or text anywhere.** The name WAQAR AHMED stands only on the player's car (and the player's row in results), never on rivals. The player's driver wears no helmet and has the hair style of the existing pilot model. Licences: CC0, CC BY, OFL, MIT, Apache or made by you; write them in `app/credits/<team>.md`.

## Practical rules
1. Heavy work (builds, browser tests, Blender) runs on Colab with `app/tools/rig.py`; read its header. `shoot.mjs` drives Chrome there and takes pictures and measurements, with the page scripts in `tools/page`.
2. TypeScript strict, `.ts` in import paths, no `enum`, no `any`, no dependency besides three. Short plain code; comments say why. Numbers worth tuning sit together at the top of the file or in `tuning.ts`, each with a comment.
3. Taste decisions go as rows `| Chosen | Other options | Why |` into `app/decisions/<team>.md`.
