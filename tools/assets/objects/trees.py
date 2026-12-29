"""Rebuild with Blender, or plain Python for an atlas and game-mesh bake.

The mesh lists are already in Godot coordinates. Blender's optional scene
is for inspecting branches and their UVs, not a dependency of the game bake.
"""
try:
    import bpy
except ImportError:
    bpy = None
if bpy:
    bpy.ops.wm.read_factory_settings(use_empty=True)
from PIL import Image, ImageDraw
import numpy as np, random, json
from math import *
from pathlib import Path

out = Path("game/props/nature")
Path("build").mkdir(exist_ok=True)
random.seed(872)
r = random.uniform
V = np.array


def unit(a):
    return a / np.linalg.norm(a)


for k, n in [("rock_face_03", "stone"), ("bark_brown_02", "wood")]:
    for t in ["Diffuse", "nor_gl"]:
        if (out / (n + t + ".jpg")).exists():
            continue
        source = Path("build", k + t + ".jpg")
        if not source.exists():
            import requests

            url = requests.get(
                "https://api.polyhaven.com/files/" + k, timeout=45
            ).json()[t]["1k"]["jpg"]["url"]
            response = requests.get(url, timeout=90)
            response.raise_for_status()
            source.write_bytes(response.content)
        Image.open(source).resize((512, 512)).save(out / (n + t + ".jpg"), quality=89)
