"""Run from the repo root on the rig. Only inputs are Plex and the dimensions below.
Distances in mm, +Y up, -Z forward. Mesh sections are sampled from left to right.
"""
from math import cos, sin, pi, tau, exp
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path("/content")
WEAR = Path("game/vehicles/pilot.webp")
WHITE, SLATE, ORANGE, CREAM, INK = "ffffff", "48515a", "c45832", "f7dfac", "222930"
CLOTH, SKIN, LOCK, PATCH = 0, 1, 2, 3

# Jaw to crown. Height, half width, front and rear planes, bridge projection.
PROFILE = [
    (-114, 15, -80, -39, 0), (-110, 31, -89, -21, 0),
    (-100, 44, -92, 0, 0), (-89, 54, -91, 15, 0),
    (-79, 59, -87, 32, 0), (-72, 62, -91, 44, 0),
    (-68, 63, -90, 49, 0), (-63, 64, -92, 56, 0),
    (-55, 66, -89, 64, 1), (-49, 68, -87, 69, 6),
    (-44, 69, -86, 73, 20), (-38, 70, -86, 77, 24),
    (-31, 72, -85, 82, 23), (-17, 75, -84, 89, 16),
    (-9, 76, -83, 93, 11), (-6, 76, -82, 94, 10),
    (-4, 76, -82, 94, 9), (-2, 76, -82, 94, 8),
    (2, 76, -82, 95, 7), (5, 76, -83, 95, 6),
    (8, 76, -84, 95, 5), (14, 75, -88, 96, 3),
    (24, 75, -87, 96, 0), (42, 74, -83, 93, 0),
    (62, 72, -78, 86, 0), (84, 61, -61, 69, 0),
    (99, 44, -41, 53, 0), (109, 12, -10, 24, 0)
]
ANGLES = [0, .075, .145, .22, .30, .415, .54, .68, .84, 1.04, 1.25, 1.47, 1.71, 2.02, 2.38, 2.76, pi]


