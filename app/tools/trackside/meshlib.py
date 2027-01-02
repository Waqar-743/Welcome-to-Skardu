"""Shared helpers of the stage asset tools: reading the Godot dump and a tiny software renderer to look at meshes."""
import json, pathlib
import numpy as np
from PIL import Image

TYPES = {"PackedVector3Array": ("<f4", 3), "PackedVector2Array": ("<f4", 2), "PackedColorArray": ("<f4", 4),
         "PackedFloat32Array": ("<f4", 1), "PackedInt32Array": ("<i4", 1), "PackedByteArray": ("u1", 1)}

def load(dump, name):
    """[{arrays by name (vertex count x k), params}] of one dumped mesh."""
    head = json.loads((pathlib.Path(dump) / f"{name}.json").read_text())
    raw = (pathlib.Path(dump) / f"{name}.bin").read_bytes()
    out = []
    for s in head["surfaces"]:
        a = {}
        for key, (at, size, kind, count) in s["arrays"].items():
            dtype, k = TYPES[kind]
            v = np.frombuffer(raw, dtype, size // np.dtype(dtype).itemsize, at).copy()
            a[key] = v.reshape(-1, k) if k > 1 else v
        n = len(a["VERTEX"])
        for key in ("CUSTOM0", "CUSTOM1", "CUSTOM2", "TANGENT"):
            if key in a: a[key] = a[key].reshape(n, -1)
        if "INDEX" not in a: a["INDEX"] = np.arange(n)
        out.append({"a": a, "params": s["params"]})
    return out

def render(parts, views=((0, 0),), size=420, light=(0.4, 0.8, 0.45), bg=(120, 135, 150), fit=None):
    """parts: list of (pos Nx3, idx Mx3, rgb Nx3 in 0..1, uv or None, texture float HxWx4 or None). views: (yaw, pitch) degrees.
    Godot and three.js fronts differ per asset, so several yaws are the honest way to look."""
    allp = np.concatenate([p[0] for p in parts])
    lo, hi = (allp.min(0), allp.max(0)) if fit is None else fit
    mid = (lo + hi) / 2; half = max(hi - lo) * 0.56 + 1e-6
    L = np.array(light, float); L /= np.linalg.norm(L)
    sheet = []
    for yaw, pitch in views:
        cy, sy, cp, sp = np.cos(np.radians(yaw)), np.sin(np.radians(yaw)), np.cos(np.radians(pitch)), np.sin(np.radians(pitch))
        R = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
        img = np.full((size, size, 3), bg, float) / 255; depth = np.full((size, size), -1e9)
        for pos, idx, rgb, uv, tex in parts:
            v = (pos - mid) @ R.T
            xy = np.stack([(v[:, 0] / half + 1) * size / 2, (1 - v[:, 1] / half) * size / 2], 1)
            n = np.cross(v[idx[:, 1]] - v[idx[:, 0]], v[idx[:, 2]] - v[idx[:, 0]]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
            n[n[:, 2] < 0] *= -1
            shade = 0.42 + 0.62 * np.clip(n @ L, 0, 1)
            for k, t in enumerate(idx):
                p = xy[t]; x0, y0 = np.floor(p.min(0)).astype(int); x1, y1 = np.ceil(p.max(0)).astype(int) + 1
                x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, size), min(y1, size)
                if x1 <= x0 or y1 <= y0: continue
                d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
                if abs(d) < 1e-9: continue
                gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
                a = ((p[1, 1] - p[2, 1]) * (gx - p[2, 0]) + (p[2, 0] - p[1, 0]) * (gy - p[2, 1])) / d
                b = ((p[2, 1] - p[0, 1]) * (gx - p[2, 0]) + (p[0, 0] - p[2, 0]) * (gy - p[2, 1])) / d
                c = 1 - a - b
                inside = (a >= -1e-4) & (b >= -1e-4) & (c >= -1e-4)
                if not inside.any(): continue
                z = a * v[t[0], 2] + b * v[t[1], 2] + c * v[t[2], 2]
                win = inside & (z > depth[y0:y1, x0:x1])
                if not win.any(): continue
                col = a[..., None] * rgb[t[0]] + b[..., None] * rgb[t[1]] + c[..., None] * rgb[t[2]]
                if tex is not None:
                    st = a[..., None] * uv[t[0]] + b[..., None] * uv[t[1]] + c[..., None] * uv[t[2]]
                    th, tw = tex.shape[:2]
                    tx = (np.mod(st[..., 0], 1) * (tw - 1)).astype(int); ty = (np.mod(st[..., 1], 1) * (th - 1)).astype(int)
                    sample = tex[ty, tx]; col = col * sample[..., :3]; win = win & (sample[..., 3] > 0.45)
                depth[y0:y1, x0:x1][win] = z[win]
                img[y0:y1, x0:x1][win] = np.clip(col[win] * shade[k], 0, 1)
        sheet.append(Image.fromarray((img * 255).astype(np.uint8)))
    out = Image.new("RGB", (size * len(sheet), size))
    for i, im in enumerate(sheet): out.paste(im, (i * size, 0))
    return out

def image(path, size=None):
    im = Image.open(path).convert("RGBA")
    if size: im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im, float) / 255
