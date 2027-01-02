"""Builds public/audio from the sounds of the Godot game: python tools/trackside/audio.py
Every file is written twice: .ogg (Opus) and .m4a (AAC, for browsers without Ogg Opus); a browser downloads one set.
Loops are padded with their own wrapped ends (PAD seconds each side), so that any window of one period inside the
padded file joins without a seam, whatever a codec does at the first and last samples. src/audio loops [PAD, end-PAD]."""
import pathlib, subprocess, numpy as np
APP = pathlib.Path(__file__).resolve().parents[2]; GAME = APP.parent / "game"; OUT = APP / "public/audio"; OUT.mkdir(parents=True, exist_ok=True)
SR, PAD = 48000, .1
CAR = ["motor960", "motor2160", "motor3600", "motor5040", "intake", "whine", "gravel", "skid", "horn", "wind"]
HITS = ["clunk", "crash", "thump"]
CALLS = ("get_ready checkpoint new_record stage_complete crest bumps tightens ford mud rocks narrow hairpin_left hairpin_right "
         "good_pace keep_pushing on_track well_done last_sector beep go").split() + [f"{s}_{i}" for s in ("left", "right") for i in range(1, 7)]
BEDS = ["crowd", "cheer2", "murmur", "flags", "river", "rain", "wind", "snow"]   # cheer3 is left out: gliding voices that could be words

def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).copy()

def write(name, x, opus, aac):
    for ext, codec in (("ogg", ["-c:a", "libopus", "-b:a", opus]), ("m4a", ["-c:a", "aac", "-b:a", aac, "-movflags", "+faststart"])):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", *codec, str(OUT / f"{name}.{ext}")], input=x.astype(np.float32).tobytes(), check=True)

def level(x, rms_db=None, peak_db=-3.0):
    peak = np.abs(x).max() or 1; g = 10 ** (peak_db / 20) / peak
    if rms_db is not None: g = min(g, 10 ** (rms_db / 20) / (np.sqrt(np.mean(x * x)) or 1))
    return x * g

def loop(x): n = int(PAD * SR); return np.concatenate([x[-n:], x, x[:n]])

for name in CAR: write("car_" + name, loop(read(GAME / f"vehicles/{name}.wav")), "56k", "80k")
for name in HITS: write("car_" + name, read(GAME / f"vehicles/{name}.wav"), "56k", "80k")
for name in CALLS: write(name, level(read(GAME / f"audio/{name}.ogg"), peak_db=-3), "32k", "48k")
for name in BEDS:
    x = level(read(GAME / f"audio/{name}.ogg"), rms_db=-20)
    # short beds get their end folded into their start, so the join cannot be heard
    n = int(.35 * SR); f = np.linspace(0, 1, n) ** .5
    x[:n] = x[:n] * f + x[-n:] * f[::-1]; x = x[:-n]
    write("bed_" + name, loop(x), "48k", "64k")
write("theme", level(read(GAME / "audio/theme.ogg"), rms_db=-18, peak_db=-2), "64k", "80k")
for ext in ("ogg", "m4a"):
    files = list(OUT.glob("*." + ext)); print(ext, len(files), "files", round(sum(f.stat().st_size for f in files) / 1e6, 2), "MB")
