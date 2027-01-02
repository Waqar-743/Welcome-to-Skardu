"""Turns the Godot dump (dump.gd) into plain GLB files and texture atlases.

  python tools/trackside/export.py DUMP_DIR RAW_DIR
RAW_DIR gets people_near/people_mid/lorry/commuter .glb (uncompressed; compress.sh runs gltf-transform on them) and the
atlases go straight to public/models/trackside/.
"""
import io, json, pathlib, struct, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from meshlib import load

APP = pathlib.Path(__file__).resolve().parents[2]; GAME = APP.parent / "game"
OUT = APP / "public/models/trackside"; OUT.mkdir(parents=True, exist_ok=True)
DUMP, RAW = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]); RAW.mkdir(parents=True, exist_ok=True)

def srgb(lin): return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(np.clip(lin, 0, 1), 1 / 2.4) - 0.055)
def open_rgb(p, size=None):
    im = Image.open(p).convert("RGB")
    if size: im = im.resize(size, Image.LANCZOS)
    return np.asarray(im, np.float32) / 255
def save(a, name, q=82):
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(OUT / name, quality=q, method=6)
    print("  ", name, (OUT / name).stat().st_size)

# ---------------------------------------------------------------- GLB writer
def glb(path, meshes):
    """meshes: [(name, {attribute: array}, indices)]"""
    blob = bytearray(); views = []; accessors = []; gl_meshes = []; nodes = []
    KIND = {np.float32: 5126, np.uint8: 5121, np.uint16: 5123, np.uint32: 5125}
    def add(a, target, normalized=False, minmax=False):
        while len(blob) % 4: blob.append(0)
        a = np.ascontiguousarray(a); views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob.extend(a.tobytes())
        acc = {"bufferView": len(views) - 1, "componentType": KIND[a.dtype.type], "count": len(a), "type": "SCALAR" if a.ndim == 1 else f"VEC{a.shape[1]}"}
        if normalized: acc["normalized"] = True
        if minmax: acc["min"] = a.min(0).tolist(); acc["max"] = a.max(0).tolist()
        accessors.append(acc); return len(accessors) - 1
    for name, attrs, idx in meshes:
        at = {k: add(v, 34962, normalized=k in ("_WEIGHT", "COLOR_0"), minmax=k == "POSITION") for k, v in attrs.items()}
        ind = add(idx.astype(np.uint16 if len(attrs["POSITION"]) < 65535 else np.uint32), 34963)
        gl_meshes.append({"name": name, "primitives": [{"attributes": at, "indices": ind, "material": 0}]})
        nodes.append({"name": name, "mesh": len(gl_meshes) - 1})
    doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": gl_meshes,
           "materials": [{"name": "m", "pbrMetallicRoughness": {"metallicFactor": 0}}], "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); blob.extend(b"\0" * (-len(blob) % 4))
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print("  ", path.name, path.stat().st_size, sum(len(m[2]) // 3 for m in meshes), "tris")

# ---------------------------------------------------------------- people: one atlas (fabric | faces | white)
PW, PH, PS = 1024, 576, 512           # atlas size and the side of its two square halves
WHITE_UV = (0.5, (PS + 32) / PH)
def people_atlas():
    ch = GAME / "props/characters"
    shade = open_rgb(ch / "shade.webp", (PS, PS))[..., 0]
    linen = open_rgb(ch / "linen.webp", (PS // 5, PS // 4))[..., 2]
    yarn = np.tile(linen, (5, 6))[:PS, :PS] - .5
    v = (np.arange(PS) + .5)[:, None] / PS; u = (np.arange(PS) + .5)[None, :] / PS
    wool = (v > .5).astype(np.float32)
    m = (.37 + .63 * shade) * (1 + yarn * (.25 + .35 * wool))
    # the woven border and lozenges of the shawls: lighter threads, so they follow the dye
    border = (u > .66667) & (v > .5)
    dist = np.minimum(u - .67833, .98833 - u) * np.ones_like(v)
    edge = (np.abs(dist - .0075) < .0016) & border
    cell = np.abs(np.mod(u * 92, 1) - .5) + np.abs(np.mod(v * 51, 1) - .5)
    stitch = (np.abs(cell - .31) < .07) & (dist < .02) & (dist > 0) & border
    m = m * np.where(edge | stitch, 1.75, 1.0)
    fabric = srgb(np.clip(m / 1.8, 0, 1))
    faces = open_rgb(ch / "portrait.webp", (PS, PS))
    atlas = np.ones((PH, PW, 3), np.float32)
    atlas[:PS, :PS] = fabric[..., None]
    atlas[:PS, PS:] = srgb(faces * .59)
    save(atlas, "people.webp", 84)

def person(name):
    a = load(DUMP, name)[0]["a"]
    uv = a["UV"].astype(np.float32); c = a["COLOR"][:, :3].astype(np.float32); n = len(uv)
    head = (uv[:, 0] >= 1.5) & (uv[:, 0] <= 3.5); cloth = (uv[:, 0] >= 0) & (uv[:, 0] < 1.5)
    dyed = cloth & (c[:, 0] > .98)
    col = np.ones((n, 4), np.float32); col[:, :3] = c * .545
    col[cloth, :3] = c[cloth] * .64 * 1.8; col[dyed, :3] = 1.0
    col[head, :3] = c[head] / np.array([.718, .518, .404], np.float32)
    col[:, 3] = dyed                                  # 1 = takes the instance's dye
    t = np.empty((n, 2), np.float32); t[:] = WHITE_UV
    t[cloth, 0] = np.clip(uv[cloth, 0], .002, .998) * PS / PW; t[cloth, 1] = np.clip(uv[cloth, 1], .002, .998) * PS / PH
    t[head, 0] = (np.clip(uv[head, 0] - 2, 0, 1) * PS + PS) / PW; t[head, 1] = np.clip(uv[head, 1], 0, 1) * PS / PH
    attrs = {"POSITION": a["VERTEX"].astype(np.float32), "NORMAL": a["NORMAL"].astype(np.float32), "TEXCOORD_0": t, "COLOR_0": np.round(np.clip(col, 0, 2) / 2 * 255).astype(np.uint8),
             "_JOINT": a["CUSTOM0"].astype(np.uint8), "_WEIGHT": a["CUSTOM1"].astype(np.uint8)}
    # colours can exceed 1 (brightened trims), so they are stored halved and doubled again by the shader
    return attrs, a["INDEX"].astype(np.uint32)

def flip(idx):
    """Godot winds clockwise, glTF counter-clockwise."""
    i = idx.reshape(-1, 3); return i[:, [0, 2, 1]].ravel()

# ---------------------------------------------------------------- lorry and motorbike
def vehicles():
    VS, VH = 512, 576
    atlas = np.ones((VH, VS, 3), np.float32); atlas[:VS] = open_rgb(GAME / "event/lorry_enamel.jpg", (VS, VS)); save(atlas, "lorry.webp", 80)
    white = (0.5, (VS + 32) / VH); out = []
    for name in ("lorry", "commuter"):
        a = load(DUMP, name)[0]["a"]; v = a["VERTEX"].astype(np.float32); uv = a["UV"].astype(np.float32); c = a["COLOR"][:, :3].astype(np.float32); idx = a["INDEX"].astype(np.uint32)
        col = np.clip(c * .93, 0, 1); t = np.empty((len(v), 2), np.float32); t[:] = white
        if name == "lorry":
            paint = uv[:, 0] >= 0
            t[paint, 0] = np.clip(uv[paint, 0], .001, .999); t[paint, 1] = np.clip(uv[paint, 1], .001, .999) * VS / VH; col[paint] = .74
            # the side panels of the body carry painted enamel tiles
            tri = idx.reshape(-1, 3); side = (v[:, 1] > 1.42) & (v[:, 2] > -.97) & (np.abs(v[:, 0]) > 1.08) & ~paint
            pick = side[tri].all(1)
            used = tri[pick].ravel(); base = len(v)
            z = v[used, 2].reshape(-1, 3); y = v[used, 1].reshape(-1, 3)
            u = (z + 1) * .725; u = np.clip(u - np.floor(u.mean(1, keepdims=True)), 0, 1)
            w = np.clip((y - 1.42) * .43, 0, 1)
            nt = np.stack([u * .5, w * .5 * VS / VH], -1).reshape(-1, 2).astype(np.float32)
            v = np.concatenate([v, v[used]]); a["NORMAL"] = np.concatenate([a["NORMAL"], a["NORMAL"][used]])
            col = np.concatenate([col, col[used] * .25 + .55]); t = np.concatenate([t, nt])
            tri = tri.copy(); tri[pick] = np.arange(base, base + len(used)).reshape(-1, 3); idx = tri.ravel()
        rgba = np.ones((len(v), 4), np.float32); rgba[:, :3] = col
        out.append((name, {"POSITION": v, "NORMAL": a["NORMAL"].astype(np.float32), "TEXCOORD_0": t, "COLOR_0": np.round(rgba * 255).astype(np.uint8)}, flip(idx)))
    for name, attrs, idx in out:
        glb(RAW / f"{name}.glb", [(name, attrs, idx)])

# ---------------------------------------------------------------- photo and plant atlases
def photos():
    for src, name in ((GAME / "event/crowd.webp", "crowd_sarfaranga.webp"), (GAME / "event/deosai/crowd.webp", "crowd_deosai.webp")):
        Image.open(src).convert("RGBA").resize((1536, 1536), Image.LANCZOS).save(OUT / name, quality=82, alpha_quality=90, method=6); print("  ", name, (OUT / name).stat().st_size)
    for src, name, size in ((GAME / "props/nature/scrub.png", "scrub.webp", 768), (GAME / "maps/deosai/leaves.webp", "meadow.webp", 768), (GAME / "maps/deosai/fauna.webp", "fauna.webp", 512)):
        im = Image.open(src).convert("RGBA").resize((size, size), Image.LANCZOS)
        # transparent texels keep the colour of their neighbours, or mipmaps turn the edges dark
        a = np.asarray(im, np.float32); rgb, al = a[..., :3], a[..., 3:] / 255
        fill = rgb * al; w = al.copy()
        for r in (2, 4, 8, 16, 32):
            small = lambda x: np.asarray(Image.fromarray(x).resize((size // r, size // r), Image.BOX).resize((size, size), Image.BILINEAR), np.float32)
            fc = np.stack([small(np.ascontiguousarray((rgb * al)[..., k])) for k in range(3)], -1); wc = small(np.ascontiguousarray(al[..., 0]))[..., None]
            take = (w < .01) & (wc > .001)
            fill = np.where(take, fc / np.maximum(wc, 1e-3), fill); w = np.where(take, 1, w)
        rgb2 = np.where(al > .99, rgb, np.where(al > .01, rgb, fill))
        Image.fromarray(np.concatenate([rgb2, al * 255], -1).astype(np.uint8), "RGBA").save(OUT / name, quality=82, alpha_quality=90, method=6, exact=True); print("  ", name, (OUT / name).stat().st_size)
    save(open_rgb(GAME / "props/nature/stoneDiffuse.jpg", (512, 512)), "rock.webp", 78)

# ---------------------------------------------------------------- trees: leaf sprays | bark, distant cut-outs, their places
def trees():
    nat = GAME / "props/nature"
    atlas = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    spray = Image.open(nat / "spray.png").convert("RGBA").resize((512, 512), Image.LANCZOS)
    # keep the leaf colour under transparent texels so mipmaps do not turn edges dark
    flat = Image.new("RGBA", (512, 512), (168, 172, 160, 0)); a = np.asarray(spray).copy(); a[a[..., 3] < 8, :3] = (168, 172, 160); atlas.paste(Image.fromarray(a, "RGBA"), (0, 0))
    atlas.paste(Image.open(nat / "woodDiffuse.jpg").convert("RGBA").resize((512, 512), Image.LANCZOS), (512, 0))
    atlas.save(OUT / "tree.webp", quality=82, alpha_quality=90, method=6, exact=True); print("   tree.webp", (OUT / "tree.webp").stat().st_size)
    far = Image.new("RGBA", (768, 384), (0, 0, 0, 0))
    for i, name in enumerate(("poplar", "willow", "apricot")):
        im = Image.open(nat / f"{name}.png").convert("RGBA").resize((256, 384), Image.LANCZOS)
        b = np.asarray(im).copy(); b[b[..., 3] < 8, :3] = (150, 150, 140); far.paste(Image.fromarray(b, "RGBA"), (i * 256, 0))
    far.save(OUT / "treefar.webp", quality=80, alpha_quality=90, method=6, exact=True); print("   treefar.webp", (OUT / "treefar.webp").stat().st_size)
    import zlib
    index = json.loads((GAME / "world_data/flora_index.json").read_text()); raw = (GAME / "world_data/flora.bin").read_bytes(); out = []
    for at, size, _ in index.values():
        blob = zlib.decompress(raw[at:at + size]); o = 20
        for kind in range(5):
            n = struct.unpack_from("<i", blob, kind * 4)[0]; rows = np.frombuffer(blob, "<f4", n * 16, o).reshape(-1, 16); o += n * 64
            if kind > 2: continue
            for r in rows:
                x, z = float(r[3]), float(r[11])
                if 2816 < x < 2816 + 3072 and -5120 < z < -5120 + 3072:       # kinds: 0 poplar, 1 apricot, 2 willow
                    out.append([kind, round(x, 1), round(z, 1), round(float(np.linalg.norm(r[[0, 4, 8]])), 2), "%02x%02x%02x" % tuple(int(min(1, c) * 255) for c in r[12:15])])
    (OUT / "flora.json").write_text(json.dumps(out, separators=(",", ":"))); print("   flora.json", len(out), (OUT / "flora.json").stat().st_size)

if __name__ == "__main__":
    people_atlas()
    near, mid = [], []
    for style in range(1, 9):
        for lod, out in ((1, near), (2, mid)):
            attrs, idx = person(f"person{style}{lod}"); out.append((f"p{style}", attrs, flip(idx)))
    glb(RAW / "people_near.glb", near); glb(RAW / "people_mid.glb", mid)
    vehicles(); photos(); trees()
