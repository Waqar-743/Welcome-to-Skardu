"""python tools/web/startup.py OUT: lists sudden changes in the film of startup.mjs, and flashes that jump away and back."""
import pathlib, sys
import numpy as np
from PIL import Image
d = pathlib.Path(sys.argv[1]); names = sorted(p for p in d.glob("[0-9]*.jpg"))
a = [np.asarray(Image.open(p).convert("RGB").resize((80, 45)), np.float32) for p in names]
flash = 0
for i in range(1, len(a)):
    step = np.abs(a[i] - a[i-1]).mean()
    if step < 9: continue
    back = i + 1 < len(a) and min(np.abs(a[j] - a[i-1]).mean() for j in range(i+1, min(i+8, len(a)))) < step * .45
    flash += back
    print(f"{names[i].name}  jump {step:5.1f}  light {a[i-1].mean():.0f}->{a[i].mean():.0f}{'  FLASH' if back else ''}")
print(len(a), "frames, flashes:", flash)
