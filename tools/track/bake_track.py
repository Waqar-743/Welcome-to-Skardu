"""Bakes the race area: a 2 m height grid cut from the real 8 m map, wind-shaped dunes, and the 5 km piste carved into it.
Run: python tools/track/bake_track.py        Writes game/world_data/rally_{height,mask}.bin and rally.json, preview in build/track.png
"""
import json, pathlib, sys, zlib
import numpy as np
from scipy import ndimage as nd
from scipy.interpolate import splprep, splev
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw
R = pathlib.Path(__file__).resolve().parents[2]; W = R / "game/world_data"
X0, Z0, SIZE, CELL = 2816.0, -5120.0, 3072.0, 2.0; N = int(SIZE / CELL) + 1; LENGTH = 5000.0; HALF_W = 5.0
H8 = np.frombuffer(zlib.decompress((W / "height.bin").read_bytes()), np.float32).reshape(2049, 2049)
gx, gz = np.meshgrid(X0 + np.arange(N) * CELL, Z0 + np.arange(N) * CELL)
u, v = (gx + 8192) / 8, (gz + 8192) / 8
smooth = nd.map_coordinates(H8.astype(np.float64), [v, u], order=3, mode="nearest").astype(np.float32)
# exactly the coarse triangles at the rim, so the two grids meet without a step
j, i = np.minimum(u.astype(int), 2047), np.minimum(v.astype(int), 2047); a, b = u - j, v - i
lo = H8[i, j] + (H8[i, j + 1] - H8[i, j]) * a + (H8[i + 1, j] - H8[i, j]) * b
hi = H8[i + 1, j + 1] + (H8[i + 1, j] - H8[i + 1, j + 1]) * (1 - a) + (H8[i, j + 1] - H8[i + 1, j + 1]) * (1 - b)
tri = np.where(a + b < 1, lo, hi)
rim = np.minimum.reduce([gx - X0, X0 + SIZE - gx, gz - Z0, Z0 + SIZE - gz]); k = np.clip(rim / 48, 0, 1); k = k * k * (3 - 2 * k)
rng = np.random.default_rng(75)
def noise(m): s = nd.gaussian_filter(rng.standard_normal((N, N)), m / CELL, mode="wrap"); return (s / s.std()).astype(np.float32)
sp = np.asarray(Image.open(W / "splat.png")).astype(np.float32) / 255
sand = nd.map_coordinates(sp[..., 1], [v - .5, u - .5], order=1, mode="nearest"); water = nd.map_coordinates(sp[..., 3], [v - .5, u - .5], order=1, mode="nearest")
slope = np.hypot(*np.gradient(nd.gaussian_filter(smooth, 6), CELL))
# --- dunes: the old bake's dune field is kept in place, reshaped with a long windward back and a steep lee face
def blob(x, z, rx, rz): return np.exp(-(((gx - x) / rx) ** 2 + ((gz - z) / rz) ** 2) ** 1.6)
field = np.clip(blob(4600, -4270, 560, 500) + .60 * blob(4350, -3820, 360, 320) + .30 * blob(3500, -4450, 420, 330) + .30 * blob(4850, -2850, 330, 230), 0, 1) * np.clip(1 - (slope - .20) / .2, 0, 1)
field = nd.gaussian_filter(field, 6); base = smooth * (1 - field) + nd.gaussian_filter(smooth, 14) * field      # remove the old 8 m dunes there
wind = np.array([.86, .51]); d1 = gx * wind[0] + gz * wind[1]; d2 = -gx * wind[1] + gz * wind[0]
def ridge(wave, bend, amp):                                                                        # asymmetric crest, broken along its length
    p = (d1 + bend * noise(130) + 26 * np.sin(d2 / 97 + noise(260) * .7)) / wave; f = p - np.floor(p); c = .76
    s = np.where(f < c, .5 - .5 * np.cos(np.pi * f / c), .5 + .5 * np.cos(np.pi * (f - c) / (1 - c)))
    return amp * (s ** 1.15) * np.clip(.62 + .34 * noise(75), .12, 1.25)
