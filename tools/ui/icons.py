"""Export the rally pictograms and review sheet. Requires Pillow, NumPy and SciPy."""
import re
import xml.etree.ElementTree as ET
from hashlib import md5
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt


ROOT = Path(__file__).resolve().parents[2]
ART = Path(__file__).with_name("icons")
UI = ROOT / "game/ui"
ORDER = """
jeep suv pickup car
start rivals laps settings
difficulty_easy difficulty_medium difficulty_hard quality
weather_clear weather_rain weather_snow rain_lamps
resolution fps speedometer camera_shake
volume voice ghost back
resume retry home replay
gold silver bronze podium
wreck repair health recover
stopwatch penalty record lap_invalid
checkpoint missed position false_start
wrong_way river edge handbrake
keyboard gearbox horn camera
view_chase view_far view_cockpit view_bonnet
view_onboard view_drone look_back logo
""".split()


def contours(data):
    """Flatten absolute SVG paths. Each command spells out its own control points."""
    tokens = iter(re.findall(r"[a-zA-Z]|-?\d+(?:\.\d+)?", data))
    points = []

    def point():
        return float(next(tokens)), float(next(tokens))

    for command in tokens:
        if command == "M":
            if points:
                yield points
            points = [point()]
        elif command == "L":
            points.append(point())
        elif command in ("Q", "C"):
            control = [points[-1], point(), point()]
            if command == "C":
                control.append(point())
            for i in range(1, 49):
                t = i / 48
                curve = control
                while len(curve) > 1:
                    curve = [((1-t)*x+t*u, (1-t)*y+t*v)
                             for (x, y), (u, v) in zip(curve, curve[1:])]
                points.append(curve[0])
        elif command == "Z":
            points.append(points[0])
        else:
            raise ValueError(command)
    if points:
        yield points


def shape(node, scale):
    """One flat fill (even-odd for cutouts) or a round stroke."""
    size = (64*scale, 64*scale)
    mask = Image.new("1", size)
    draw = ImageDraw.Draw(mask)
    kind = node.tag.split("}")[-1]

    def px(key):
        return round(float(node.get(key, 0))*scale)

    if kind == "rect":
        x, y = px("x"), px("y")
        draw.rounded_rectangle((x, y, x+px("width")-1, y+px("height")-1), px("rx"), 1)
    elif kind == "circle":
        x, y, r = px("cx"), px("cy"), px("r")
        draw.ellipse((x-r, y-r, x+r-1, y+r-1), 1)
    elif kind == "path":
        for path in contours(node.attrib["d"]):
            points = [(round(x*scale), round(y*scale)) for x, y in path]
            if "stroke" in node.attrib:
                width = px("stroke-width")
                r = width//2
                draw.line(points, 1, width, joint="curve")
                for x, y in points:
                    draw.ellipse((x-r, y-r, x+r-1, y+r-1), 1)
            else:
                layer = Image.new("1", size)
                ImageDraw.Draw(layer).polygon(points, 1)
                mask = ImageChops.logical_xor(mask, layer)
    else:
        raise ValueError(kind)
    return mask


def render(name):
    root = ET.parse(ART / (name + ".svg")).getroot()
    assert root.get("viewBox") == "0 0 64 64"
    size = 256 if name == "logo" else 128
    scale = size*8//64
    canvas = Image.new("RGBA", (64*scale, 64*scale))
    for node in root:
        color = node.get("stroke") or node.get("fill") or root.attrib["fill"]
        canvas.paste(color, (0, 0, *canvas.size), shape(node, scale))
    if name != "logo":
        x0, y0, x1, y1 = canvas.getbbox()
        assert min(x0, y0, 64*scale-x1, 64*scale-y1) >= 4*scale, name
    # Average the 8x8 samples, dividing RGB only by the number of covered samples.
    summed = np.asarray(canvas).reshape(size, 8, size, 8, 4).sum((1, 3), dtype=np.uint32)
    count = summed[:, :, 3] // 255
    rgb = ((summed[:, :, :3] + count[:, :, None]//2)
           // np.maximum(count[:, :, None], 1)).astype(np.uint8)
    alpha = ((count*255+32)//64).astype(np.uint8)
    nearest = distance_transform_edt(alpha == 0, return_distances=False, return_indices=True)
    rgba = np.dstack((rgb[tuple(nearest)], alpha))
    return Image.fromarray(rgba)


def update_import(path):
    target = path.with_suffix(".webp.import")
    if target.exists():
        data = target.read_text()
        if "mipmaps/generate=true" in data:
            return
    else:
        data = (UI / "icon_jeep.webp.import").read_text()
        data = re.sub(r"^uid=.*\n", "", data, flags=re.M)
        digest = md5(("res://ui/" + path.name).encode()).hexdigest()
        data = re.sub(r"icon_jeep\.webp-[0-9a-f]+", path.name + "-" + digest, data)
        data = data.replace("icon_jeep.webp", path.name)
    data = data.replace("mipmaps/generate=false", "mipmaps/generate=true")
    target.write_text(data, newline="\n")


def main():
    assert sorted(ORDER) == sorted(p.stem for p in ART.glob("*.svg"))
    sheet = Image.new("RGB", (4*368, 126*((len(ORDER)+3)//4)))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(str(ROOT / "game/fonts/Plex.ttf"), 15)
    for i, name in enumerate(ORDER):
        icon = render(name)
        if name == "logo":
            path = ROOT / "game/web/icon.png"
            icon.save(path)
        else:
            path = UI / ("icon_" + name + ".webp")
            icon.save(path, lossless=True, exact=True, method=6)
            update_import(path)
        with Image.open(path) as saved:
            assert np.array_equal(np.asarray(icon), np.asarray(saved)), name
            x, y = i%4*368, i//4*126
            for side, bg in enumerate(("#092331", "#193c4a")):
                left = x + 184*side
                sheet.paste(bg, (left, y, left+184, y+126))
                for center, width in [(50, 96), (122, 32), (162, 24)]:
                    small = saved.resize((width, width), Image.Resampling.LANCZOS)
                    sheet.paste(small, (left+center-width//2, y+50-width//2), small)
                draw.text((left+92, y+108), name, font=font, fill="#fff2d9", anchor="mm")
                if name == "logo":
                    tab = saved.resize((16, 16), Image.Resampling.LANCZOS)
                    sheet.paste(tab, (left+154, y+100), tab)
    (ROOT / "build").mkdir(exist_ok=True)
    sheet.save(ROOT / "build/icons_sheet.png")
    print(f"Exported {len(ORDER)-1} icons, web logo and build/icons_sheet.png")


if __name__ == "__main__":
    main()
