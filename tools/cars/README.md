# Rally vehicle bakes

Use the project rig with RIG=sar-cars. The original runs used a CPU Colab session, Godot 4.8, Xvfb display 9 and Mesa llvmpipe after the T4 request was refused. Run rig.py sync before iterating. The optional remote.py wrapper uploads just the car sources plus the weather inputs to an already synced rig.

In the Colab checkout install fonts-dejavu-core, unpack Blender 4.5.3 to /content/blender, and install Pillow into its bundled Python. Blender loads the primitive constructors and tyre from the project's tools/assets/objects/models.py. It executes cabin.py as the last step of build.py. Run from /content/p.

```sh
/content/blender/blender -b --python-exit-code 1 -P tools/cars/build.py
/content/godot --headless --path game -s ../tools/cars/pack.gd
python tools/cars/sound.py
/content/godot --headless --path game --import
/content/godot --headless --path game --fixed-fps 60 --quit-after 4000 -s res://tests/test_cars.gd
export DISPLAY=:9 LIBGL_ALWAYS_SOFTWARE=1
/content/godot --path game --audio-driver Dummy --resolution 960x540 -s ../tools/cars/photos.gd
python tools/cars/sheet.py
/content/godot --path game --fixed-fps 10 --audio-driver Dummy --resolution 960x540 -s ../tools/cars/action.gd
```

Retrieve the body, driver, cabin and tyre resources from game/vehicles, including LODs for the bodies and tyre only. Retrieve wear.jpg and WAVs with their import files. Pictures are /content/sheet.jpg and /content/action.jpg. ref.py is for private photo comparison only. No photo is baked into the meshes or atlas. Stop sar-cars with rig.py stop when finished.

A run of test_cars.gd batches 100 simulation ticks per 60 Hz frame. It keeps the physics delta at 1/60 second. The --smoke user argument stops after the brake checks and first three seconds of the dry lap.