dunes = ridge(92, 17, 8.2) + ridge(37, 9, 1.25) + .28 * noise(9); dunes = nd.gaussian_filter(dunes, .7)
base = base + dunes.astype(np.float32) * field
flat = np.clip(1 - (slope - .12) / .15, 0, 1) * (water < .02)
base = base + flat * (.16 * noise(11) + .30 * noise(34)) * (1 - field) * np.clip(1 - water * 9, 0, 1)      # the plain is never table flat
# --- the piste
CTRL = [(4179,-2663),(4052,-2647),(3941,-2572),(3815,-2505),(3672,-2566),(3573,-2699),(3672,-2872),(3798,-2996),(3743,-3139),(3735,-3290),(3862,-3417),(3846,-3568),(3965,-3695),(4052,-3838),(4171,-3917),(4227,-4044),(4338,-4171),(4473,-4147),(4501,-4080),(4433,-4016),(4433,-3949),(4552,-3869),(4552,-3766),(4441,-3695),(4306,-3616),(4227,-3465),(4052,-3354),(3937,-3227),(4013,-3068),(4155,-3060),(4211,-2996),(4179,-2917),(4259,-2858),(4378,-2850),(4433,-2774),(4393,-2687),(4282,-2663)]   # world metres
ANCHOR = np.array([3672., -2566.])      # the cliff-top bend above the Indus stays put while the loop is scaled to its length
def curve(scale):
    c = np.array(CTRL, float); c = ANCHOR + (c - ANCHOR) * scale; c = np.vstack([c, c[:1]])
    t, _ = splprep(c.T, s=0, per=True); q = np.array(splev(np.linspace(0, 1, 40001), t)).T; l = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; return q, l
s0, s1 = .6, 1.4
for _ in range(40):
    s = (s0 + s1) / 2; q, l = curve(s); s0, s1 = (s, s1) if l[-1] < LENGTH else (s0, s)
print("scale", round(s, 3), "length", round(l[-1], 1))
STEP = 2.0; n = int(LENGTH / STEP); at = np.arange(n) * STEP; P = np.stack([np.interp(at, l, q[:, 0]), np.interp(at, l, q[:, 1])], 1)
T = np.roll(P, -1, 0) - np.roll(P, 1, 0); T /= np.hypot(*T.T)[:, None]; SIDE = np.stack([-T[:, 1], T[:, 0]], 1)   # to the driver's right (+X east, +Z south)
ang = np.unwrap(np.arctan2(T[:, 1], T[:, 0])); kap = nd.gaussian_filter1d((np.roll(ang, -1) - np.roll(ang, 1) + np.pi) % (2 * np.pi) - np.pi, 3, mode="wrap") / (2 * STEP)   # + turns right
def sample(g, p): return nd.map_coordinates(g, [(p[:, 1] - Z0) / CELL, (p[:, 0] - X0) / CELL], order=1)
raw = sample(nd.gaussian_filter(base, 2), P); f = sample(field, P)
prof = nd.gaussian_filter1d(raw, 6, mode="wrap") * f + nd.gaussian_filter1d(raw, 14, mode="wrap") * (1 - f)          # dunes keep their crests, the plain rolls
feature = np.zeros(n)                                                                                                # driving interest: crests, whoops, one jump
def bump(c, w, h): d = (at - c + LENGTH / 2) % LENGTH - LENGTH / 2; feature[:] += h * np.exp(-(d / w) ** 2)
for c, w, h in ((620, 13, 1.0), (1290, 15, 1.35), (1780, 17, 1.5), (3560, 14, 1.2), (4180, 12, 1.05)): bump(c, w, h)
for w0 in (980, 3860):
    m = (at > w0) & (at < w0 + 104); feature[m] += .30 * (1 - np.cos((at[m] - w0) / 13 * 2 * np.pi)) * .5 * np.minimum(1, np.minimum(at[m] - w0, w0 + 104 - at[m]) / 13)
prof += feature
for _ in range(400):                                                                                                 # nothing steeper than 27 %
    g = np.clip(np.roll(prof, -1) - prof, -.27 * STEP, .27 * STEP); e = prof + g - np.roll(prof, -1); prof += .25 * (-e + np.roll(e, 1))