def atlas():
    rng = np.random.default_rng(17)
    canvas = Image.new("RGB", (1024, 1024), "#e7e3df")
    v, u = np.mgrid[:720, :720].astype(np.float32)
    a, y = abs(u - 360) / 173, 130 - v / 2.9
    x = np.sin(np.minimum(a, pi / 2)) * np.interp(y, *np.array(PROFILE).T[:2])
    rgb = np.full((*x.shape, 3), [199, 139, 101], dtype=np.float32)

    def mix(color, amount):
        rgb[:] += (np.array(color) - rgb) * np.clip(amount, 0, 1)[..., None]

    def spot(cx, cy, w, h):
        return np.exp(-((x - cx) / w)**2 - ((y - cy) / h)**2)

    def edge(distance, width=1):
        return np.clip(.5 + distance / width, 0, 1)

    # Warm planes, lid and brow occlusion, soft reflected colour.
    mix([237, 174, 125], .46 * spot(0, 26, 58, 74))
    mix([127, 65, 55], .4 * edge(a - 1, 1.3) + .53 * spot(31, 0, 22, 13))
    mix([215, 123, 93], .39 * spot(45, -25, 15, 16))
    mix([254, 186, 143], .45 * spot(34, -17, 22, 6) + .43 * spot(1, -23, 6, 24))
    mix([125, 61, 42], .32 * spot(13, -29, 6, 16) + .47 * spot(4, -48, 17, 4))
    mix([67, 35, 31], .96 * spot(10, -45 + .15 * x, 5, 1.7))
    mix([255, 210, 162], .43 * spot(2,-36,7,4))
    mix([104, 47, 35], .47 * spot(18, -41, 1.5, 4))
    # Almond aperture, chestnut iris, pupil and two small catchlights.
    t = (x - 31) / 15.6
    arch = np.maximum(0, 1 - t*t)**.8
    mid = -2 + 1.1 * t
    top, bottom = mid + 4.1 * arch, mid - 3.45 * arch
    reach = edge(1 - abs(t), .06)
    aperture = reach * edge(top - y) * edge(y - bottom)
    mix([98, 51, 40], reach * .63 * np.exp(-((y - top - 3.2) / .9)**2))
    mix([255, 186, 134], reach * .45 * np.exp(-((y - bottom + 1) / 1.2)**2))
    mix([179, 151, 131], aperture * (.69 + .29*arch))
    r = np.hypot(x - 30, y + 1.7)
    mix([39, 23, 20], aperture * edge(6.1 - r))
    mix([107, 64, 42], aperture * edge(5 - r) * edge(-1 - y, 5))
    mix([14, 11, 15], aperture * edge(3.6 - r))
    mix([50, 26, 24], reach * .66 * np.exp(-((top - y) / 1.9)**2))
    mix([231, 211, 183], aperture * spot(30 + np.sign(u - 360) * 2, .1, .94, .97))
    mix([42, 24, 23], reach * np.exp(-((top - y) / 1.12)**2))
    noise = rng.normal(size=x.shape)
    brow = 15.9 + .055 * (x - 24) - .029 * np.maximum(x - 37, 0)**2
    mix([37, 26, 26], edge(1 - ((x - 32) / 23)**4 - ((y - brow) / 4.8)**2 + .17*noise, .64))
    line = -68 - .001 * x*x - 1.1 * np.exp(-(x/5)**2)
    lip = edge(1 - (x / 26)**2 - ((y - line) / 6.2)**2, .4)
    mix([154, 74, 62], lip)
    mix([213, 117, 99], lip * spot(6, -72, 21, 3.8))
    mix([75, 34, 31], edge(26 - x, 3) * np.exp(-((y - line) / 1.22)**2))
    # Tapered cheek growth, heavier below the jaw. Deterministic grain.
    fuzz = rng.normal(size=x.shape)
    grain = .15*noise + .12*(fuzz + np.roll(fuzz, 2, 0))
    jaw = -104 + 21 * a*a
    density = .27 * edge(jaw + 32 - y, 19) + .85 * edge(jaw - y, 14)
    density += .4 * edge(a - 1.12, .36) + .24 * spot(3, -85, 10, 9)
    growth = edge(-67 + 34 * a**2 - y + noise, 8) * edge(1.94 - a, .35)
    growth *= (1 - lip) * edge(x - 23 + np.maximum(0, -y - 74)*1.6, 8)
    mix([25, 21, 23], growth * (density + grain + .45*edge(-99-y, 8)))
    mix([24, 21, 24], edge(a-1.22+.02*noise, .25)*edge(y+23+1.5*noise, 18))
    mix([30, 24, 25], edge(y-20+20*(a-1), 16)*edge(a-1.14+.02*noise, .19))
    moustache = -57 - .009*x*x + .5 * np.sin(x*.28)
    mix([32, 23, 22], edge(4.1 - abs(y - moustache) + noise, 3) * edge(27 - x, 5)
        * (.65 + .34*edge(x - 3, 3) + .12*noise))
    mix([39, 29, 26], .62 * spot(0, -82, 8, 4) * (1 + grain))
    # Feather the front locks onto the forehead, with shorter hairs at the temples.
    roots = 61 - 22*a*a + 2.1*np.sin(u*.063) + 1.4*np.cos(u*.13)
    clumps = np.random.default_rng(53).normal(0,1,750)
    roots += 2.8*np.sin(u*.032) + .95*np.cos(u*.21)
    tufts = 1.65*clumps[(u + 9 + 4*np.sin(y*.105+u*.04)).astype(int)] + .88*np.cos(u*1.34+y*.35)
    mix([43, 31, 30], edge(y - roots + tufts + noise, 13)*edge(a + .28, .45))
    mix([178, 85, 68], .18*spot(12,-37,11,8) + .14*spot(43,-26,18,10))
    canvas.paste(Image.fromarray(np.clip(rgb + noise[..., None]*3, 0, 255).astype("uint8")))
    # Strands follow the longitudinal UV of each clump.
    v, u = np.mgrid[:720, :296]
    shift = u + 2.4*np.sin(v*.025 + u*.043) + 1.4*np.cos(v*.052 + u*.04)
    fibres = rng.normal(0, 6, 320)[(shift + 6).astype(int)] + 4*np.cos(shift*.31) + 2*np.sin(shift*.79)
    fibres += 5*np.sin(shift*1.37) + 10*np.maximum(0, np.cos(shift*.146 + v*.015))**8
    hair = np.clip(np.array([34, 30, 32]) + fibres[..., None]*1.31, 9, 79).astype("uint8")
    canvas.paste(Image.fromarray(hair), (728, 0))
    v, u = np.mgrid[:152, :1024]
    twill = 231 + 9*np.sin((u + v)*2.2) + 6*np.sin((u - v)*1.56) + rng.normal(0, 4, u.shape)
    canvas.paste(Image.fromarray(twill.astype("uint8")).convert("RGB"), (0, 872))
    draw = ImageDraw.Draw(canvas)
    for i, (label, size, start, end) in enumerate([("WAQAR AHMED", 85, 0, 671), ("WAQAR", 82, 672, 1023)]):
        font = ImageFont.truetype("game/fonts/Plex.ttf", size)
        draw.rectangle((start, 720, end, 871), "#192532")
        draw.rounded_rectangle((start+12, 739, end-12, 853), 10, outline="#c97b47", width=4)
        l, t, r, b = draw.textbbox((0, 0), label, font=font)
        draw.text(((start+end-l-r)/2, (1592-t-b)/2), label, font=font,
                  fill="#fff1c9", stroke_width=1)
    canvas.save(WEAR, quality=92, method=6)
    print("atlas", WEAR.stat().st_size)
    assert WEAR.stat().st_size <= 300000


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def grid(rows, color, kind=CLOTH, uv=None, closed=False, reverse=False, shades=None):
    """Normals from centred differences. Clockwise triangles for Godot."""
    p = np.array(rows, dtype=float)
    h, w = p.shape[:2]
    du = np.gradient(p, axis=1)
    if closed:
        du[:, 0] = du[:, -1] = (p[:, 1] - p[:, -2])*.5
    dv = np.gradient(p, axis=0)
    n = unit(np.cross(du, dv)) * (-1 if reverse else 1)
    if uv is None:
        uv = np.stack(np.meshgrid(np.linspace(12, 1012, w), np.linspace(882, 1014, h)), axis=-1)
    # Godot converts spatial vertex colours from sRGB at draw time.
    rgb = np.array(list(bytes.fromhex(color))) / 255.
    colors = np.broadcast_to(rgb, (h, w, 3)).copy()
    if shades is not None:
        colors *= np.asarray(shades)[..., None]
    vertices = np.concatenate((p, n, colors, np.full((h, w, 1), kind/3), np.array(uv)/1024, unit(dv)), axis=2)
    indices = np.arange(h*w).reshape(h, w)[:-1, :-1].reshape(-1, 1)
    face = [0, w, 1, 1, w, w+1]
    if reverse:
        face.reverse()
    mesh.append(vertices.reshape(-1, 15)[indices + face].reshape(-1, 3, 15))


