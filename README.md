# Sarfaranga Rally

A small browser racing game: one 5 km desert loop on the real map of the Sarfaranga cold desert near Skardu. Race 1 to 5 rivals on Easy, Medium or Hard over 1 to 5 laps, or drive a time trial (0 rivals) against your own ghost. Clear, rain or snow; four 4x4s.

## Play
Double-click **`Play Sarfaranga Rally.bat`**. It starts a small local server and opens http://127.0.0.1:8070 in your browser. Use Chrome or Edge. The first start takes about 20 to 30 seconds.

| Key | Action |
|---|---|
| W A S D or arrows | Drive, brake, reverse, steer |
| S + A or D at speed | Drift: the back slides out |
| W + A or D held from low speed | Full 360 spin |
| Space | Handbrake |
| C | Camera: chase, far, driver's seat, bonnet, over the driver's shoulder |
| X | Look back |
| M, then Q / E | Automatic or manual gears, shift down / up |
| H | Horn |
| R | Back to the road (+3 s) |
| Backspace | Restart the run |
| Esc | Pause |

Menus also work with the mouse. The game pauses when its window loses focus. If it runs slowly, make the browser window smaller and close other programs; that helps far more than the Quality setting. Quality High is meant for stronger computers. Best times are stored in the browser for each car, weather, number of laps and difficulty, separately for races and time trials.

- Pass every pair of flags. After "Missed checkpoint" go back through it, otherwise the lap does not count.
- Moving before GO costs 5 seconds.
- Hard hits cost health and engine power. At zero the car is wrecked: restart, or on Easy return to the last checkpoint (+10 s).
- You may drive anywhere; sand is about 10% slower and looser.

## Work on it
- **All numbers to tune are in `game/settings.gd`**, each with a comment. Make a new browser build after a change. Only the dune height is in `tools/track/bake_track.py` and needs a new bake.
- Whole race in the browser by itself: `node tools/web/play.mjs OUT --race=5,Hard,1`.
- Godot 4.8 (GL Compatibility), project in `game/`. Contracts and folder ownership: `docs/ARCHITECTURE.md`. Decisions: `docs/decisions/`. Sources and licences: `docs/CREDITS.md`.
- Tests: `bash tools/godot.sh 600 --headless --fixed-fps 60 --quit-after 40000 -s res://tests/test_race.gd` (also `test_cars.gd`, `test_terrain.gd`, `test_damage.gd`, `test_rivals.gd`).
- Browser build: `tools/colab/web.sh` on a Colab machine (see `tools/colab/rig.py`), or export the preset `Web` and copy `game/web/loading.jpg` and `icon.png` beside `index.html`.
- Real-browser test: `AUTOPILOT=1 SECS=60 node tools/web/play.mjs` (`ARGS="&a=weather=rain"`, `PROFILE=1`, `TRACE=1`).

## Replay
After the finish choose **Watch replay**. A director cuts between trackside, low front, side, wheel, rear, drone and onboard cameras. `C` holds one camera, Left and Right jump 10 seconds, `Esc` goes back.