bank = np.clip(kap * 5.0, -.11, .11); bank = nd.gaussian_filter1d(bank, 5, mode="wrap")
fine_t = np.arange(n * 4) / 4; idx = np.arange(n + 1) % n
def up(arr): return np.interp(fine_t, np.arange(n + 1), arr[idx])
Q = np.stack([up(P[:, 0]), up(P[:, 1])], 1); near = rim > 0; tree = cKDTree(Q); dist, who = tree.query(np.stack([gx.ravel(), gz.ravel()], 1))
dist, who = dist.reshape(N, N), who.reshape(N, N); hit = dist < 60; side_ = who; w_ = np.where(hit, who, 0)
sq = np.stack([up(SIDE[:, 0]), up(SIDE[:, 1])], 1); lat = np.where(hit, (gx - Q[w_, 0]) * sq[w_, 0] + (gz - Q[w_, 1]) * sq[w_, 1], 60.0); sg = np.sign((gx - Q[side_, 0]) * sq[side_, 0] + (gz - Q[side_, 1]) * sq[side_, 1]); lat = np.where(np.abs(lat) > 1e-3, sg * np.where(hit, dist, 60), 0)      # far ground keeps its side, so the sign never flips across the field
hp, bk, kp = up(prof)[w_], up(bank)[w_], up(kap)[w_]; al = np.abs(lat); out = np.clip(-np.sign(lat) * kp * 70, 0, 1)      # outside of a bend
road = hp - bk * np.clip(lat, -9, 9)
berm = (.22 + .75 * out) * np.exp(-((al - HALF_W - 2.2) / 1.7) ** 2)                                                        # sand thrown out by earlier cars
rut = -.10 * np.exp(-((al - 1.0) / .8) ** 2)
t = np.clip((al - HALF_W - 1.0) / 15, 0, 1); t = t * t * (3 - 2 * t); h = np.where(hit, (road + berm + rut) * (1 - t) + base * t, base)
# Cliff-top road: beyond the left shoulder the ground may not rise above a line down towards the river, so the water shows
cliff = np.interp(who / 4 * STEP, [415, 455, 640, 690], [0, 1, 1, 0]); left = np.where(sg < 0, dist, 0); limit = hp - .30 * np.maximum(left - 8.5, 0)
cut = nd.gaussian_filter(np.where((left > 8.5) & (left < 90) & hit, np.minimum(0, limit - h) * cliff, 0) * np.clip((90 - left) / 25, 0, 1), 1.2); h = h + cut
plaza = np.exp(-(((gx - P[0, 0] + 10) / 95) ** 2 + ((gz - P[0, 1] + 42) / 34) ** 2) ** 3); h = h * (1 - plaza * t) + (hp[0, 0] * 0 + prof[0]) * plaza * t        # level ground for the paddock and crowd
h = (tri * (1 - k) + h * k).astype(np.float32)
(W / "rally_height.bin").write_bytes(zlib.compress(h.tobytes(), 9))
kind = np.clip(np.maximum(field, sand), 0, 1); (W / "rally_mask.bin").write_bytes(zlib.compress(np.clip(lat, -60, 60).astype(np.float16).tobytes(), 9))      # signed metres from the centreline, + = right
ny, nx = np.gradient(h, CELL); l_ = np.sqrt(nx * nx + ny * ny + 1); open_ = np.clip(1 - np.maximum(0, nd.gaussian_filter(h, 7) - h) * .16 - np.maximum(0, nd.gaussian_filter(h, 2.5) - h) * .35, .35, 1)
surf = np.stack([-nx / l_ * .5 + .5, -ny / l_ * .5 + .5, open_, kind], -1); Image.fromarray((np.clip(surf, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(W / "rally_surface.png")      # normal.xz, openness, sand
pts = np.stack([P[:, 0], sample(h, P), P[:, 1]], 1); cps = [round(c * LENGTH / 10) for c in range(10)]
json.dump({"x0": X0, "z0": Z0, "size": SIZE, "cell": CELL, "n": N, "length": LENGTH, "step": STEP, "half_width": HALF_W, "checkpoints": cps, "points": np.round(pts, 3).tolist(), "curvature": np.round(kap, 5).tolist(), "sand": np.round(f, 2).tolist()}, open(W / "rally.json", "w"))
gr = np.diff(np.r_[prof, prof[:1]]) / STEP; print("grade max %.2f  height %.0f..%.0f  tightest radius %.0f m  over water %d  steepest ground %.2f" % (np.abs(gr).max(), prof.min(), prof.max(), 1 / np.abs(kap).max(), (sample(water, P) > .05).sum(), np.hypot(*np.gradient(h, CELL)).max()))
print("own-track gap min %.0f m" % min(np.hypot(*(P[i] - P[(i + np.arange(60, n - 60)) % n]).T).min() for i in range(0, n, 10)))
dy, dx = np.gradient(h, CELL); sh = np.clip(.55 + .9 * (-dx - .6 * dy), .05, 1.1)[..., None]; im = np.array([200, 178, 140]) * sh; im[water > .4] = (40, 110, 150); im[al < HALF_W] *= [1.15, .9, .7]
im = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(im)
for m in range(0, 5000, 250): x, z = P[int(m / STEP)]; d.text(((x - X0) / CELL + 6, (z - Z0) / CELL), str(m), fill=(200, 0, 0))
im.save(R / "build/track.png")