def rings(profile, color, count=14, kind=CLOTH, shades=None):
    # Rows of (x,y,z,rx,rz) from bottom to top.
    grid([[(x + rx*sin(t), y, z + rz*cos(t)) for t in np.linspace(0, tau, count+1)]
          for x, y, z, rx, rz in profile], color, kind, closed=True, shades=shades)


def cord(path, color, count=6, kind=CLOTH, axis=(1, 0, 0)):
    p = np.array(path, dtype=float)
    direction = unit(np.gradient(p[:, :3], axis=0))
    across = unit(np.cross(direction, axis))
    other = np.cross(across, direction)
    rows = [p[:, :3] + (across*cos(t) + other*sin(t))*p[:, 3:4] for t in np.linspace(0, tau, count+1)]
    uv = None
    if kind == LOCK:
        uv = np.stack(np.meshgrid(np.linspace(739, 1014, count+1), np.linspace(9, 705, len(p))), axis=-1)
    grid(np.swapaxes(rows, 0, 1), color, kind, uv, True, True)


def face():
    angles = [-t for t in ANGLES[:0:-1]] + ANGLES
    rows, uv = [], []
    for y, rx, front, back, nose in PROFILE:
        points, coords = [], []
        for a in angles:
            x = rx*sin(a)
            c = cos(a)
            z = front + (back-front)*.5*(1 - c)
            if c > 0:
                z -= 14*c*(1 - c*c)  # cheek plane
                # Lid roll over the recessed socket, tear trough and cheek pad.
                u = abs(x)
                t = (u-31)/15.6
                arch = max(0,1-t*t)**.8
                mid = -2 + 1.1*t
                z += 8*exp(-((u-31)/20)**2 - ((y-1)/12)**2)
                z -= 4*exp(-t*t - ((y-mid)/5)**2)
                z -= arch*(2.6*exp(-((y-mid-4*arch)/2.6)**2)
                           + 1.7*exp(-((y-mid+4*arch)/2.1)**2))
                z -= 3.5*exp(-((u-42)/16)**2 - ((y+21)/13)**2)
                z -= nose*exp(-(x/(10.5+2*exp(-((y+39)/12)**2)))**2)
                z -= 6*exp(-((u-13)/6)**2 - ((y+42)/6)**2)
                z -= 2*exp(-(x/19)**2 - ((y+72)/3.6)**2)
                z += 2.4*exp(-(x/23)**2 - ((y+68)/2.4)**2)
            # Keep the scalp within the swept locks.
            scalp = min(1, max(0, (y-35)/45))
            points.append((x*(1-.12*scalp), 1600+y, 250+z*(1-.09*scalp)))
            coords.append((360 + np.clip(a, -2, 2)*173, (130-y)*2.9))
        rows.append(points)
        uv.append(coords)
    rows.insert(0, [(x*.07,1483,195+(z-195)*.04) for x, _, z in rows[0]])
    uv.insert(0, uv[0])
    grid(rows, WHITE, SKIN, uv, True, True)
    for side in [-1, 1]:
        # Outer ear, folded rim, concha and lobe.
        shell = [(1, 69, .74), (.93, 84, .94), (.76, 88, .98), (.63, 85, .65),
                 (.44, 86, .89), (.26, 84, .52), (.01, 82, .38)]
        pinna, shades = [], []
        for r, x, tone in shell:
            ring, shade = [], []
            for t in np.linspace(0, tau, 13):
                u, v = r*sin(t), r*cos(t)
                fold = exp(-((u+.34+.2*v)/.23)**2 - ((v-.32)/.4)**2)
                lobe = exp(-((v+.65)/.3)**2)
                ring.append((side*(x + 2*v + 4*u + 3*fold - 2*lobe), 1591 + 30*v,
                             264 + u*(19+4*v) + 6*v - 4*(1-r) + 3*lobe))
                shade.append(tone + .23*fold + .16*lobe - .21*exp(-((u+.28)/.28)**2 - ((v+.17)/.22)**2))
            pinna.append(ring)
            shades.append(shade)
        grid(pinna, "d18e67", SKIN, closed=True, reverse=side < 0, shades=shades)


