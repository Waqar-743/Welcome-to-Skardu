# Sarfaranga Rally: architecture and contracts

A race against 0 to 5 rivals (0 = time trial against your own ghost) on two stages in Gilgit-Baltistan: a 5 km dune track on the real Sarfaranga plain and a 6.48 km jeep track around Sheosar Lake on the Deosai Plains. Built from the "Baltistan" project in `../2026-12-27-i-m-thinking-to-create-9bcb4c6a` (READ ONLY, never change it).
Godot 4.8 stable, GL Compatibility, GDScript, Jolt, exported to the browser (WebGL 2, single thread). Target: i5-8365U, Intel UHD 620, 8 GB RAM, 1366x768, 40 FPS or better in Chrome on Medium.
Order of importance from the owner: 1. the real map and realistic picture, 2. credible driving, 3. everything else. Banned: toy colours, flat untextured surfaces, box people, clean showroom look.

## Frame
1 unit = 1 m, +X east, +Z south, Y = elevation - 2180. Vehicles face -Z.

## World (lead, then team TERRAIN)
- `World`: `height_at(x,z)` (exact drawn ground, 2 m grid in the race area `World.FINE`), `ground`, `normal_at`, `surface_at`, `is_water`, `set_focus(node)`, signal `focus_ready`, `quality` 0..2, `apply_quality`.
- `Track`: `length` 5000, `half_width` 5, `checkpoints`, `pose_at(s, right)`, `pos_at`, `dir_at`, `curvature_at` (+ = right), `sand_at` (0 hard plain, 1 deep sand), `lateral_at(x,z)`, `locate(pos, near_s)` -> {s, lateral, distance}. Start/finish at s=0, race direction = increasing s.
- `Weather`: `mode` clear | rain | snow, `wetness`, `snow`, `grip()`, signal `changed(mode)`; shader globals `wetness`, `snow_cover`. Same track, chosen in the menu, never changes during a run.
- Light is fixed at 16:27 in late October (`Settings.DAY` = 16.45, in decimal hours). The sun shadow map is baked for that hour in `world_data/rally_sun.bin`: rebake after changing it. `World.sun_at(pos)` gives the shade, `World.rocks_near(pos, radius)` the solid stones.
- The road is worn asphalt with sandy edges; everything else in the 3 x 3 km race area is free sand. There are no invisible walls: near the rim of the detailed ground the game warns and then puts the car back.
- Track shape: s 0-250 start straight, 250-700 river bluff above the Indus, 700-1900 fast plain with whoops at 980, 1900-3300 dunes, whoops at 3860, tight bends 4100-4500, 4750 last corner. Jumps at 604, 884, 1266, 1772, 2288, 3220, 3550; crest at 4180. Dune height is `DUNE_HEIGHT` in the bake tool. Rebake: `tools/track/bake_track.py`.

## Maps
- `World.map_id` is `sarfaranga` or `deosai`; `World.deosai` is the short test for the second. `World.data_path(name)` finds a file in `world_data/` or `maps/deosai/`, which use the same file names and the same frame (coarse 2049 points at 8 m, fine 1537 at 2 m). Deosai's Y is elevation - 4100.
- `main.gd change_map(id)` covers the screen, frees the world, calls `World.load_map` and `Track.load_map`, then builds the new world. Nothing may keep a reference to the old one.
- `maps/deosai/map.json` holds the stage: length, width, fords, mud, washboard, boulders, exposed part, warnings, saplings, hour and engine power. `Track` turns them into per-point arrays; `speed_plan()` uses them for the autopilot and the rivals.
- Sarfaranga must stay exactly as it is: same picture, lap times and saved records. Deosai's saved names start with `deosai_`.
- In the browser Deosai is `deosai.pck`, made by `game/web/pack.gd` and cut into 10 MB parts. `window.rallyMap` in `shell.html` downloads it on first choice. Only its card, titles and icons (`game/ui/maps/`) are in the first download. Budget: 35 MB.
- The ground is one shader for both. `world/alpine.gdshaderinc` paints Deosai's turf, peat, stones and ruts from the same twelve textures. Plants and animals are in `props/deosai/`, the check post and signs in `event/deosai/`.
- Pictures for review: `tools/look/survey.sh`. Landscape: `tools/maps/deosai/`.

## Vehicles (team CARS, `game/vehicles/`)
`res://vehicles/rally_car.tscn`, `class_name RallyCar extends RigidBody3D`, group `vehicle`:
- `static func list() -> Array[Dictionary]` of `{id, name, kind, description, color, stats = {power, grip, weight, top_speed}}`; first entry is the hero jeep.
- `setup(id: StringName)` before adding to the tree; `place(t: Transform3D)` puts it at rest on the ground.
- `var controls_enabled: bool` (false = held by the handbrake, engine still revs); `var autopilot: bool` (drives the track cleanly by itself, for tests and the menu).
- Read by HUD: `speed_kmh()`, `rpm`, `redline`, `gear` (-1 R, 0 N, 1..5), `manual: bool`, `throttle`, `brake_amount`, `steer`, `on_ground: bool`, `slip` 0..1, `half: Vector2` (contact shadow).
- Signals `gear_changed(gear)`, `hit(strength: float)`, `landed(strength: float)`.
- `ghost_state() -> PackedFloat32Array` (pos 3, quaternion 4, steer, wheel spin); `res://vehicles/ghost_car.tscn` with `setup(id)` and `show_state(state)`; translucent look without per-pixel sorting trouble, no collision, no sound.
- `res://vehicles/car_camera.gd`, `class_name CarCamera extends Camera3D`: `target`, `mode` 0 chase, 1 far chase, 2 cockpit, 3 bonnet; `next_mode()`; `orbit(t)` for the menu.
- `res://vehicles/controls.gd` static `ensure()`: accelerate, brake, steer_left, steer_right, handbrake, shift_up, shift_down, toggle_gearbox, camera_next, look_back, reset_car, restart, horn, pause. Keyboard and gamepad.

