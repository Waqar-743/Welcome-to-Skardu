"""Run on Colab with numpy, scipy and Pillow. No input images.
Eight tufts of silt and a clod with loose grit. RG store the projected
surface normal, B the column density.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

SIZE = 168
rng = np.random.default_rng(5217)
y, x = np.mgrid[-1:1:complex(SIZE), -1:1:complex(SIZE)]


def turbulence(frequency, octaves):
    total = np.zeros_like(x)
    for octave in range(octaves):
        grid = frequency << octave
        noise = rng.standard_normal((grid, grid))
        total += map_coordinates(noise, [(y+1)*grid/2, (x+1)*grid/2],
                                 mode='grid-wrap', order=3) * .57**octave
    return total


def puff():
    # Fold little eddies into the boundary, then integrate a swarm of soft
    # spheres along the viewing ray. Keep a gutter even on the coarse mips.
    u = x + .068*turbulence(5, 5)
    v = y + .068*turbulence(5, 5)
    column = np.zeros_like(x)
    for _ in range(6):
        cx, cy = rng.uniform(-.35, .35, 2)
        for index in range(10):
            a, b = (cx, cy) if not index else (cx, cy) + rng.normal(0, .166, 2)
            radius = rng.uniform(.28, .45) if not index else rng.uniform(.105, .29)
            d = ((u-a)**2 + (v-b)**2) / radius**2
            column += np.maximum(1.-d, 0.)**1.6 * radius
    smoke = turbulence(6, 5)
    edge = np.clip(4.6*(.92-np.maximum(abs(x), abs(y))), 0., 1.)
    halo = gaussian_filter(column, 9)
    mass = (1. - np.exp(-(column+.45*halo) * (2.6 + .61*smoke))) * edge**2 * (3.-2.*edge)
    mass = np.clip(mass * (.89+.14*smoke+.075*turbulence(24, 3)), 0., 1.)
    # Large-scale depth supplies the underside. Smaller curls catch the rim.
    height = .8*gaussian_filter(column, 9) + .52*gaussian_filter(mass, 3) + .13*mass
    dy, dx = np.gradient(height)
    inv = 1./np.sqrt(dx*dx+dy*dy+.033**2)
    return np.stack([.5-.5*dx*inv, .5-.5*dy*inv, mass], axis=-1)


def gravel():
    # Four small clusters in the ninth tile. The central lump is torn
    # into an irregular shape with just a few smaller chips around it.
    mass = np.zeros_like(x)
    rock = turbulence(23, 3)
    for cx, cy in ((.5, .5), (-.5, .5), (.5, -.5), (-.5, -.5)):
        for j in range(rng.integers(4, 11)):
            a, b = rng.uniform(-.32, .32, 2) if j else (0., 0.)
            radius = rng.uniform(.017, .042) if j else rng.uniform(.05, .087)
            r = np.hypot((x-cx-a)*.81, y-cy-b) / radius
            mass = np.maximum(mass, np.clip(4.3*(1.-r)+.91*rock, 0., 1.))
    dy, dx = np.gradient(gaussian_filter(mass, 1))
    return np.stack([.5-1.25*dx, .5-1.25*dy, mass], axis=-1).clip(0., 1.)


tiles = [puff() for _ in range(8)] + [gravel()]
data = np.vstack([np.hstack(tiles[i:i+3]) for i in range(0, 9, 3)])
texture = Image.fromarray(np.rint(data*255).astype(np.uint8))
out = Path(__file__).with_name('smoke.webp')
texture.save(out, quality=94, method=6)
assert out.stat().st_size < 150000
print(out, texture.size, out.stat().st_size)

