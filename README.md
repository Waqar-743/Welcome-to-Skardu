# Sarfaranga Rally

A small browser racing game: one 5 km sand loop on the real map of the Sarfaranga cold desert near Skardu, against the clock and your own best-time ghost. Clear, rain or snow; four 4x4s.

## Play
Double-click **`Play Sarfaranga Rally.bat`**. It starts a small local server and opens http://127.0.0.1:8070 in your browser. Use Chrome or Edge. The first start takes about 20 to 30 seconds.

| Key | Action |
|---|---|
| W A S D or arrows | Drive, brake, reverse, steer |
| Space | Handbrake |
| C | Camera: chase, far, driver's seat, bonnet, over the driver's shoulder |
| X | Look back |
| M, then Q / E | Automatic or manual gears, shift down / up |
| H | Horn |
| R | Back to the track (+5 s) |
| Backspace | Restart the run |
| Esc | Pause |

Menus also work with the mouse. The game pauses when its window loses focus. If it runs slowly, make the browser window smaller and close other programs; that helps far more than the Quality setting. Quality High is meant for stronger computers. Best times and ghosts are stored in the browser, one for each car and weather.

## Work on it
- Godot 4.8 (GL Compatibility), project in `game/`. Contracts and folder ownership: `docs/ARCHITECTURE.md`. Decisions: `docs/decisions/`. Sources and licences: `docs/CREDITS.md`.
- Tests: `bash tools/godot.sh 600 --headless --fixed-fps 60 --quit-after 40000 -s res://tests/test_race.gd` (also `test_cars.gd`, `test_terrain.gd`).
- Browser build: `tools/colab/web.sh` on a Colab machine (see `tools/colab/rig.py`), or export the preset `Web` and copy `game/web/loading.jpg` and `icon.png` beside `index.html`.
- Real-browser test: `AUTOPILOT=1 SECS=60 node tools/web/play.mjs` (`ARGS="&a=weather=rain"`, `PROFILE=1`, `TRACE=1`).

## Replay
After the finish choose **Watch replay**. A director cuts between trackside, low front, side, wheel, rear, drone and onboard cameras. `C` holds one camera, Left and Right jump 10 seconds, `Esc` goes back.
