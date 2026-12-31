"""Draws the plant atlas game/props/nature/scrub.png: grey-green cushion shrub, dry thorn shrub, bunch grass, wind-bent tree.
Fine twigs and small leaves, lit from above, dark inside. Run locally: python tools/track/plants.py"""
from math import sin, cos
from random import Random
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np

rng = Random(41)
u = rng.uniform
N = 1536
atlas = Image.new("RGBA", (N * 2, N * 2))


def tone(c, light):
    return tuple(max(0, min(255, int(v * light))) for v in c) + (255,)


for tile in range(4):
    im = Image.new("RGBA", (N, N))
    pen = ImageDraw.Draw(im)
    top = [.66, .60, .98, .95][tile] * N

    def lit(y, depth):
        """Higher and nearer to the outside is brighter."""
        return (.42 + .75 * min(1., (N - y) / top)) * (.62 + .5 * depth) * u(.86, 1.12)

    def twig(x, y, a, length, width, order, depth, bark, leaf, density):
        steps = 6
        for i in range(steps):
            a += u(-.16, .16) - .02 * a
            nx, ny = x + length / steps * sin(a), y - length / steps * cos(a)
            w = max(1, round(width * (1 - .1 * i)))
            pen.line((x, y, nx, ny), tone(bark, lit(ny, depth)), w)
            if w > 5:
                pen.line((x - w * .3, y, nx - w * .3, ny), tone(bark, 1.35 * lit(ny, depth)), max(1, w // 4))
            x, y = nx, ny
            if order and i:
                for _ in range(2 if order < 2 else 1):
                    twig(x, y, a + u(.25, .85) * rng.choice((-1, 1)), length * u(.35, .6), width * .55, order - 1, depth, bark, leaf, density)
            if order <= 1 and leaf:
                for _ in range(density):
                    b = a + u(-1.2, 1.2)
                    l, t = u(7, 17), u(2.2, 4.4)
                    px, py = x + u(-9, 9), y + u(-9, 9)
                    c = leaf[rng.randrange(len(leaf))]
                    ex, ey = px + l * sin(b), py - l * cos(b)
                    mx, my = (px + ex) / 2, (py + ey) / 2
                    pen.polygon((px, py, mx + t * cos(b), my + t * sin(b), ex, ey, mx - t * cos(b), my - t * sin(b)), tone(c, 1.12 * lit(ey, depth)))

    def blades(count, spread, low, high, colours, width):
        for j in range(count):
            depth = j / count
            x, y, a = N / 2 + rng.gauss(0, spread), N - 6, u(-1.0, 1.0) * (.35 + .65 * rng.random())
            length, seed = u(low, high), rng.random() < .1
            c = colours[rng.randrange(len(colours))]
            for k in range(14):
                a += (.055 if a > 0 else -.055) * (.35 if seed else 1.) * (.4 + k / 9)
                nx, ny = x + length / 14 * sin(a), y - length / 14 * cos(a)
                pen.line((x, y, nx, ny), tone(c, (.38 + .055 * k) * (.75 + .4 * depth) * u(.93, 1.07)), max(1, round(width * (1 - k / 17))))
                x, y = nx, ny
            if seed:
                for k in range(16):
                    pen.line((x, y, x + u(3, 13) * rng.choice((-1, 1)), y - u(8, 22)), tone((206, 180, 132), u(.75, 1.05)), 3)
                    x, y = x + 5 * sin(a), y - 5 * cos(a)

    if tile == 0:
        sage = [(118, 122, 88), (134, 134, 100), (104, 104, 74), (150, 142, 104)]
        for j in range(56):
            a = u(-1.25, 1.25)
            twig(N / 2 + u(-190, 190), N - 6, a, u(480, 860) * (1 - .22 * abs(a)), u(6, 13), 2, j / 56, (112, 94, 70), sage, 5)
        blades(90, 230, 90, 260, [(176, 156, 112), (150, 130, 92)], 5)
    elif tile == 1:
        for j in range(34):
            a = u(-1.2, 1.2)
            twig(N / 2 + u(-130, 130), N - 6, a, u(420, 820) * (1 - .2 * abs(a)), u(5, 11), 2, j / 34, (142, 122, 96), [(160, 142, 104), (132, 118, 84)], 1)
        blades(60, 200, 80, 220, [(186, 164, 120)], 5)
    elif tile == 2:
        blades(620, 95, 420, 1250, [(206, 184, 134), (188, 164, 114), (168, 150, 104), (150, 142, 96)], 6)
    else:
        twig(N * .5, N - 6, .16, 640, 46, 3, .8, (96, 78, 58), [(122, 120, 78), (146, 132, 88)], 3)
        twig(N * .54, N * .74, -.45, 520, 24, 3, .6, (96, 78, 58), [(122, 120, 78), (146, 132, 88)], 3)

    box = im.getbbox()
    plant = im.crop(box).resize((int(N * .96), int(N * .96)), Image.Resampling.LANCZOS)
    atlas.paste(plant, ((tile % 2) * N + int(N * .02), (tile // 2) * N + int(N * .028)))

small = atlas.resize((1024, 1024), Image.Resampling.LANCZOS)
# Bleed colour under the transparent pixels, so that small mip levels do not get dark edges.
a = np.asarray(small).astype(np.float32)
for t in range(4):
    s = np.s_[(t // 2) * 512:(t // 2 + 1) * 512, (t % 2) * 512:(t % 2 + 1) * 512]
    p = a[s]
    w = p[..., 3:] / 255
    mean = (p[..., :3] * w).sum((0, 1)) / w.sum()
    p[..., :3] = np.where(w > .02, p[..., :3], mean)
    print(t, "cover %.3f" % w.mean(), mean.round())
Image.fromarray(a.astype(np.uint8)).save(Path("game/props/nature/scrub.png"), optimize=True)
