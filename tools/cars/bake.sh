set -e
/content/blender/blender -b --python-exit-code 1 -P tools/cars/build.py
/content/godot --headless --path game -s ../tools/cars/pack.gd
/content/godot --headless --path game --import > /content/import.log 2>&1
cd game/vehicles
zip -q /content/baked.zip {jeep,compact,pickup,wagon,tyre}{,_lod}.res driver.res cabin.res cabin_lod.res wear.jpg
