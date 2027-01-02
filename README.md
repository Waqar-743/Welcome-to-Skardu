# Sarfaranga Rally

Race a 4×4 on two stages in Gilgit-Baltistan, both built from real maps: the Sarfaranga cold desert near Skardu and the Deosai Plains above 4,100 m.

## [Play in your browser](https://waqar-743.github.io/Welcome-to-Skardu/)

![The main menu with the player's jeep at the start line](docs/images/start-menu.jpg)

| | |
|---|---|
| ![The jeep drifting off the road in a cloud of sand](docs/images/drift.jpg) | ![The driver's seat](docs/images/cockpit.jpg) |
| ![The start of a race](docs/images/race-grid.jpg) | ![The results of a race](docs/images/race-result.jpg) |

### Deosai Plains, the difficult stage

| | |
|---|---|
| ![The jeep crossing a shallow stream above Sheosar Lake](docs/images/deosai-ford.jpg) | ![Boulders beside the track on the lake shelf](docs/images/deosai-lake.jpg) |
| ![A ford in the rain](docs/images/deosai-rain.jpg) | ![The same shelf under snow](docs/images/deosai-snow.jpg) |

Use Chrome or Edge on a laptop or PC with a keyboard. Only Chrome on Windows has been tested. The first visit downloads about 145 MB, which takes several minutes on a slow connection. After that the game needs up to half a minute to start.

Running slowly? Shrink the window and close other programs. This helps more than changing Quality. Use High on faster computers.

## Controls

Use the arrows and Enter or the mouse in menus. The game pauses when the window loses focus.

| Key | Action |
|---|---|
| W / S or ↑ / ↓ | Accelerate / brake and reverse |
| A / D or ← / → | Steer without drifting |
| Space + left or right (A / D or arrow keys) | Drift |
| W / S and A / D in the air | Tilt and turn the car before landing |
| W + Space + A or D at low speed | Spin in place |
| Space or Shift | Handbrake |
| C | Switch between chase, far, driver's seat, bonnet and over the shoulder |
| X | Look back |
| M, then Q / E | Toggle automatic or manual gears, shift down / up |
| H | Horn |
| R | Return to the road (+3 seconds) |
| Backspace | Restart |
| K | Show the controls |
| Esc | Pause |

## Maps

Press **M** in the main menu or choose **Change map**.

![The two maps side by side](docs/images/choose-map.jpg)

| | Sarfaranga | Deosai Plains |
|---|---|---|
| Lap | 5.0 km | 6.48 km around Sheosar Lake |
| Track | 10 m wide, sand and dunes | 7 m wide jeep track, three hairpins, climbs up to 17% |
| Hazards | Deep sand, jumps | Three fords, peat mud, washboard, boulders, an exposed shelf |
| Engine | Full power | 97%, for the thin air |

Deosai downloads only when you first choose it (about 29 MB). Fords slow the car and leave the brakes wet for a few seconds, so brake early on the far bank. The co-driver and a sign on the screen announce each hazard. Each map keeps its own best times and ghosts.

## Race rules

Choose from four 4×4s and clear, rainy or snowy weather. Race 1 to 5 rivals over 1 to 5 laps on Easy, Medium or Hard. Set rivals to zero for a time trial against your ghost.

- Moving before GO costs 5 seconds.
- Pass between every pair of flags. If you miss a checkpoint or cut across a loop of the road, go back or press R, or the lap won't count.
- Rivals race for position. They block, lean on your car and ram it, rarely on Easy. On Hard two can attack at once. They leave you alone in the tightest bends, fords and boulder fields.
- You can drive anywhere, but open ground away from the road holds the car to about 100 km/h.
- Hard hits reduce health and engine power. A crash above 115 km/h wrecks the car. At zero health, restart or, on Easy, return to the last checkpoint (+10 seconds).

![A rival leaning on the jeep on Deosai](docs/images/rival-contact.jpg)

The browser saves best times by car, weather, laps and difficulty, separately for races and time trials.

After finishing, choose **Watch replay**. The director switches between trackside, low front, side, wheel, rear, drone and onboard views. Press C to hold a view, ← or → to jump 10 seconds and Esc to go back.

## Tuning

Edit the commented values in [game/settings.gd](game/settings.gd), then rebuild. Settings for Deosai start with `MAP_` or `DEOSAI_`, and its stage data is in [game/maps/deosai/map.json](game/maps/deosai/map.json). Dune height is in [tools/track/bake_track.py](tools/track/bake_track.py). If you change it or `DAY`, run that script and then `tools/track/pack_levels.gd` in Godot before exporting.

## Building

1. Open `game/` in Godot 4.8 (GL Compatibility) with export templates installed. Export **Web** to `build/web/index.html`.
2. Copy `loading.jpg` and `icon.png` from `game/web/` to `build/web/`. Run `godot --headless --path game -s res://web/pack.gd -- "$PWD/build/web"` to pack Deosai, then `python3 tools/web/credits.py build/web`.
3. On Windows, double-click **Play Sarfaranga Rally.bat**. It starts a Python server and opens http://127.0.0.1:8070/. Elsewhere, run `python3 -m http.server 8070 --bind 127.0.0.1 --directory build/web` and open that address.

On [Colab](tools/colab/rig.py), `bash tools/colab/web.sh` builds and zips the game and packs Deosai as a separate download ([game/web/pack.gd](game/web/pack.gd)). [tools/maps/deosai](tools/maps/deosai/README.md) rebuilds its landscape. See [architecture and folder ownership](docs/ARCHITECTURE.md) and [design decisions](docs/decisions/).

<details>
<summary>Developer tests</summary>

Run `bash tools/godot.sh 600 --headless --path game --fixed-fps 60 --quit-after 40000 -s res://tests/test_race.gd`. Other [tests](game/tests/) cover cars, terrain, damage, rivals and changing maps. Add `-- --map=deosai` to run one on Deosai.

Exported builds hide script errors. Before publishing, run [tools/look/screens.gd](tools/look/screens.gd) in a debug build on each map. It draws every screen and prints any error.

With the local server running, use `node tools/web/play.mjs OUT --race=5,Hard,1` for a full race or `AUTOPILOT=1 SECS=60 node tools/web/play.mjs` for a driving test. `MAP_TEST=full` changes maps in the menu and races on Deosai. Options include `ARGS="&a=weather=rain"`, `PROFILE=1` and `TRACE=1`.

</details>

## Publishing

With Git, Python 3 and Node.js installed, run `bash tools/web/publish.sh`. It splits a temporary copy of the build if needed and prepares one parentless `gh-pages` commit.

Add `--push origin` to replace only the remote `gh-pages` branch using `--force-with-lease`. Set GitHub Pages to serve the root of that branch. To test split downloads locally, run `node tools/web/split.mjs build/web`.

## Credits

See the [map, material and font credits](docs/CREDITS.md) and [rally assets](docs/credits/). The loading screen also links to the full credits.
