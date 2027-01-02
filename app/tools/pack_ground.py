"""Ground materials as two KTX2 texture arrays. Runs on Colab: python pack_ground.py OUT
Colour is stored relative to its mean (mid grey = 1x), so the shader sets the real colour of each place and the scan only adds its structure. Alpha = height for blending.
All scans are CC0 from Poly Haven."""
import io, json, os, subprocess, sys, urllib.request
import numpy as np
from PIL import Image
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); N = 1024
LAYERS = ["aerial_beach_01", "sandy_gravel", "ganges_river_pebbles", "rock_face_04", "withered_grass", "leafy_grass", "asphalt_02", "rocky_trail", "brown_mud_03", "snow_02"]
def get(u): return urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "texture-fetch/1.0"}), timeout=120).read()
def pick(files, *names):
    for n in names:
        for k in files:
            if k.lower() == n.lower():
                f = files[k].get("1k") or files[k]["2k"]; f = f.get("jpg") or f.get("png"); return Image.open(io.BytesIO(get(f["url"])))
    return None
sheet = Image.new("RGB", (256 * len(LAYERS), 768))
for i, name in enumerate(LAYERS):
    f = json.loads(get(f"https://api.polyhaven.com/files/{name}"))
    col = pick(f, "Diffuse", "diff", "col_01", "coll1", "col1", "col_1"); nor = pick(f, "nor_gl"); hei = pick(f, "Displacement", "disp"); ao = pick(f, "AO", "ao")
    print(name, [k for k in f][:14], col and col.size, flush=True)
    c = np.asarray(col.convert("RGB").resize((N, N), Image.LANCZOS), np.float32) / 255; c = np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    # flatten the large shading so the repeat does not show, keep everything below a quarter of the tile
    w = 2 * np.pi; fx = np.fft.fftfreq(N)[:, None] * N; fy = np.fft.fftfreq(N)[None] * N; low = np.exp(-(fx ** 2 + fy ** 2) / (2 * 1.7 ** 2)); low[0, 0] = 1
    for k in range(3):
        F = np.fft.fft2(c[..., k]); base = np.real(np.fft.ifft2(F * low)); c[..., k] = c[..., k] / np.maximum(base, .02)
    rgb = np.clip(c * .5, 0, 1)
    hg = np.asarray(hei.convert("F").resize((N, N), Image.LANCZOS), np.float32) if hei else rgb.mean(2); lo, hi = np.percentile(hg, [1, 99]); hg = np.clip((hg - lo) / (hi - lo + 1e-6), 0, 1)
    n = np.asarray(nor.convert("RGB").resize((N, N), Image.LANCZOS), np.float32) / 255; a = np.asarray((ao or Image.new("L", (N, N), 255)).convert("L").resize((N, N), Image.LANCZOS), np.float32) / 255
    Image.fromarray((np.dstack([rgb, hg]) * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/c{i}.png"); nn = np.dstack([n[..., 0], n[..., 1], a]); Image.fromarray((nn * 255 + .5).astype(np.uint8)).save(f"{OUT}/n{i}.png")
    for r, im in enumerate((rgb ** .4545, np.dstack([hg] * 3), nn)): sheet.paste(Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)).resize((256, 256)), (256 * i, 256 * r))
sheet.save(f"{OUT}/sheet.jpg")
L = len(LAYERS)
def ktx(args): print(args[-1], subprocess.run(["ktx", "create", *args], capture_output=True, text=True).stderr[-600:], flush=True)
COMMON = ["--assign-tf", "linear", "--assign-primaries", "bt709", "--layers", str(L), "--generate-mipmap", "--encode", "basis-lz", "--clevel", "3"]
ktx(["--format", "R8G8B8A8_UNORM", *COMMON, "--qlevel", "220", *[f"{OUT}/c{i}.png" for i in range(L)], f"{OUT}/color.ktx2"])
# normals: x in rgb, y in alpha, each with its own palette
for i in range(L):
    n = np.asarray(Image.open(f"{OUT}/n{i}.png")); Image.fromarray(np.dstack([n[..., 0]] * 3 + [n[..., 1]]), "RGBA").save(f"{OUT}/m{i}.png")
ktx(["--format", "R8G8B8A8_UNORM", *COMMON, "--qlevel", "255", *[f"{OUT}/m{i}.png" for i in range(L)], f"{OUT}/relief.ktx2"])
subprocess.run(f"ls -la {OUT}/*.ktx2", shell=True)
