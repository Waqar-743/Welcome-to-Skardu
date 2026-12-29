# Slow pictures on a runtime without a GPU. stdin: name|flags, one per line. Result: /content/sf.jpg
export DISPLAY=:9; (pgrep Xvfb >/dev/null || (nohup Xvfb :9 -screen 0 1920x1080x24 +extension GLX >/dev/null 2>&1 &)); sleep 1; cd /content/p; mkdir -p /content/sf; rm -f /content/sf/* /content/sf.jpg
while IFS="|" read k f; do [ -z "$k" ] && continue; timeout 300 /content/godot --path game --audio-driver Dummy --resolution 1280x720 -- $f --wait=${W:-8} --out=/content/sf/$k.png </dev/null 2>&1 | grep -E "SHOT|SCRIPT|SHADER|ERROR" | head -4; done
cd /content/sf; python3 -c "
import glob
from PIL import Image
f=sorted(glob.glob('*.png'));o=Image.new('RGB',(1920,540*((len(f)+1)//2)))
for i,k in enumerate(f): o.paste(Image.open(k).convert('RGB').resize((960,540)),(i%2*960,i//2*540))
o.save('/content/sf.jpg',quality=88)"; echo ALLDONE
