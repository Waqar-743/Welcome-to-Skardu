# People

Run from the repository root on the assigned Colab rig after the project sync.
The CC0 head textures are in the MakeHuman system pack. The motion archive is the original 100STYLE v1 BVH download. Both are build inputs only. See the people section in [CREDITS.md](../../../docs/CREDITS.md).

```sh
mkdir -p build
pip install fast-simplification numpy scipy pillow opencv-python-headless
curl -fLsS https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip -o build/skins.zip
curl -fLsS https://zenodo.org/records/8127870/files/100STYLE.zip -o build/moves.zip
python tools/assets/people/motion.py
python tools/assets/people/model.py
/content/godot --headless --path game --import
/content/godot --headless --path game --quit-after 2000 -s ../tools/assets/people/pack.gd
/content/godot --headless --path game --quit-after 2000 -s res://props/tools/bake_skin.gd
```

Use `--geometry` on model.py to reuse existing textures when the UVs have not changed. Only the baked meshes should ship. The first digit of each person file is the style. The second is 0 for close, 1 for mid-distance, or 2 for distant. Style 0 is the player and only has the close mesh.

The wool shader handles posing on a single surface. Negative U identifies trim and hands, 0–1 is fabric, 2–3 is the portrait atlas, and 4–5 gives corneal coordinates. All 15 joint indices must match the order in rider.gd. The wrist indices are assigned by bake_skin.gd after simplification. See [RIG.md](../../../docs/RIG.md).

For a geometry pass without access to the motion archive use `model.py --geometry`, then `pack.gd -- --geometry` and the usual skin bake. Run `PYTHONPATH=tools/assets/people python -c 'from pathlib import Path; import textiles; textiles.bake(Path("game/props/characters"))'` first if the sewing patterns changed.

Run `test_actors.gd` and the `stride_test.gd`, `speech_test.gd` and `bench.gd` scripts using the same headless command. For comparison shots use the rig's graphical Godot command with `--resolution 1440x810 --quit-after 1500 -s ../tools/assets/people/street.gd -- --fly --quality=1 --time=10 --round=5`. It stages the actors in the running game's bazaar and writes JPEGs and render counters.