spray = Image.new("RGBA", (512, 512))
d = ImageDraw.Draw(spray)
for j in range(4):

    def xy(x, y):
        return (256 * (j % 2) + x, 256 * (j // 2) + y)

    for i in range(8):
        y = 243 - i * 26
        x = 128 + 9 * sin(i+j)
        d.line([xy(128,254),xy(x,y)],(89,84,76,255),2)
        for side in [-1,1]:
            tip=x+side*r(48,103)
            end=y-r(26,52)
            d.line([xy(x,y),xy(tip,end)],(114,108,98,255),2)
            for k in range(5):
                f=(k+1)/5
                u=x+(tip-x)*f
                v=y+(end-y)*f
                a=r(-1.3,.6)
                dx,dy=side*cos(a)*10,sin(a)*9
                c=int(r(113,225))
                d.polygon([xy(u+dx*t-dy*w,v+dy*t+dx*w*.72) for t,w in
                    [(-1,0),(-.55,-.82),(.18,-.69),(1,0),(.14,.69),(-.6,.82)]],
                    (c,c,int(.96*c),255))
                d.line([xy(u-dx,v-dy),xy(u+dx*.75,v+dy*.75)],(int(c*.69),int(c*.69),int(c*.65),255),1)
spray.save(out / "spray.png")
tex = np.asarray(spray)
Y = V([0.0, 1.0, 0.0])


def quad(s, pts, ns, uv):
    for i in [0, 1, 2, 0, 2, 3]:
        s.append([*pts[i], *ns[i], *uv[i]])


def rod(a, b, h, k, m=4):
    w = unit(b - a)
    u = unit(np.cross(w, [0, 0, 1]))
    v = np.cross(w, u)

    def vec(i):
        return u * cos(tau * i / m) + v * sin(tau * i / m)

    for i in range(m):
        p, q = vec(i), vec(i + 1)
        quad(
            wood,
            [a + p * h, b + p * k, b + q * k, a + q * h],
            [p, p, q, q],
            [(i / m, 1), (i / m, 0), ((i + 1) / m, 0), ((i + 1) / m, 1)],
        )


def assemble(name, surface):
    # Use the same Blender vertices for the packed Godot mesh and orthographic bake.
    if not bpy:
        return
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(
        [(x, -z, y) for x, y, z, *_ in surface],
        [],
        [tuple(range(i, i + 3)) for i in range(0, len(surface), 3)],
    )
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.normals_split_custom_set_from_vertices(
        [(x, -z, y) for *_, x, y, z, u, v in surface]
    )
    uv = mesh.uv_layers.new()
    for i, vertex in enumerate(mesh.vertices):
        x, z, y = vertex.co
        surface[i][:3] = [x, y, -z]
        uv.data[i].uv = (surface[i][6], 1 - surface[i][7])


def bake(name, H, R):
    H *= 1.105
    R *= 1.1
    # Orthographic depth bake, with separate coverage for untinted wood.
    W = 320 if H > 12 else 512
    L = 768 if H > 12 else 512
    buf = np.zeros((L, W, 4), np.uint8)
    normal = buf.copy()
    depth = np.full((L, W), -99.0)
    for surf in [wood, leaf]:
        for tri in np.array(surf).reshape(-1, 3, 8):
            x, y = tri[:, 0] * W / (2 * R) + W / 2, L - tri[:, 1] * L / H
            j, i = np.mgrid[
                max(0, int(min(y))) : min(L, ceil(max(y))),
                max(0, int(min(x))) : min(W, ceil(max(x))),
            ]
            det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
            if abs(det) < 0.01:
                continue
            a = ((y[1] - y[2]) * (i - x[2]) + (x[2] - x[1]) * (j - y[2])) / det
            b = ((y[2] - y[0]) * (i - x[2]) + (x[0] - x[2]) * (j - y[2])) / det
            t = np.stack([a, b, 1 - a - b], -1)
            s = t @ tri
            col = tex[
                (s[:, :, 7] * 512).astype(int) % 512,
                (s[:, :, 6] * 512).astype(int) % 512,
            ].copy()
            if surf is wood:
                col[:] = [132, 113, 90, 255] if H > 12 else [84, 61, 47, 255]
            if surf is leaf:
                radius = np.linalg.norm(s[:,:,[0,2]],axis=2)/A
                col[:,:,:3] = col[:,:,:3] * (.64+.36*np.minimum(radius,1))[:,:,None]
                s[:,:,4] = (s[:,:,1]/H-.56)*1.6
                s[:,:,3] = s[:,:,0]/A
                s[:,:,5] = np.sqrt(np.maximum(.04,1-s[:,:,3]**2-s[:,:,4]**2))
                s[:,:,3:6] /= np.linalg.norm(s[:,:,3:6],axis=2)[:,:,None]
            mask = (t.min(-1) >= 0) & (s[:, :, 2] > depth[j, i]) & (col[:, :, 3] > 120)
            idx = j[mask], i[mask]
            depth[idx] = s[mask, 2]
            buf[idx] = col[mask]
            normal[idx] = np.column_stack(
                [
                    127 + s[mask, 3:6] * 126,
                    np.full(mask.sum(), 255 if surf is leaf else 0),
                ]
            )
    Image.fromarray(buf).save(out / (name + ".png"))
    Image.fromarray(normal).save(out / (name + "_n.png"))
    far = []
    for i in range(3):
        p = V([cos(pi * i / 3), 0, sin(pi * i / 3)]) * R
        quad(
            far,
            [-p, p, p + Y * H, -p + Y * H],
            [unit(np.cross(p, Y))] * 4,
            [(0, 1), (1, 1), (1, 0), (0, 0)],
        )
    return far


def apricot():
    """Open-centred fruit tree. Each fork ends in its own spray of leaves."""
    local = random.Random(1603)
    rand = local.uniform
    trunk = [V(p) for p in [(0,-.14,0),(.055,.51,-.03),(-.07,1.04,.03),(.07,1.49,.07)]]
    radii = [.206,.161,.142,.117]
    for i in range(3):
        rod(trunk[i], trunk[i+1], radii[i], radii[i+1], 7)
    # Angle, scaffold reach, tip height. Leave sky between the two high leaders.
    for j, (angle, reach, height) in enumerate([
        (.05,1.91,2.92), (1.27,1.55,3.36), (2.82,1.95,3.19),
        (4.2,1.68,2.71), (5.4,1.18,3.84), (2.46,.73,4.48),
    ]):
        d = V([cos(angle),0,sin(angle)])
        side = np.cross(d,Y)
        start = trunk[2] if j in (0,3) else trunk[3]
        knee = start + d*reach*.34 + Y*(height-start[1])*.44 + side*rand(-.18,.18)
        fork = d*reach*.79 + Y*(height-.58) + side*rand(-.21,.21)
        rod(start,knee,.093,.071,5)
        rod(knee,fork,.071,.043,5)
        for k in range(4):
            tip = d*(reach+rand(-.29,.21)) + side*((k-1.5)*.37) + Y*(height+rand(-.32,.25))
            root = knee*.34+fork*.66 if k == 0 else fork
            bend = root*.47 + tip*.53 + side*rand(-.12,.12)
            rod(root,bend,.033,.021,3)
            rod(bend,tip,.021,.006,3)
            for i in range(9):
                a = i*2.4 + rand(-.4,.4)
                lateral = V([cos(a),0,sin(a)])
                c = tip + lateral*rand(.05,.33) + Y*rand(-.13,.22)
                u = np.cross(lateral,Y)*rand(.31,.47)
                v = unit(Y + lateral*rand(-1.42,1.42))*rand(.37,.55)
                pts = [c-u-v,c+u-v,c+u+v,c-u+v]
                ns = [unit(p-tip + .36*d + Y*.18) for p in pts]
                tile = local.randrange(4)
                uv = [((tile%2+x)/2,(tile//2+y)/2) for x,y in [(0,1),(1,1),(1,0),(0,0)]]
                quad(leaf,pts,ns,uv)


data = {}
for name, H, A, R in [
    ("poplar", 16, 1.08, 2),
    ("apricot", 5, 2, 3),
    ("willow", 7, 2.6, 4),
    ("buckthorn", 1.35, 0.83, 1.2),
]:
    wood = []
    leaf = []
    pop = H == 16
    trunk = [
        V([0.055 * A * sin(i * 3), H * (i / 9 if pop else i / 20), 0.042 * A * sin(i)])
        for i in range(9)
    ]
    for i in range(8):
        rod(
            trunk[i],
            trunk[i + 1],
            (0.19 if pop else H * 0.049) * (1 - i * 0.112),
            (0.19 if pop else H * 0.049) * (1 - (i + 1) * 0.112),
            8,
        )
    for j in range(26):
        f = (j + 0.5) / 26
        ang = j * 2.4
        D = V([cos(ang), 0, sin(ang)])
        start = trunk[1 + int(f * 7) if pop else random.randint(2, 6)]
        h = H * (0.24 + 0.7 * f if pop else 0.47 + 0.4 * f)
        end = D * A * (1 - f**3 * 0.76) * r(0.72, 1.03) + Y * h
        mid = start * 0.56 + end * 0.44 + D * A * r(-0.09, 0.23)
        rad = (0.055 if pop else H * 0.016) * (1 - f * 0.47)
        rod(start, mid, rad, rad * 0.68)
        rod(mid, end, rad * 0.68, 0.008)
        for i in range(14):
            a = r(0, tau)
            d = V([cos(a), 0, sin(a)])
            c = end + d * A * r(0.03, 0.37) + Y * r(-0.056, 0.041) * H
            u = unit(np.cross(d, Y)) * A * r(0.31, 0.48) if pop else unit(np.cross(d, Y)) * .61
            v = unit(Y * r(0.48, 1) + d * r(-.72, .72)) * (0.67 if pop else A * 0.34)
            if H == 7:
                c += D * 0.27 - Y * (0.77 * (1 - f) if i % 3 else 0.1)
                v = unit(Y * 3 + d) * .93
            pts = [c - u - v, c + u - v, c + u + v, c - u + v]
            ns = [
                unit(p * V([1, 0, 1]) + Y * (p[1] / H - 0.5) * A * 1.4 + d * 0.24 * A)
                for p in pts
            ]
            z = random.randrange(4)
            quad(
                leaf,
                pts,
                ns,
                [
                    ((z % 2 + x) / 2, (z // 2 + y) / 2)
                    for x, y in [(0, 1), (1, 1), (1, 0), (0, 0)]
                ],
            )
    # Keep the seeded stream for the other trees and rocks unchanged.
    if name == "apricot":
        wood, leaf = [], []
        apricot()
    assemble(name + "_wood", wood)
    assemble(name + "_leaf", leaf)
    data[name] = [wood, leaf]
    data[name + "_far"] = [bake(name, H, R)]
for name in ["rock_a", "rock_b"]:
    wood = []
    rings = []
    for i, (h, w) in enumerate(
        [(-0.25, 0.72), (0.13, 1), (0.52, 0.86), (0.75, 0.55), (0.81, 0.001)]
    ):
        rings.append(
            [
                V(
                    [
                        cos(a) * w * r(0.68, 0.92) + h * 0.24,
                        h + r(-0.079, 0.079),
                        sin(a) * w * r(0.49, 0.73),
                    ]
                )
                for a in np.arange(13) * tau / 13
            ]
        )
    for a, b in zip(rings, rings[1:]):
        for j in range(13):
            pts = [a[j - 1], b[j - 1], b[j], a[j]]
            n = unit(np.cross(pts[1] - pts[0], pts[3] - pts[0]))
            quad(
                wood,
                pts,
                [n] * 4,
                [(p[0] + p[2] * 0.42, p[1] + p[2] * 0.65) for p in pts],
            )
    data[name] = [wood]
if bpy:
    bpy.ops.wm.save_as_mainfile(filepath=str(Path("build/trees.blend").resolve()))
json.dump(data, open("build/trees.json", "w"))
