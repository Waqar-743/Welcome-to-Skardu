#!/bin/bash
# survey.sh folder map widthxheight comma-separated-snapshots [--high] [--passes=N]
set -eu
export DISPLAY=:9 VGL_LOGO=0 GODOT_SILENCE_ROOT_WARNING=1
out="/content/$1"
mkdir -p "$out"
launch=()
if command -v nvidia-smi >/dev/null; then
    export LD_LIBRARY_PATH=/usr/lib64-nvidia
    launch=(vglrun -d egl0)
else
    export LIBGL_ALWAYS_SOFTWARE=1
fi
folder=$1 map=$2 size=$3 shots=$4
shift 4
timeout 900 "${launch[@]}" /content/godot --path game --audio-driver Dummy --fixed-fps 30 --resolution "$size" \
    -s /content/p/tools/look/survey.gd -- --map="$map" --folder="$folder" --photos="$shots" "$@" >"$out/log" 2>&1 || tail -100 "$out/log"
grep -iaE 'Device|SHOT |CHECK |error|at:|SCRIPT|warning' "$out/log" | head -72
cd "$out"
zip -q0 /content/"$folder".zip *
