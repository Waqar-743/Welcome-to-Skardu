set -eu
export DISPLAY=:9 VGL_LOGO=0
mkdir -p /content/round2
render(){
    timeout 130 env LD_LIBRARY_PATH=/usr/lib64-nvidia:${LD_LIBRARY_PATH:-} vglrun -d egl0 /content/godot --path game --audio-driver Dummy --resolution 1366x768 -s "../tools/event/$1.gd"
}
render review > /content/round2/stats.log 2>&1 || true
head -55 /content/round2/stats.log
render gallery > /content/round2/photos.log 2>&1 || true
head -45 /content/round2/photos.log
cd /content/round2
python - <<'PY'
from PIL import Image
from pathlib import Path
files=sorted(Path('.').glob('*.jpg'))
for i in range(0,len(files),6):
    group=files[i:i+6]
    sheet=Image.new('RGB',(1600,450*((len(group)+1)//2)))
    for j,path in enumerate(group):sheet.paste(Image.open(path).resize((800,450)),((j%2)*800,(j//2)*450))
    sheet.save('check%d.jpeg'%(i//6),quality=90)
PY
zip -q /content/gallery.zip *.jpg *.jpeg *.log
