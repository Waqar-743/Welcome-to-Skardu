"""Run on the terrain rig from /content/p. Compare the landscape alone across revisions."""
from pathlib import Path
import os
import subprocess
import sys
import time
from PIL import Image, ImageDraw, ImageFont
import numpy as np

os.environ.update(DISPLAY=":9", VGL_LOGO="0", LD_LIBRARY_PATH="/usr/lib64-nvidia:" + os.getenv("LD_LIBRARY_PATH", ""))
godot = ["vglrun", "-d", "egl0", "/content/godot", "--path", "game", "--audio-driver", "Dummy",
         "-s", "../tools/track/landscape.gd"]
software = not Path("/dev/nvidia0").exists()
if software:
    godot = godot[3:]

def run(args):
    start = time.monotonic()
    log = subprocess.run(godot + args, capture_output=True, text=True, timeout=980)
    if log.returncode or "ERROR:" in log.stderr or "ERROR:" in log.stdout:
        raise RuntimeError(log.stdout[-1000:] + log.stderr[-1800:])
    for line in log.stdout.splitlines():
        if line.startswith(("SHOT ", "BENCH ")):
            print(line, f"wall={time.monotonic()-start:.1f}s")

if __name__ == "__main__":
    name = sys.argv[1]
    if name == "bench":
        run((["--resolution","640x360"] if software else []) + ["--", "--bench", "--secs=30", "--quality=1"])
        sys.exit()
    root = Path("/content") / name
    root.mkdir(exist_ok=True)
    views = [("clear", s) for s in [0,330,1400,2130,2700,3600]]
    views.extend((w,s) for w in ["rain", "snow"] for s in [1000,2700])
    sheet = Image.new("RGB", (1920,2700))
    font = ImageFont.load_default(size=17)
    for i,(weather,s) in enumerate(views):
        if len(sys.argv)>2 and str(i) not in sys.argv[2:]:
            continue
        file = root / f"{weather}{s}.png"
        print(file.stem, end=" ")
        flags = ["--yaw=-60","--up=42","--pitch=-11"] if s == 330 else ["--up=1.4"]
        resolution = "960x540" if len(sys.argv) > 2 else "1600x900"
        wait = ".41" if len(sys.argv) > 2 else "1.5"
        run(["--resolution", resolution, "--", "--quality=1", f"--wait={wait}", f"--shot={s}",
             f"--weather={weather}", f"--out={file}", *flags])
        frame = Image.open(file).convert("RGB")
        data = np.asarray(frame.resize((1600,900)))
        def median(x):
            return np.median(data[720:850,x:x+180],axis=(0,1)).astype(int).tolist()
        print("L/C/R", median(15), median(710), median(1405))
        im = frame.resize((960,540),Image.Resampling.LANCZOS)
        draw = ImageDraw.Draw(im)
        draw.text((14,10),f"{name}   /   {weather}   {s} m", fill="white", stroke_fill="#28252b",stroke_width=2,font=font)
        sheet.paste(im, ((i%2)*960, (i//2)*540))
    sheet.save(root.with_suffix(".jpg"), quality=94, subsampling=0)
