"""Compare full-frame sRGB distributions, e.g. python exposure.py data/ref/bazaar_0[012].jpg /content/street*/start.jpg"""
from pathlib import Path
import sys

import numpy as np
from PIL import Image


def describe(path):
    with Image.open(path) as image:
        rgb = np.asarray(image.convert("RGB"), dtype=np.float32)
    y = rgb @ np.array([.2126, .7152, .0722], np.float32)
    hist = np.histogram(y, bins=8, range=(0, 256))[0] * 100 / y.size
    pct = np.percentile(y, [5, 50, 95, 99.9])
    chroma = np.ptp(rgb, axis=2).mean()
    print(Path(path).parent.name, Path(path).name,
          "Y% [0:32:256]", hist.round(1), "p05/50/95/99.9", pct.round(1),
          "Y>=254%", round(float((y>=254).mean()*100),3),
          "RGB", rgb.mean((0, 1)).round(1), "mean chroma", round(float(chroma), 1))


if __name__ == "__main__":
    for photo in sys.argv[1:]:
        describe(photo)
