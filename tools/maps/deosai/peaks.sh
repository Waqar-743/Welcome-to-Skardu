#!/bin/bash
# Refresh only the high mountain backdrop on an existing bake, then check the bearings.
set -eu
pip -q install rasterio pyproj
python tools/maps/deosai/fetch.py --dem-only
python tools/maps/deosai/horizon.py
python tools/maps/deosai/views.py >/content/peaks.txt
grep '^2220 ' /content/peaks.txt
zip -q0 /content/peaks.zip game/maps/deosai/horizon.bin
