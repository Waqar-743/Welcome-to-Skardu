"""The painted atlas of the stage furniture: banners, warning boards, numbers and plain materials.

  python tools/trackside/atlas.py       writes public/models/trackside/stage.webp
All lettering is English, typeset in IBM Plex (OFL); the banner art is the project's own older sign sheet.
Layout is repeated in src/trackside/atlas.ts - change both.
"""
import pathlib
import numpy as np
import math
from PIL import Image, ImageDraw, ImageFilter, ImageFont

APP = pathlib.Path(__file__).resolve().parents[2]; GAME = APP.parent / "game"
OUT = APP / "public/models/trackside"
FONT = APP.parent / "tools/event/input/Plex.ttf"
S = 4                                    # drawn four times larger, then reduced: smooth edges
rng = np.random.default_rng(45)
atlas = Image.new("RGB", (1024, 1024), (255, 255, 255))

def font(px): return ImageFont.truetype(str(FONT), px)
def put(im, x, y, w, h): atlas.paste(im.resize((w, h), Image.LANCZOS), (x, y))
def text(d, xy, s, size, fill, width=None, stroke=0):
    f = font(size)
    while width and d.textlength(s, font=f) > width: size -= 4; f = font(size)
    d.text(xy, s, font=f, anchor="mm", fill=fill, stroke_width=stroke, stroke_fill=fill)

def weathered(im, amount=.14):
    """Dust, sun bleaching and creases, so nothing looks freshly printed."""
    a = np.asarray(im, np.float32) / 255; h, w = a.shape[:2]
    def noise(cell):
        n = rng.random((h // cell + 2, w // cell + 2)).astype(np.float32)
        return np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255
    dirt = noise(64) * .6 + noise(16) * .3 + noise(4) * .1
    low = (np.linspace(0, 1, h) ** 3)[:, None]
    a = a * (1 - amount * (dirt[..., None] - .45) * 1.6)
    a = a * (1 - low[..., None] * .16) + low[..., None] * .16 * np.array([.62, .52, .38])
    a += (noise(2)[..., None] - .5) * .05
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))

# ---- 8 banners, 512 x 128 -------------------------------------------------
# (title, ground colour, ink, motif row of the old sign sheet)
BANNERS = [("SARFARANGA RALLY", (22, 66, 78), (246, 234, 206), 0), ("DEOSAI RALLY", (24, 70, 92), (248, 236, 204), 4),
           ("DUNE TEA", (196, 130, 28), (44, 30, 18), 2), ("SUMMIT FUEL", (170, 176, 30), (28, 40, 20), 6),
           ("RIDGE TYRES", (142, 40, 30), (248, 230, 200), 1), ("IBEX WOOL", (30, 44, 100), (236, 230, 214), 4),
           ("VALLEY DRY FRUITS", (36, 86, 48), (244, 232, 200), 3), ("PEAK GUEST HOUSE", (156, 92, 34), (250, 238, 214), 5)]