def hair():
    # Cross sections from hairline to tie. Varying arc limits cut in at the temples.
    sweep = [(-66, 56, 39, 8, 1.1), (-75, 59, 41, 21, 1.31),
             (-71, 52, 55, 45, 1.47),
             (-59, 36, 68, 73, 1.51), (-41, 26, 75, 92, 1.59),
             (-18, 14, 79, 109, 1.7), (7, 7, 78, 118, 1.64),
             (35, 0, 78, 122, 1.7), (61, -7, 77, 119, 1.84),
             (83, -8, 68, 100, 1.97), (99, 1, 47, 62, 2.2),
             (110, 18, 18, 20, 2.65), (117, 21, 11, 11, pi)]
    rows, uv, shades = [], [], []
    for j, (z, y, rx, ry, arc) in enumerate(sweep):
        points, coords, tones = [], [], []
        for i in range(45):
            f = (i - 22)/22
            a = arc*f + .062*sin(i*.23 + j*.56)*sin(pi*f)
            crest = (.5 - .5*cos(i*pi/2)) * (.63 + .26*sin(i*1.56 + j*.73))
            ridge = (5.1*crest - .8) * min(1, rx/40)
            points.append(((rx + ridge)*sin(a), 1600+y+(ry+ridge)*cos(a),
                           250+z + 13*f*f*max(0, 1-j/4)))
            coords.append((740+i*6.14, 12+j*57))
            tones.append(.72 + .28*crest)
        rows.append(points)
        uv.append(coords)
        shades.append(tones)
    grid(rows, WHITE, LOCK, uv, reverse=True, shades=shades)
    # Loose hair behind ears and across the nape.
    rows = []
    for j, (y, w, d, z) in enumerate([(1484, 42, 18, 329), (1496, 52, 31, 314),
                                      (1517, 58, 36, 307), (1550, 68, 47, 300),
                                      (1588, 79, 66, 283), (1630, 68, 50, 288)]):
        rows.append([((w + 1.4*sin(8*t))*sin(t), y + (3 if j==0 else 2)*cos(7*t+.7),
                      z + (d + 1.6*cos(9*t))*cos(t)) for t in np.linspace(-1.95, 1.95, 23)])
    grid(rows, "e3e1e1", LOCK, np.stack(np.meshgrid(np.linspace(734, 1015, 23),
                                                      np.linspace(706, 12, 6)), axis=-1))
    for s in [-1, 1]:
        for i in range(4):
            x = s*(19+10*i)
            cord([(x,1682-5*i,183+4*i,1.6), (x+s*4,1668-5*i,176+5*i,1.4),
                  (x+s*7,1656-5*i,177+6*i,.32)], WHITE, 4, LOCK)
        # Fine wisps break the silhouette at the temple and beneath the tie.
        cord([(s*68,1653,202,2), (s*77,1631,214,2.1), (s*78,1615,221,1.6),
              (s*76,1606,220,.35)], WHITE, 4, LOCK)
        cord([(s*12,1620,379,2), (s*17,1606,383,2), (s*17,1584,378,1.5),
              (s*15,1576,366,.9), (s*12,1574,347,.3)], WHITE, 4, LOCK)
        for i in range(3):
            cord([(s*(65+i*3), 1614, 286-i*9, 9-i),
                  (s*(62+i*4), 1572, 298-i*5, 7-i),
                  (s*(59+i*3), 1548, 296-i*7, 4-i),
                  (s*(52+i*3), 1528+i*4, 316-i*13, .4)], WHITE, 3, LOCK)
        cord([(s*37, 1527, 333, 4), (s*39, 1497, 332, 3),
              (s*43, 1481, 346, 2), (s*39, 1485, 366, .35)], WHITE, 4, LOCK)
    # Fine lifted strands around the crown.
    for s in (-1, 1):
        cord([(s*21,1668,181,1.25), (s*23,1702,194,.94),
              (s*27,1720,219,.84), (s*31,1723,247,.72),
              (s*33,1713,273,.3)], WHITE, 3, LOCK)
    # Tail curves down and back in towards the nape.
    for i in range(5):
        x = (i-2)*4.8
        d = (i % 3)*3
        cord([(x*.6, 1621, 359, 6), (x, 1622, 371, 7),
              (x*1.24-2, 1616-d, 392-d, 8), (x*1.2-4, 1599-d, 396-d, 7),
              (x-5, 1580-d, 389-d, 6), (x*.8-2, 1567-d, 371-d, 3),
              (x*.5+3, 1559-d, 353-d, .6)], WHITE, 6, LOCK)
    cord([(0, 1621, 358, 16), (0, 1621, 365, 14.8), (0, 1621, 369, 13),
          (0, 1621, 370, 3)], INK, 10)
    cord([(0, 1621, 365, 15), (0, 1621, 366, 15)], "976041", 10)