## Race (team EVENT, `game/race/`, `game/ui/`, `game/event/`, `game/audio/`)
`res://race/race.tscn` is the whole flow: menu -> countdown -> run -> result, plus slow motion and WRECKED. `res://event/event.tscn` is the trackside world: gates, banners, tents, crowd. Works with a placeholder box car while `rally_car.tscn` is missing.

- `race.gd`: flow, gates, laps, false start, wrong way, recovery, results, saved times (`user://race_times.cfg`, one record per car, weather, laps, difficulty, and with or without rivals).
- `damage.gd`: health, light / medium / heavy hits from Jolt contact impulses, power loss. `crash_fx.gd`, dents in `finish.gdshader`.
- `field.gd` + `rival.gd`: the grid, ranking and the drivers. Rivals are real `RallyCar` bodies with the same engine and tyres; the difficulty changes how much of the speed plan they use, how often they err, how small a gap they accept, and how many hunt the player (`RIVAL_*`). `Track.contact` marks where they may block, swipe or ram.

## Settings
`game/settings.gd` holds every number worth tuning, each with a comment that says what a larger value does. The only exception is `DUNE_HEIGHT` in `tools/track/bake_track.py`, because the ground is baked.

## Tests
On the rig: `res://tests/test_terrain.gd`, `test_race.gd` (rules), `test_damage.gd`, `test_cars.gd` (handling, drift, 360, clean laps, slow), `test_rivals.gd` (nine full races, about 10 minutes), `test_maps.gd` (ten changes of map, old saves). Add `-- --map=deosai` for the second map.
In the browser: `node tools/web/play.mjs OUT --race=5,Hard,1` drives a whole race on the web export by autopilot and prints FPS and the result.

## Rules for everyone
1. Edit only your own folders. `project.godot`, `main.*`, `docs/`, `export_presets.cfg` belong to the lead: put wishes in your report. Need something from another team's folder: write it in your report too.
2. **This PC has under 1 GB of free RAM and four agents share it.** Heavy work (Blender, baking, screenshots, imports, exports, TTS) runs on Colab Pro. Locally only `bash tools/godot.sh SECONDS args` (machine-wide queue), headless, short.
3. Set `GODOT`, `PYTHON` and `COLAB_CLI` to override the executables on PATH or under `~/tools/`. For Colab, pick your own session name and run `export RIG=sar-myteam PYTHONUTF8=1 MSYS_NO_PATHCONV=1`. Use `"${PYTHON:-python3}" tools/colab/rig.py start T4`, then `sync`, `shots NAME "--shot=2130 --up=2 --weather=rain --quality=1" ...` (pictures in `build/shots/<RIG>/`), `sh "..."`, `get`, and ALWAYS `stop` at the end, also after a failure. For Blender 4.5 use `"${PYTHON:-python3}" tools/colab/job.py NAME script.py --blender --out DIR --in files...`. Never touch other sessions or print credentials.
4. LOOK at your pictures and iterate. A thing you have not seen in the game is not done.
5. Licences: CC0, CC BY, OFL, Apache/MIT, or made by you. No NC/ND/SA. Record in `docs/credits/<team>.md`. No brand names, logos or badges on cars, banners or clothing; no real people.
6. Browser limits: no threads, no SpotLight3D/OmniLight3D, no shadow mode change at runtime, no screen/depth texture reads, no compute, no GPUParticles collision, alpha-scissor instead of blending for foliage, as few materials as possible (one surface = one draw call), nothing may block a frame over 8 ms after loading. New shaders must be drawn once during loading, otherwise the first use freezes the browser.
7. No git commit, stash, reset, checkout or clean. The lead commits after review.
8. Ship `game/tests/test_<area>.gd`, run as `bash tools/godot.sh 120 --headless --path game --quit-after 4000 -s res://tests/test_<area>.gd`, exit code 0 on pass. Autoloads are not ready in `_initialize`: `_run.call_deferred()` and `await process_frame` first, then `root.get_node("World")`.
9. Write every taste or design decision you make that no document asked for, WITH the alternatives you weighed, into `docs/decisions/<team>.md` as table rows `| Chosen | Other options | Why |`. Write it while you work.
10. Final report, short: files, sizes, draw calls and triangles, what you checked with your own eyes, picture paths, and bluntly what is still weak.

## Texture limit of the ground
Browsers allow 16 textures per material and the engine uses several itself. `terrain.gdshader` is at the limit with 12: one more makes the whole ground disappear in the browser without any error, although desktop Godot draws it. Put new data into a free channel instead. The river level is the second channel of `world_data/rally_mask.bin`; run `tools/track/pack_levels.gd` after `tools/track/bake_track.py`.
