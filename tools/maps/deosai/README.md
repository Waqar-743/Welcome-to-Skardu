# Sheosar stage tools

Run on the sar-land Colab runtime in /content/p. Use the project's rig.py for session start, sync, sh, get and stop. The source directory for the imported game is game/maps/deosai. The scratch cache in /content/land may be discarded at shutdown.

```bash
pip -q install rasterio pyproj shapely
python tools/maps/deosai/fetch.py
python tools/maps/deosai/geo.py
python tools/maps/deosai/summer.py
python tools/maps/deosai/coarse.py
python tools/maps/deosai/horizon.py
python tools/maps/deosai/bake.py
python tools/maps/deosai/check.py
python tools/maps/deosai/views.py
/content/godot --headless --path game --import
bash tools/maps/deosai/capture.sh cube
unzip -oq /content/pano.zip
/content/godot --headless --path game --import
bash tools/maps/deosai/capture.sh eyes
```

The geometry and vegetation maps use metres in UTM zone 43N, positive Z to the south. Only the route controls use positive north offsets. Keep the random seed fixed to compare changes. Changing terrain requires another coarse and fine bake. Changing path geometry requires another fine bake, a new hazard audit, then captures, full race tests and fresh menu pictures. Rerun the cube when sky, ground or light changes. A bare terrain bake cannot render reflections. The cube pass needs an imported game.

Outputs include /content/land/relief.jpg, game/maps/deosai/map.jpg, /content/pano.zip and /content/eyes.zip. The captures are the driver eye at +1.50 m and lateral +0.32 m without a vehicle obscuring the road. For a quick sample use `bash tools/maps/deosai/capture.sh eyes --quick --at=986,2220,3068,4235`. Archive or clear old frames in /content/eyes before comparing runs. Do not copy Godot-generated imports, LOOK materials or compiled caches back over a collaborator's work.

The optical scenes are pinned in summer.py. Earth Search provides the catalog, and the public Copernicus COGs and Overpass provide the other inputs. OSM is a live snapshot. Re-running on a newer road survey may change the very thin background road tint and the comparison figures. Inputs and output attribution are in docs/credits/deosai-land.md. See docs/maps/deosai.md for site coordinates, the comparison and the material masks.
