# Skardu object pipeline

## Phase 4 vehicle and market pass

Run these commands on the rig with Blender 4.5, Pillow installed into its Python, and Xvfb on display 9. Use the graphical renderer for the first cubemap save. The dummy renderer cannot read back its six faces. The shorter headless join reuses an existing cubemap.

```sh
mkdir -p build /content/fitting
export DISPLAY=:9
/content/blender/blender -b --python-exit-code 1 --python tools/assets/objects/models.py -- --street-life
/content/godot --headless --path game --import
/content/godot --path game --audio-driver Dummy -s res://props/tools/bake_vehicles.gd --quit-after 2000 -- --street-life
/content/godot --path game --audio-driver Dummy --resolution 960x540 --quit-after 200 -s ../tools/assets/objects/fitting.gd -- --time=10 --quality=1 --round=4 --set=all
```

The moving shells under props/traffic have separate rotating tyres. The parked versions use the same shell and tyre profiles in one mesh plus a glass surface. The player vehicle loads the high-detail meshes ending in `_driven.res`. Street traffic uses reduced meshes and switches to a second index buffer in the distance. Use the offsets in [SEATS.md](../../../docs/SEATS.md) to place a rider. The sky reflection is a generated 32-pixel cube face per direction, with a fixed ridge line and no runtime probe.

Run fitting.gd with `--set=lod` at 1920×1080 to measure each vehicle, including all wheels, at 4, 8, 30 and 50 m. It disables shadows and removes the floor to count only the visible vehicle triangles. For morning comparisons in the running game, replace `--set=all` with `--fly --set=town` for the player and NPCs or `--fly --set=fleet` for the sedan. Keep `--time=10 --quality=1` and use 1280×720 for both. The script writes the camera name and round number into each file under /content/fitting.

Run on the Colab rig at the repository root with Python 3.11, bpy 4.5.3, NumPy 1.26.4, SciPy, Pillow and requests. Create build/shots first. Blender runs headlessly through bpy. The tree generator fetches the CC0 maps listed in docs/CREDITS.md on first use.

```sh
python tools/assets/objects/trees.py
python tools/assets/objects/models.py
python tools/assets/objects/preview.py
python tools/assets/objects/cover.py
python tools/assets/objects/map_objects.py
bash tools/godot.sh 300 --headless --path game --import
bash tools/godot.sh 120 --headless --path game --quit-after 2000 -s ../tools/assets/objects/pack.gd
bash tools/godot.sh 150 --path game --quit-after 2000 res://props/street/showcase.tscn
python tools/assets/objects/measure.py
```

The tree generator saves the geometry in build/trees.blend and exports the vertex data to build/trees.json for pack.gd. Its orthographic rasterizer bakes the same triangles and foliage atlas used by the near meshes. Impostor normal alpha stores the leaf mask. Keep alpha coverage enabled for the colour mipmaps. Disable shadow casting on distant MultiMesh instances.

Street footprints and visibility ranges are in metres. Place on the ground with local -Z facing forward. The showcase uses GameSky at 10:00 and the polo ground origin. It saves four screenshots including alternating near/far pairs at 80 m, then times two 40-frame runs each with and without 1,200 distant trees. VSync is disabled for timing. World placement is separate.

## Traffic and ground cover

Run map_objects.py after changing roads, buildings, landmark clearings or water. It bakes two small derivatives of the current World data. The grass exclusion mask rasterizes roofs, water and road triangles into the World surface grid, then adds one cell of clearance. The runtime also checks World.surface_at for grass. Ground cover uses three scissored MultiMeshes with a combined ceiling of 55,660 triangles.

The lane baker filters roads_graph.json at 4.4 m, offsets each direction to the left in XZ and fits cubic curves between edge midpoints. Each curve must stay inside the graph corridor and the paved ribbon sampled from roads.bin. Dead ends score lower than long continuous routes. The truck needs 6 m of road width. The binary file starts with 4,097 little-endian int32 offsets for the 64 × 64 grid. Each row has twelve float32 fields giving the lane anchor XZ, handle XZ, successor row, width, bend speed, bridge deck elevation or -999, clear route length, truck route length and the source graph's two node IDs. The regression test verifies those IDs and widths against the current graph and samples every turn.

The two review scenes use WorldView, GameSky and StreetObjects. Create /content/review on the rig, then run res://props/street/review.tscn for the 10 and 16 o'clock displays or res://props/traffic/ride_review.tscn for live vehicles and vegetation. Pass -- --country for the eastern road. The traffic review advances physics at 60 Hz and holds the vehicles in place while capturing exposures.

