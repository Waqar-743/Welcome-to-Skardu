# Rally vehicle bakes and verification

Run from the repository root with the project Colab environment and `RIG=sar-cars`. The round 2 captures used Blender 4.5.3, Godot 4.8, Xvfb display 9 and the T4 through VirtualGL. Keep the Blender jobs on the synced rig so that the tests and images use the same assets. Stop the rig even on failure.

```sh
$PY tools/colab/rig.py start T4
$PY tools/colab/rig.py sync
$PY tools/colab/rig.py sh 'bash tools/cars/prepare.sh'
$PY tools/cars/remote.py 'bash tools/cars/bake.sh'
$PY tools/colab/rig.py get /content/baked.zip build/sar-cars/baked.zip
$PY tools/colab/rig.py godot --headless --fixed-fps 60 --quit-after 4000 -s res://tests/test_cars.gd
$PY tools/colab/rig.py godot --resolution 1280x720 --fixed-fps 30 -s ../tools/cars/count.gd
$PY tools/colab/rig.py sh 'mkdir -p /content/review'
$PY tools/colab/rig.py godot --resolution 1280x720 --fixed-fps 30 -s ../tools/cars/photos.gd
$PY tools/colab/rig.py godot --resolution 1280x720 --fixed-fps 30 -s ../tools/cars/action.gd -- --30
$PY tools/colab/rig.py godot --resolution 1280x720 --fixed-fps 60 -s ../tools/cars/action.gd -- --60
$PY tools/colab/rig.py sh 'python tools/cars/ref.py && python tools/cars/sheet.py && cd /content/review && zip -q /content/review.zip *.jpg'
$PY tools/colab/rig.py get /content/review.zip build/sar-cars/review.zip
$PY tools/colab/rig.py stop
```

Extract the contents of `baked.zip` into `game/vehicles` and `review.zip` into `build/shots/sar-cars`. Photo references are for private comparison only. If a host blocks Colab downloads, upload the corresponding originals as `/content/photos.zip` with the filenames from `ref.py`. No photographs are baked into the game. Vehicle audio is generated separately by `sound.py` on the rig.

`build.py` reads the original primitive constructors from `tools/assets/objects/models.py`. It runs `chassis.py`, `body.py`, and `cabin.py` in order. The shared atlas includes labels, plate designs, dials and surface noise. The high detail dashboard is selected in cockpit mode only.

The physics test batches 100 fixed 1/60 second simulation steps per frame at 60 FPS. Pass `-- --smoke` for the acceleration, braking, slope, drop, collision and recovery checks. Add `-- --lap` instead for the same checks and one clear jeep lap with landing diagnostics. The standard run covers all twelve laps, including the first powered exit after each tight apex.

The image suffixes are 1 front quarter, 2 rear quarter, 5 side, 0 chase, 3 cockpit and 4 wet cockpit. The eye and bonnet frame names include their fixed render rates. The capture harness logs speed and relative camera position.
