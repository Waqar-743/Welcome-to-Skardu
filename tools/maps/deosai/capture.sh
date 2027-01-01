#!/bin/bash
# Run via rig.py sh inside /content/p on the LAND runtime.
set -eu
export DISPLAY=:9 VGL_LOGO=0
mkdir -p /content/eyes
opts=()
if command -v nvidia-smi >/dev/null && nvidia-smi -L | grep -q GPU; then
    export LD_LIBRARY_PATH=/usr/lib64-nvidia:${LD_LIBRARY_PATH:-}
    opts=(vglrun -d egl0)
else
    export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2
fi
mode=${1:-eyes}
shift || true
size=960x540
if [ "$mode" = cube ]; then size=768x768; fi
timeout 1080 "${opts[@]}" /content/godot --path game --audio-driver Dummy --fixed-fps 30 \
    --resolution "$size" -s /content/p/tools/maps/deosai/capture.gd \
    -- --map=deosai "--$mode" "$@" >"/content/$mode.log" 2>&1 || { tail -40 "/content/$mode.log"; exit 1; }
grep -aE 'ERROR|SHOT|WARNING|OpenGL' "/content/$mode.log" | tail -92
if [ "$mode" = cube ]; then
    python tools/maps/deosai/panorama.py
else
    (cd /content/eyes && zip -q0 /content/eyes.zip *.jpg)
fi
