set -e
export GODOT_SILENCE_ROOT_WARNING=1
# On the Colab workstation, use "before" on the original assets. "detail"
# renders just the close-ups after each bake. "after" also captures motion.
case "$1" in
  before|after|detail)
    export DISPLAY=:9
    pgrep Xvfb >/dev/null || (nohup Xvfb :9 -screen 0 1920x1080x24 +extension GLX >/dev/null 2>&1 &)
    label=${2:-$1}
    out=/content/$label
    mkdir -p /content/review "$out"
    capture(){
      local size=$1 log=$out/$2.log
      shift 2
      timeout 900 /content/godot --path game --audio-driver Dummy --resolution "$size" --fixed-fps 30 -s "../tools/cars/$@" >"$log" 2>&1 || { tail -40 "$log"; exit 1; }
      grep -Ei "rror|triangles|km/h|Device" "$log" | head -32
      if grep -qiE "script error|shader error" "$log"; then exit 1; fi
    }
    capture 960x540 detail photos.gd -- --detail
    if [ "$1" = after ] || [ "$label" = r3 ]; then
      capture 960x540 names photos.gd -- --names
    fi
    if [ "$1" != detail ]; then
      capture 800x450 count count.gd
      capture 800x450 dress dress.gd
    fi
    if [ "$1" = after ]; then
      capture 640x360 motion photos.gd -- --motion
      capture 1280x720 driver photos.gd -- --driver
      capture 1280x720 pilot pilot_shots.gd
      python3 tools/cars/pilot.py --sheet
      mkdir -p "$out/pilot"
      cp /content/pilot/*.jpg "$out/pilot/"
    fi
    mv /content/review/*.jpg "$out"
    cd "$out"
    python3 - <<'PY'
from PIL import Image
from pathlib import Path
def sheet(name,files,n,w=480):
    if not Path(files[0]+'.jpg').exists():return
    h=w*9//16
    im=Image.new('RGB',(n*w,h*((len(files)+n-1)//n)))
    for i,f in enumerate(files):
        with Image.open(f+'.jpg') as pic:
            im.paste(pic.resize((w,h),Image.Resampling.LANCZOS),(i%n*w,i//n*h))
    im.save(name+'.jpg',quality=94)
sheet('dress_sheet',[car+'_'+shot for car in ['jeep','wagon','pickup','compact']
      for shot in ['clear_front','clear_side','clear_rear','clear_over','rain_front','snow_low']],3)
sheet('names_sheet',[car+'_name_'+s for car in ['jeep','wagon','pickup','compact']
      for s in ['-1','1','0']],3,560)
for mode in ['clear','rain','snow','finish']:
    sheet(mode+'_sheet',['jeep_'+mode+'_'+s for s in ['wheel','door','corner','tailgate']],2,800)
for view in ['chase','bonnet','trackside','low','side','wheel','rear','drone']:
    sheet(view+'_motion',[view+'_%02d'%i for i in range(10)],2,448)
PY
    cd /content
    zip -0qr "$label.zip" "$label"
    exit 0
    ;;
esac
python3 -B tools/cars/check.py
/content/blender/blender -b --python-exit-code 1 -P tools/cars/build.py
python3 tools/cars/pilot.py
/content/godot --headless --path game --import > /content/import.log 2>&1
for script in pack pilot_pack; do
  /content/godot --headless --path game -s "../tools/cars/$script.gd"
done
cd game/vehicles
test $(( $(stat -c%s wear.jpg) + $(stat -c%s pilot.webp) )) -le 2260792
zip -q /content/baked.zip {jeep,compact,pickup,wagon,tyre}{,_lod}.res cabin*.res wear.jpg pilot{,_stand}.res pilot.webp