old = Image.open(GAME / "event/signs.webp").convert("RGB")
for i, (title, ground, ink, row) in enumerate(BANNERS):
    im = Image.new("RGB", (512 * S, 128 * S), ground); d = ImageDraw.Draw(im)
    # woven borders like the painted lorries
    for edge in (0, 128 * S - 15 * S):
        d.rectangle((0, edge, 512 * S, edge + 15 * S), fill=(226, 206, 160))
        step = 16 * S
        for k in range(32):
            x = k * step
            d.polygon([(x, edge + 7.5 * S), (x + step / 2, edge + S), (x + step, edge + 7.5 * S), (x + step / 2, edge + 14 * S)], fill=(160, 48, 34) if k % 2 else (26, 92, 96))
            d.ellipse((x + step / 2 - 2 * S, edge + 5.5 * S, x + step / 2 + 2 * S, edge + 9.5 * S), fill=(236, 190, 70))
    # motif: the drawing at the left end of the old sign row, recoloured to this ink
    motif = old.crop((10, row * 256 + 40, 250, row * 256 + 216)).resize((96 * S, 70 * S), Image.LANCZOS)
    m = np.asarray(motif.convert("L"), np.float32); base = np.median(m)
    mask = Image.fromarray((np.clip((np.abs(m - base) - 22) * 4, 0, 255)).astype(np.uint8))
    im.paste(Image.new("RGB", motif.size, ink), (12 * S, 29 * S), mask)
    text(d, (304 * S, 64 * S), title, 58 * S, ink, width=372 * S, stroke=int(1.1 * S))
    put(weathered(im), (i % 2) * 512, (i // 2) * 128, 512, 128)

# ---- warning boards, 128 x 128: black symbol on a white triangle or board ---
def board(draw_symbol, chevron=False):
    im = Image.new("RGB", (128 * S, 128 * S), (150, 32, 24)); d = ImageDraw.Draw(im); ink = (20, 20, 20)
    P = lambda *pts: [(x * S, y * S) for x, y in pts]
    if chevron:
        d.rectangle((0, 0, 128 * S, 128 * S), fill=(238, 233, 220))
        d.polygon(P((24, 8), (72, 8), (116, 64), (72, 120), (24, 120), (68, 64)), fill=(170, 30, 22))
    else:
        d.rectangle(P((9, 9), (119, 119))[0] + P((119, 119))[0], fill=(238, 233, 220))
        draw_symbol(d, P, ink)
    return weathered(im, .12)

def crest(d, P, ink):   # a wide hump in the road with a warning mark: an arrow over a mound read as a grave
    d.polygon(P(*[(14 + k * 5, 106 - 40 * math.sin(math.pi * k / 20) ** 2) for k in range(21)], (114, 112), (14, 112)), fill=ink)
    d.line(P((64, 20), (64, 44)), fill=ink, width=12 * S); d.ellipse(P((57, 50), (71, 64)), fill=ink)
def ford(d, P, ink):
    for y in (62, 82, 102):
        d.line(P(*[(18 + k * 11.5, y + (7 if k % 2 else -7)) for k in range(9)]), fill=(22, 60, 120), width=8 * S, joint="curve")
    d.rounded_rectangle(P((36, 24), (92, 46)), 5 * S, fill=ink); d.ellipse(P((40, 40), (54, 54)), fill=ink); d.ellipse(P((74, 40), (88, 54)), fill=ink)
def hairpin(d, P, ink):
    d.line(P((44, 108), (44, 56)), fill=ink, width=14 * S); d.arc(P((44, 30), (96, 82)), 180, 360, fill=ink, width=14 * S); d.line(P((89, 56), (89, 78)), fill=ink, width=14 * S); d.polygon(P((70, 76), (108, 76), (89, 104)), fill=ink)
def boulders(d, P, ink):
    d.polygon(P((16, 104), (26, 76), (46, 66), (62, 82), (66, 104)), fill=ink); d.polygon(P((56, 104), (70, 58), (92, 50), (112, 80), (114, 104)), fill=ink); d.polygon(P((44, 52), (52, 34), (70, 32), (74, 50), (60, 58)), fill=ink)
def mud(d, P, ink):
    d.ellipse(P((16, 84), (112, 106)), fill=(92, 62, 36))
    d.rounded_rectangle(P((38, 44), (90, 72)), 6 * S, fill=ink); d.ellipse(P((40, 62), (60, 84)), fill=ink); d.ellipse(P((68, 62), (88, 84)), fill=ink)
    for x, y, r in ((26, 70, 6), (18, 54, 4), (104, 64, 5), (98, 48, 3), (34, 48, 3)): d.ellipse(P((x - r, y - r), (x + r, y + r)), fill=(92, 62, 36))
def washboard(d, P, ink):
    d.line(P(*[(14 + k * 8.4, 86 + (-9 if k % 2 else 9)) for k in range(13)]), fill=ink, width=9 * S, joint="curve"); d.ellipse(P((48, 36), (80, 68)), outline=ink, width=8 * S)
def exposed(d, P, ink):
    d.polygon(P((16, 24), (64, 24), (52, 56), (66, 76), (50, 106), (16, 106)), fill=ink); d.line(P((94, 32), (94, 78)), fill=ink, width=14 * S); d.ellipse(P((85, 90), (103, 108)), fill=ink)
for i, f in enumerate([crest, ford, hairpin, boulders, mud, washboard, exposed]):
    put(board(f), i * 128, 512, 128, 128)
put(board(None, chevron=True), 7 * 128, 512, 128, 128)

# ---- numbers 0..11 and four symbol cells, 128 x 128 -------------------------
for i in range(16):
    im = Image.new("RGB", (128 * S, 128 * S), (168, 38, 26)); d = ImageDraw.Draw(im); P = lambda *pts: [(x * S, y * S) for x, y in pts]
    if i < 12:
        d.rectangle(P((6, 6), (122, 122))[0] + P((122, 122))[0], outline=(244, 230, 200), width=5 * S)
        text(d, (64 * S, 66 * S), str(i), 84 * S, (248, 238, 212), width=100 * S, stroke=int(1.5 * S))
    elif i == 12:
        for a in range(8):
            for b in range(8): d.rectangle(P((a * 16, b * 16))[0] + P((a * 16 + 16, b * 16 + 16))[0], fill=(20, 20, 20) if (a + b) % 2 else (240, 238, 230))
    else:
        d.rectangle(P((0, 0), (128, 128))[0] + P((128, 128))[0], fill=(236, 230, 214)); ink = (26, 66, 74)
        if i == 13:                                                    # fuel pump
            d.rounded_rectangle(P((30, 22), (76, 106)), 6 * S, fill=ink); d.rectangle(P((38, 32), (68, 56))[0] + P((68, 56))[0], fill=(236, 230, 214)); d.line(P((76, 48), (94, 58), (94, 92), (102, 92), (102, 38), (88, 24)), fill=ink, width=7 * S, joint="curve"); d.rectangle(P((22, 106))[0] + P((84, 114))[0], fill=ink)
        elif i == 14:                                                  # spanner
            d.line(P((34, 94), (80, 48)), fill=ink, width=17 * S); d.ellipse(P((66, 18), (112, 64)), fill=ink); d.polygon(P((86, 16), (116, 46), (98, 46), (86, 34)), fill=(236, 230, 214)); d.ellipse(P((20, 80), (48, 108)), fill=ink); d.ellipse(P((29, 89), (39, 99)), fill=(236, 230, 214))
        else:                                                          # tea glass with steam
            d.polygon(P((38, 60), (90, 60), (80, 108), (48, 108)), fill=(150, 78, 30)); d.line(P((38, 60), (48, 108), (80, 108), (90, 60)), fill=ink, width=6 * S); d.line(P((32, 114), (96, 114)), fill=ink, width=7 * S)
            for x in (50, 66, 80): d.line(P((x, 50), (x - 6, 40), (x + 4, 30), (x - 2, 18)), fill=ink, width=5 * S, joint="curve")
    put(weathered(im, .1), (i % 8) * 128, 640 + (i // 8) * 128, 128, 128)

# ---- materials, 128 x 128 (light greys: the vertex colour paints them) ------
def grey(a): return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).convert("RGB")
def soft(cell, w=128, h=128):
    n = rng.random((max(2, h // cell), max(2, w // cell))); n = np.tile(n, (3, 3))
    big = Image.fromarray((n * 255).astype(np.uint8)).resize((w * 3, h * 3), Image.BICUBIC)
    return np.asarray(big.crop((w, h, w * 2, h * 2)), np.float32) / 255
yy, xx = np.mgrid[0:128, 0:128]
mats = []
mats.append(np.full((128, 128), 1.0))                                                          # 0 flat
weave = .9 + .05 * np.sin(xx * np.pi / 2) + .05 * np.sin(yy * np.pi / 2)
mats.append(weave + (soft(16) - .5) * .22 + (soft(2) - .5) * .12)                              # 1 canvas
grain = soft(2, 128, 128); streak = np.asarray(Image.fromarray((rng.random((128, 6)) * 255).astype(np.uint8)).resize((128, 128), Image.BICUBIC), np.float32) / 255
planks = .78 + (streak - .5) * .45 + (grain - .5) * .18; planks[:, ::32] *= .45; planks[:, 1::32] *= .7
mats.append(planks)                                                                            # 2 planks
mats.append(.8 + .17 * np.cos(xx * 2 * np.pi / 16) + (soft(24) - .5) * .35)                    # 3 corrugated sheet
tread = np.full((128, 128), .85); tread[((xx + np.abs((yy % 32) - 16)) % 24) < 6] = .45; tread += (soft(3) - .5) * .25
mats.append(tread)                                                                             # 4 rubber
straw = np.asarray(Image.fromarray((rng.random((128, 16)) * 255).astype(np.uint8)).resize((128, 128), Image.BICUBIC), np.float32) / 255
mats.append(.72 + (straw.T - .5) * .5 + (soft(2) - .5) * .35)                                  # 5 straw
for i, m in enumerate(mats): atlas.paste(grey(m), (i * 128, 896))
# 6-7: digits for the timing board, 5 x 2 cells of 51 x 64
d_im = Image.new("RGB", (255 * S, 128 * S), (14, 14, 16)); d = ImageDraw.Draw(d_im)
for i in range(10): text(d, ((i % 5 * 51 + 25.5) * S, (i // 5 * 64 + 33) * S), str(i), 56 * S, (255, 176, 40), stroke=S)
put(d_im, 768, 896, 255, 128)
atlas.save(OUT / "stage.webp", quality=86, method=6)
print("stage.webp", (OUT / "stage.webp").stat().st_size)
