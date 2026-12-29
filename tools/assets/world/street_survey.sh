#!/bin/bash
# rig.py sh 'bash tools/assets/world/street_survey.sh 1 start,shops,chowk'
# rig.py get /content/street1.zip build/bal-codex3/street1.zip
set -euo pipefail
cd "${SURVEY_ROOT:-/content/p}"
export DISPLAY=:9 VGL_LOGO=0 SURVEY_DIR="/content/street${1:-1}"
export VIEWS="${2:-start,walk,shops,bazaar,chowk,east,fort,trees}"
mkdir -p "$SURVEY_DIR"
render=()
clock=()
if [[ ${LIVE:-0} == 1 ]]; then clock=(--fixed-fps 60); fi
if nvidia-smi -L >/dev/null 2>&1; then
    export LD_LIBRARY_PATH="/usr/lib64-nvidia:${LD_LIBRARY_PATH:-}"
    render=(vglrun -d egl0)
else
    export LIBGL_ALWAYS_SOFTWARE=1
fi
timeout 600 "${render[@]}" /content/godot --path game --audio-driver Dummy "${clock[@]}" --resolution "${RES:-1366x768}" \
  --quit-after 2400 --script /content/p/tools/assets/world/street_survey.gd -- --fly --time=10 --quality=1 \
  > "$SURVEY_DIR/log" 2>&1 || { tail -50 "$SURVEY_DIR/log"; exit 1; }
grep -iE 'EYE |error|at:|device' "$SURVEY_DIR/log" | head -40 || true
if grep -Eq '(SCRIPT |SHADER )?ERROR:' "$SURVEY_DIR/log"; then exit 1; fi
cd "$SURVEY_DIR"
python3 - <<'PY'
from PIL import Image
import os
ims=[Image.open(n+'.jpg') for n in os.environ['VIEWS'].split(',') if os.path.isfile(n+'.jpg')]
assert ims
sheet=Image.new('RGB',(1600,450*((len(ims)+1)//2)))
for i,im in enumerate(ims):
    sheet.paste(im.resize((800,450),Image.Resampling.LANCZOS),(i%2*800,i//2*450))
sheet.save('sheet.jpg',quality=93)
PY
zip -q0 "$SURVEY_DIR.zip" *.jpg log