def label(fn, short=False):
    left, right = (678, 1017) if short else (5, 666)
    grid([[fn(t, h) for t in np.linspace(-1, 1, 11)] for h in [-1, 0, 1]], WHITE, PATCH,
         np.stack(np.meshgrid(np.linspace(left, right, 11), [857, 796, 735]), axis=-1))


def jacket(standing):
    rings([(0, y, z, w, d) for y, w, d, z in [
        (822, 154, 108, 304), (925, 167, 115, 300), (995, 155, 108, 300),
        (1010, 173, 115, 298), (1029, 174, 120, 296), (1042, 163, 105, 299),
        (1061, 178, 118, 301), (1150, 186, 122, 298), (1240, 213, 132, 298),
        (1325, 226, 134, 307), (1380, 203, 93, 304)]], SLATE, 20)
    rings([(0, 1308, 303, 218, 136), (0, 1350, 310, 226, 130),
           (0, 1389, 303, 190, 109), (0, 1411, 301, 106, 90),
           (0, 1412, 291, 57, 60)], ORANGE, 20)
    rings([(0, 1306, 303, 219, 137), (0, 1312, 304, 221, 138)], CREAM, 20)
    rings([(0, 1380, 299, 92, 83), (0, 1442, 285, 69, 74),
           (0, 1513, 270, 61, 69), (0, 1576, 259, 60, 66)], "bc805a", 16, SKIN,
          [[q]*17 for q in [.63, .84, .83, .54]])
    # Open stand collar and welt.
    def collar(h, a):
        return ((96-14*h)*sin(a), 1390+h*(63-33*(abs(a)/pi)**5),
                296-8*h+(88-8*h)*cos(a))
    for lo, hi, color in [(0, .88, INK), (.88, .95, CREAM), (.95, 1, INK)]:
        grid([[collar(h, a) for a in np.linspace(-2.79, 2.79, 21)] for h in (lo, hi)], color)
    cord([(0, 989, 183, 4), (0, 1238, 165, 5), (0, 1350, 176, 5),
          (0, 1393, 192, 4), (0, 1410, 212, 3)], INK)
    if standing:
        label(lambda u, h: (164*u, 1353+30*h, 449-11*h-41*u*u-9*u**4))
    else:
        label(lambda u, h: (94*u, 1363+16*h, 437-10*h-15*u*u))
    label(lambda u, h: (-92-62*u, 1340+11.5*h, 182+3*h+16*u+6*u*u) if standing else
          (-45-36*u, 1320+6.7*h, 168+1.3*h+4*u+2*u*u))
    for s in [-1, 1]:
        def sleeve(section, color):
            rings([(s*x, y, z, r, r) for x, y, z, r in section], color, 12)
        # First five rings match the wheel rig on the seated model.
        low = [(219, 953, 203, 37), (223, 983, 200, 66), (225, 1041, 203, 74),
               (219, 1082, 218, 70), (213, 1108, 228, 75)]
        if standing:
            lift = 44 if s < 0 else -35
            low = [(196, 1027+lift, 143, 16), (199, 1055+lift, 145, 61),
                   (203, 1110+lift, 159, 72), (209, 1150+lift, 186, 74)]
        x, y, z, radius = low[-1]
        sleeve(low + [(x-2,y+13,z+7,radius-9), (x+2,y+26,z+12,radius+3),
                      (210, 1227, 273, 78), (194, 1319, 302, 83), (176, 1360, 303, 68)], SLATE)
        sleeve([(201, 1277, 284, 82), (191, 1340, 304, 85),
                (168, 1380, 305, 74), (151, 1394, 307, 43), (143, 1397, 307, 4)], ORANGE)
        cord([(s*x, y, z, 5) for x, y, z in [(290, 1225, 270), (282, 1279, 284),
              (276, 1335, 302), (244, 1381, 306), (178, 1396, 307)]], CREAM, axis=(0, 0, 1))
        if standing:
            continue
        route = [(99, 1044, 181), (107, 1254, 163), (122, 1362, 186),
                 (132, 1406, 235), (143, 1410, 317), (147, 1392, 413), (151, 1325, 499)]
        for edge, width, pad, color in [(0, 47, 0, INK), (0, 32, 7, "ac3020"),
                                         (-26, 1.6, 8, "e4945f"), (26, 1.6, 8, "e4945f")]:
            grid([[(s*x+edge+u, y+pad*sin(t), z-pad*cos(t)) for u in [-width, width]]
                  for (x, y, z), t in zip(route, [0, 0, .35, 1, 1.57, 2.3, 2.88])],
                 color, reverse=True)
        for w, h, z, color in [(39, 31, 149, INK), (32, 21, 148, "aba494"), (24, 12, 147, "9e3222")]:
            grid([[(104*s+u, 1209+v, z) for u in (-w, w)] for v in (-h, h)], color, reverse=True)
    # The shoulders face obliquely up at the onboard camera.
    def arm(u, h):
        x = 232-36*u
        z = 328+8*u-16*h
        y = 1387+20*u-11*u*u-.28*(z-328)
        return (-x, y, z)
    label(arm, True)


