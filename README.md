# Sarfaranga Rally

Race a 4×4 on two stages in Gilgit-Baltistan, both built from real maps: the Sarfaranga cold desert near Skardu and the Deosai Plains above 4,100 m. Made with TypeScript, Three.js and GLSL.

## [Play in your browser](https://waqar-743.github.io/Welcome-to-Skardu/)

![The jeep drifting through a bend in the dunes](docs/images/drift.jpg)

| | |
|---|---|
| ![The menu with the player's jeep at the start line](docs/images/menu.jpg) | ![The start of a race](docs/images/start.jpg) |
| ![Six cars in a ford on Deosai in the rain](docs/images/deosai-ford.jpg) | ![The same plain under snow](docs/images/deosai-snow.jpg) |

Use Chrome or Edge on a laptop or PC with a keyboard. Only Chrome has been tested. The first visit downloads about 20 MB.

Running slowly? Choose **Low** under Settings → Quality. On laptop graphics the game already lowers its picture size by itself.

## Controls

| Key | Gamepad | Action |
|---|---|---|
| W / S or ↑ / ↓ | RT / LT | Accelerate / brake and reverse |
| A / D or ← / → | Left stick | Steer, without drifting |
| Space + left or right | B + left stick | Drift |
| C | R3 | Chase, far, bonnet or driver's seat |
| B | Y | Look back |
| Q / E | LB / RB | Shift down / up (Settings → Gearbox) |
| R | X | Return to the road |
| H | L3 | Horn |
| M | | Mute |
| Backspace | View | Restart |
| P or Esc | Start | Pause |

In menus use the arrows and Enter, or the mouse. There are touch buttons for phones. Gamepads and phones have not been tested on real devices yet.

## Driving

- **Drift:** hold Space and steer. Steer the other way to swing the car across. Let go of Space to straighten out. A longer drift gives a stronger push at the exit.
- **Slipstream:** drive close behind a rival to gain speed.
- **Ground:** sand, mud, water, rain and snow each change grip and speed.
- **Rivals** race for position. They block, lean on your car and ram it. On Hard two can attack at once.
- **Damage:** hard hits cost health. A very hard crash wrecks the car.
- **Penalties:** don't move before GO, don't miss a gate and don't cut across a loop of the road.

Choose from four 4×4s, clear, rainy or snowy weather, the time of day, up to five rivals and one to five laps. With no rivals you race your own ghost. After a race, watch the **Replay**.

## The two stages

| | Sarfaranga | Deosai Plains |
|---|---|---|
| Lap | 5.0 km | 6.5 km around Sheosar Lake |
| Track | Sand and dunes, 10 m wide | Jeep track, 7 m wide, three hairpins |
| Hazards | Deep sand, jumps | Fords, mud, washboard, boulders, steep edges |

## How it works

| Part | Folder |
|---|---|
| Land, sky, water and grass, with own GLSL shaders | [app/src/world](app/src/world) |
| Renderer, shadows and post-processing | [app/src/gfx](app/src/gfx) |
| Car physics, drift rules, damage and rivals, 120 steps a second | [app/src/sim](app/src/sim) |
| Cars, cameras, dust and spray | [app/src/cars](app/src/cars), [app/src/fx](app/src/fx) |
| Crowd, signs, trees and sound | [app/src/trackside](app/src/trackside), [app/src/audio](app/src/audio) |
| Menus and display | [app/src/ui](app/src/ui) |

See the [architecture](app/ARCHITECTURE.md) and the [design decisions](app/decisions). The handling values are in [app/src/sim/specs.ts](app/src/sim/specs.ts).

## Building

With Node.js 22 or newer:

```sh
cd app
npm ci
npm run dev      # play while you edit
npm test         # car physics, race rules and map tests
npm run build    # writes app/dist
```

On Windows, **Play Sarfaranga Rally.bat** serves `app/dist` with Python and opens it.

`bash app/tools/publish.sh` prepares one `gh-pages` commit from `app/dist`. Add `--push origin` to replace the live site.

## The Godot version

The first version of the game was made in Godot. It is kept under the tag `godot-version`. Its source in [game/](game) and [tools/](tools) stays here because the map data is packed from it (`python app/tools/pack_map.py`).

## Credits

See [map, sound, model and picture credits](app/credits). In the game, open **Controls** and choose the credits link.
