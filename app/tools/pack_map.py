"""Packs the surveyed maps for the browser. Run from the project root: python app/tools/pack_map.py
Height grids become second differences in byte planes, gzip-compressed: 4-6 times smaller than the raw floats."""
import gzip, json, pathlib, struct, zlib
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
ROOT = pathlib.Path(__file__).resolve().parents[2]
def inflate(p): return zlib.decompress(p.read_bytes())
def delta(a, planes):
    a = a.astype(np.int64); d = a.copy(); d[:, 1:] -= a[:, :-1]; e = d.copy(); e[1:] -= d[:-1]
    z = ((e << 1) ^ (e >> 63)).ravel()
    assert z.max() < 1 << (8 * planes), z.max()
    return b"".join(((z >> (8 * k)) & 255).astype(np.uint8).tobytes() for k in range(planes))
def put(path, data): path.write_bytes(gzip.compress(data, 9, mtime=0)); print("  ", path.name, path.stat().st_size)
def tiles(src, name):
    """Old tiles: vertices f32x3, [uv f32x2], custom u8x4, indices i32."""
    index = json.loads((src / f"{name}_index.json").read_text()); raw = (src / f"{name}.bin").read_bytes()
    for k, (at, size, full) in index.items(): yield k, zlib.decompress(raw[int(at):int(at) + int(size)])
for name, src in (("sarfaranga", ROOT / "game/world_data"), ("deosai", ROOT / "game/maps/deosai")):
    out = ROOT / "app/public/data" / name; out.mkdir(parents=True, exist_ok=True); print(name)
    fine = np.frombuffer(inflate(src / "rally_height.bin"), "<f4").reshape(1537, 1537)
    far = np.frombuffer(inflate(src / "height.bin"), "<f4").reshape(2049, 2049)
    put(out / "near.bin", delta(np.round(fine * 256), 3)); put(out / "far.bin", delta(np.round(far * 4), 3))
    surf = np.frombuffer(inflate(src / "surface.bin"), np.uint8).reshape(4096, 4096)
    x0, z0 = (2816 + 8192) // 4, (-5120 + 8192) // 4; crop = surf[z0:z0 + 768, x0:x0 + 768]
    put(out / "surface.bin", crop.tobytes()); print("   surfaces", np.unique(crop, return_counts=True))
    # water: one level per 16 m, and the real shore mesh
    verts, faces, n0 = [], [], 0
    for k, b in tiles(src, "water"):
        n, ni = struct.unpack_from("<ii", b); v = np.frombuffer(b, "<f4", n * 3, 8).reshape(-1, 3)
        i = np.frombuffer(b, "<i4", ni, 8 + n * 12 + n * 4); verts.append(v); faces.append(i + n0); n0 += n
    v = np.concatenate(verts); f = np.concatenate(faces); print("   water", v.shape, f.shape, v.min(0), v.max(0))
    lo = v.min(0); q = np.round((v - lo) * [3.5, 64, 3.5]).astype(np.int64); assert q.max() < 65536
    dq = np.diff(q, axis=0, prepend=q[:1] * 0) & 65535; df = np.diff(f, prepend=0); df = ((df << 1) ^ (df >> 31)).astype("<u4")
    planes = [((dq[:, c] >> s) & 255).astype(np.uint8).tobytes() for c in range(3) for s in (0, 8)] + [((df >> s) & 255).astype(np.uint8).tobytes() for s in (0, 8, 16)]
    put(out / "water.bin", struct.pack("<iifff", len(v), len(f), *lo) + b"".join(planes))
    # distant mountains, 240 m relief out to 30 km
    raw = (src / "horizon.bin").read_bytes(); b = zlib.decompress(raw[4:]); o = 0; parts = []
    while o < len(b):
        n, ni = struct.unpack_from("<ii", b, o); o += 8
        p = np.frombuffer(b, "<f4", n * 3, o).reshape(-1, 3); o += n * 24
        c = np.frombuffer(b, "<f4", n * 4, o).reshape(-1, 4)[:, :3]; o += n * 16
        i = np.frombuffer(b, "<i4", ni, o); o += ni * 4; parts.append((p, c, i))
    blob = struct.pack("<i", len(parts))
    for p, c, i in parts:
        lo, hi = p.min(0), p.max(0); q = np.round((p - lo) / (hi - lo) * 65535).astype(np.int64); dq = np.diff(q, axis=0, prepend=q[:1] * 0) & 65535
        di = np.diff(i, prepend=0); di = ((di << 1) ^ (di >> 31)).astype("<u4"); col = np.round(np.clip(c, 0, 1) * 255).astype(np.uint8); dc = np.diff(col.astype(int), axis=0, prepend=0) & 255
        blob += struct.pack("<ii6f", len(p), len(i), *lo, *hi)
        blob += b"".join(((dq[:, k] >> s) & 255).astype(np.uint8).tobytes() for k in range(3) for s in (0, 8)) + b"".join(dc[:, k].astype(np.uint8).tobytes() for k in range(3)) + b"".join(((di >> s) & 255).astype(np.uint8).tobytes() for s in (0, 8, 16))
    print("   horizon", len(parts), sum(len(p) for p, _, _ in parts), sum(len(i) // 3 for _, _, i in parts)); put(out / "horizon.bin", blob)
    # track and stage facts
    r = json.loads((src / "rally.json").read_text()); m = json.loads((ROOT / f"game/maps/{name}/map.json").read_text()); w = json.loads((src / "world.json").read_text())
    pts = np.array(r["points"]); stage = {k: m[k] for k in m if k not in ("palette", "tags", "shadow_test", "test_apexes", "river_reach", "splash_ceiling")}
    stage.update(step=r["step"], length=r["length"], half_width=r["half_width"], checkpoints=[c for c in r["checkpoints"]], jumps=r["jumps"],
        x=np.round(pts[:, 0], 3).tolist(), y=np.round(pts[:, 1], 3).tolist(), z=np.round(pts[:, 2], 3).tolist(), curvature=[round(c, 5) for c in r["curvature"]], sand=[round(c, 3) for c in r["sand"]],
        landmarks=[{k: l[k] for k in ("id", "name", "kind", "x", "y", "z")} for l in w.get("landmarks", [])])
    (out / "stage.json").write_text(json.dumps(stage, separators=(",", ":"))); print("   stage.json", (out / "stage.json").stat().st_size)
    Image.open(src / "ground_color.webp").convert("RGB").resize((2048, 2048), Image.LANCZOS).save(out / "satellite.webp", quality=80, method=6)
    Image.open(src / "splat.png").resize((1024, 1024), Image.BOX).save(out / "land.webp", quality=82, method=6, exact=True)
    if (src / "flora_index.json").exists():
        for k, b in list(tiles(src, "flora"))[:2]: print("   flora", k, len(b), b[:64].hex())
    for n in ("satellite.webp", "land.webp"): print("  ", n, (out / n).stat().st_size)