def trousers():
    rings([(0, 913, 301, 170, 117), (0, 965, 301, 169, 118)], INK, 18)
    rings([(0, 956, 301, 170, 119), (0, 962, 301, 170, 119)], ORANGE, 18)
    grid([[(x, y, 179) for x in [-36, 36]] for y in (918, 961)], "918b80", reverse=True)
    grid([[(x, y, 178) for x in [-29, 29]] for y in (923, 956)], INK, reverse=True)
    for s in [-1, 1]:
        lead = 36*s
        x = 157*s
        profile = [(x, 30, 303+lead, 54, 66), (x, 87, 302+lead, 62, 70),
                   (x, 102, 304+lead, 66, 74), (x, 133, 304+lead, 61, 72),
                   (141*s, 249, 311+lead, 70, 81), (133*s, 326, 301+lead, 75, 89),
                   (133*s, 352, 287+lead, 70, 84), (129*s, 380, 280+lead, 77, 88),
                   (129*s, 394, 272+lead, 72, 85), (129*s, 405, 274+lead, 79, 90),
                   (127*s, 418, 273+lead, 73, 87), (121*s, 445, 278+lead, 76, 86),
                   (109*s, 559, 283+lead*.8, 84, 101), (91*s, 748, 296, 97, 114),
                   (83*s, 812, 304, 94, 111), (74*s, 870, 302, 84, 109)]
        rings(profile, SLATE, 12)
        for u, w, color in [(0, 14, INK), (.012, 7, ORANGE), (.175, 2, CREAM)]:
            grid([[(cx+s*(rx+5-w*.22)*cos(u+t*w/rx), y, z+rz*sin(u+t*w/rx))
                   for t in [-1, 0, 1]] for cx, y, z, rx, rz in profile], color, reverse=s>0)
        # Rally boots, contrasting sole and ankle strap.
        rings([(x, -95, 246+lead, 2, 2), (x, -95, 246+lead, 65, 137),
               (x, -65, 245+lead, 67, 139)], "191b1f", 14)
        rings([(x, -66, 245+lead, 66, 138), (x, -33, 245+lead, 64, 134),
               (x, -19, 252+lead, 63, 121), (x, 4, 288+lead, 57, 79),
               (x, 76, 303+lead, 64, 72), (x, 81, 303+lead, 52, 62)], "343234", 14)
        rings([(x, 33, 299+lead, 65, 74), (x, 51, 301+lead, 65, 74)], ORANGE, 14)
        for k in range(4):
            cord([(x+t*34, k*10+4-4*abs(t), 207+lead+k*4+10*abs(t), 3)
                  for t in [-1, 0, 1]], CREAM, 4, axis=(0, 1, 0))


