#!/bin/bash
# Run inside rig.py sh after syncing a complete roads/terrain bake.
# With the original terrain pipeline cache available pass --cache for raw NDVI.
# Source data: data/raw/osm.json and overture.parquet (incl temporal_m).
set -euo pipefail
cd /content/p
bake=(--headless --path game --quit-after 2000 -s)
mode=(--from-bake)
if [[ ${1:-} == --cache ]]; then mode=(); fi
/content/godot "${bake[@]}" res://landmarks/bake.gd -- --update-clearings
if [[ ${1:-} == --sites-only ]]; then
    cd game
    zip -q0 /content/sites.zip landmarks/clearings.json landmarks/*.res landmarks/*.scn \
        -x 'landmarks/kharpocho*' 'landmarks/fort_far.res'
    exit
fi
python -u tools/pipeline/05_city.py "${mode[@]}"
python tools/assets/objects/map_objects.py --mask-only
/content/godot "${bake[@]}" res://tests/test_props.gd

# Transfer these files together so the geometry, exclusions, collisions and
# tile offsets all refer to the same road and elevation data.
cd game
zip -q0 /content/town.zip world_data/city* world_data/flora* props/nature/exclude.bin props/street/plots.json \
    landmarks/clearings.json landmarks/*.res landmarks/*.scn \
    -x 'landmarks/kharpocho*' 'landmarks/fort_far.res'
