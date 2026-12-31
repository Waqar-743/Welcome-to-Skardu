#!/bin/bash
# bash tools/sheet.sh a b c d : joins build/shots/<name>.png into build/shots/sheet.jpg
cd "$(dirname "$0")/.."
if [[ -z $PYTHON ]]; then
  PYTHON=$HOME/tools/skardu-py/Scripts/python.exe
  [[ -x $PYTHON ]] || PYTHON=$(command -v python3 || command -v python)
fi
[[ -n $PYTHON ]] || { echo "Set PYTHON to Python 3 with Pillow." >&2; exit 1; }
"$PYTHON" - "$@" <<'P'
import sys
from PIL import Image
n=sys.argv[1:]; o=Image.new('RGB',(1920,540*((len(n)+1)//2)))
for i,k in enumerate(n): o.paste(Image.open(f'build/shots/{k}.png').convert('RGB').resize((960,540)),(i%2*960,i//2*540))
o.save('build/shots/sheet.jpg',quality=88)
P