def folded_arms():
    for s in [-1, 1]:
        y = 1151 if s < 0 else 1066
        z = 91 if s < 0 else 117
        def arm(path, color, n=12):
            cord([(s*x, y+h, z+d, r) for x, h, d, r in path], color, n, axis=(0, 1, 0))
        arm([(212, -8, 58, 29), (200, -7, 42, 59), (161, 0, 13, 69),
             (112, 12, 1, 70), (86, 21, 0, 64), (54, 31, 0, 66),
             (-18, 51, 3, 57), (-76, 69, 12, 50), (-104, 80, 20, 44)], "596575" if s < 0 else "3c4653")
        arm([(116, 11, 1, 71), (110, 13, 1, 71)], INK)
        arm([(110, 13, 1, 71), (103, 16, 1, 70)], ORANGE)
        arm([(-79, 71, 14, 51), (-90, 75, 16, 50)], CREAM)
        arm([(-90, 75, 16, 51), (-110, 83, 22, 46)], ORANGE)
        arm([(-107, 82, 21, 46), (-136, 91, 27, 42)], INK)
        arm([(-127, 89, 26, 39), (-162, 103, 32, 41), (-195, 115, 45, 38),
             (-213, 122, 54, 22)], "403d39")
        for i in range(4):
            h = 88 + 17*i
            reach = [39, 52, 57, 50][i]
            arm([(-185+4*i, h, 32, 12), (-212, h+9, 41, 11),
                 (-208-reach*.6, h+17, 58, 10), (-208-reach, h+21, 85, 9),
                 (-210-reach, h+20, 92, 3)], "302d2b", 7)
        arm([(-156, 125, 29, 15), (-168, 149, 38, 13), (-193, 161, 56, 7)], "46403c", 8)


def geometry(standing):
    mesh.clear()
    face()
    hair()
    # Rest the chin slightly closer to the raised collar.
    for piece in mesh:
        piece[:, :, 1] -= 19
    count = sum(map(len, mesh))
    print("head triangles", count)
    assert count <= 4500
    jacket(standing)
    if standing:
        folded_arms()
        trousers()
    data = np.concatenate(mesh)
    # Offset the standing hips towards the planted boot. Warp the side stripe,
    # trouser folds and jacket together so trim follows the cloth.
    pos = data[:,:,:3]
    x,y,z = pos.transpose(2,0,1)
    waves = [(1025,92,12,.013,.019),(1106,77,7,.024,-.014)]
    if standing:
        waves.append((395,103,15,.016,-.021))
    dx,dy,dz = np.zeros_like(pos).transpose(2,0,1)
    rise = np.zeros_like(y)
    for centre,width,height,k,m in waves:
        phase = k*x + m*z
        fold = height*np.exp(-((y-centre)/width)**2)
        dx += k*np.cos(phase)*fold
        dy -= 2*(y-centre)/width**2*np.sin(phase)*fold
        dz += m*np.cos(phase)*fold
        rise += fold*np.sin(phase)
    y += np.where(y>0,rise,0)
    # Apply the shear to strand directions and its inverse transpose to normals.
    n,t = data[:,:,3:6],data[:,:,12:15]
    t[:,:,1] += t[:,:,0]*dx+t[:,:,1]*dy+t[:,:,2]*dz
    n[:,:,1] /= 1+dy
    n[:,:,0] -= dx*n[:,:,1]
    n[:,:,2] -= dz*n[:,:,1]
    if standing:
        shift = 24*np.exp(-((y-862)/410)**2)
        slope = -2*(y-862)*shift/410**2
        x += shift
        t[:,:,0] += slope*t[:,:,1]
        n[:,:,1] -= slope*n[:,:,0]
    n[:],t[:] = unit(n),unit(t)
    data[:, :, :3] += (0, 95, -300) if standing else (390, 0, 0)
    data[:, :, :3] *= .001
    name = "pilot_stand" if standing else "pilot"
    print(name, len(data), "triangles", data[:, :, :3].min((0, 1)), data[:, :, :3].max((0, 1)))
    assert len(data) <= (9000 if standing else 6500)
    return data.astype("<f4")


def bake(standing):
    geometry(standing).tofile(OUT / ("pilot_stand.dat" if standing else "pilot.dat"))


def sheet():
    """Contact sheet of game captures only. Run after the full pilot_shots pass."""
    pairs = [("before_" + k, "head_" + k) for k in ("side", "front", "quarter", "back", "left")]
    pairs.append(("head_suit_front", "head_suit_back"))
    pairs.extend(("before_" + k, "onboard_" + k) for k in ("jeep", "wagon", "pickup", "compact"))
    pairs.extend(("before_jeep_" + k, "after_jeep_" + k) for k in ("front", "side", "rear"))
    pairs.extend([("rain", "standing_front"), ("standing_side", "standing_back")])
    folder = OUT / "pilot"
    for name, rows, w in [
        ("comparison", pairs, 640),
        ("motion", [(f"driving_{i:02d}", f"driving_{i+1:02d}") for i in range(0, 10, 2)]
                   + [("driving_mode_0", "driving_mode_3")], 480),
        ("broadcast", [("tv_1", "tv_2"), ("tv_3", "tv_4"), ("tv_5", "tv_6"), ("tv_7", "rain")], 480)
    ]:
        h = w * 9 // 16
        board = Image.new("RGB", (w*2, (h+28)*len(rows)), "#18212a")
        draw = ImageDraw.Draw(board)
        for i, row in enumerate(rows):
            for j, key in enumerate(row):
                x, y = w*j, (h+28)*i
                draw.text((x+10, y+3), key.replace("_", " ").upper(), "#fff1c9",
                          font=ImageFont.truetype("game/fonts/Plex.ttf", 16))
                with Image.open(folder / (key+".jpg")) as picture:
                    board.paste(picture.resize((w, h), Image.Resampling.LANCZOS), (x, y+28))
        board.save(folder / (name+".jpg"), quality=93)


if __name__ == "__main__" and "--sheet" in sys.argv:
    sheet()
elif __name__ == "__main__":
    mesh = []
    atlas()
    bake(False)
    bake(True)
