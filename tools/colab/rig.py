"""A Colab workstation that keeps the project between commands, so the laptop does not have to import, test, render or export.

  python tools/colab/rig.py start [T4]          new GPU runtime with Godot, Xvfb and VirtualGL
  python tools/colab/rig.py sync                send files that changed since the last sync, then import
  python tools/colab/rig.py godot ARGS...       run Godot there (headless flags are up to you)
  python tools/colab/rig.py shots n "flags" ... render dev screenshots, bring them to build/shots, make a sheet
  python tools/colab/rig.py sh "command"        run a shell command in /content/p
  python tools/colab/rig.py get REMOTE LOCAL    fetch one file
Set the environment variable RIG to give each agent its own runtime, e.g. RIG=sar-cars; its pictures go to build/shots/sar-cars.
  python tools/colab/rig.py stop                ALWAYS do this when finished
"""
import hashlib, json, os, pathlib, shutil, subprocess, sys, zipfile
R = pathlib.Path(__file__).resolve().parents[2]; S = os.environ.get("RIG", "sar-lead"); B = R / "build" / S; B.mkdir(parents=True, exist_ok=True); SHOTS = R / "build/shots" / ("" if S == "sar-lead" else S); SHOTS.mkdir(parents=True, exist_ok=True); STATE = B / "state.json"
COLAB = os.getenv("COLAB_CLI") or shutil.which("colab") or pathlib.Path.home() / "tools/colab-cli/Scripts/colab.exe"
env = dict(os.environ, PYTHONUTF8="1", PYTHONIOENCODING="utf-8", MSYS_NO_PATHCONV="1", COLUMNS="200")
def colab(*c, quiet=False, limit=1500):
    # the CLI can hang after a dropped connection: transfers are safe to repeat, so give them short limits and retries
    tries, limit = (4, 240) if c[0] in ("upload", "download") else (1, limit)
    for t in range(tries):
        p = subprocess.Popen([COLAB, *map(str, c)], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
        try: out, _ = p.communicate(timeout=limit)
        except subprocess.TimeoutExpired:
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True); print(f"colab {c[0]} hung, try {t + 1} of {tries}", flush=True); continue
        if not quiet or p.returncode: print(out[-9000:], flush=True)
        if p.returncode == 0: return
    raise SystemExit(f"colab {c[0]} failed")
def sh(cmd, limit=1200):
    f = B / f"cmd{os.getpid()}.py"      # detached with a heartbeat: a silent cell can lose its connection
    f.write_text(f"""
import subprocess,time
o=open('/content/log{os.getpid()}.txt','w'); p=subprocess.Popen(['bash','-c',{cmd!r}],cwd='/content/p',stdout=o,stderr=subprocess.STDOUT); t=time.time()
while p.poll() is None and time.time()-t<{limit}:
    time.sleep(1)
    if int(time.time()-t)%15==0: print('.',end='',flush=True)
if p.poll() is None: p.kill(); print('TIME LIMIT')
print(open('/content/log{os.getpid()}.txt',errors='replace').read()[-7000:]); print('EXIT',p.poll())
""", encoding="utf-8"); colab("exec", "-s", S, "--timeout", limit + 60, "-f", f, limit=limit + 120)
GODOT = "LD_LIBRARY_PATH=/usr/lib64-nvidia:$LD_LIBRARY_PATH vglrun -d egl0 /content/godot --path game"
SETUP = r'''
set -e; cd /content; mkdir -p p
apt-get -qq update >/dev/null 2>&1; apt-get -qq install -y xvfb libxcursor1 libxinerama1 libxrandr2 libxi6 libasound2 libpulse0 libegl1 libgl1 libglu1-mesa libxkbcommon0 libxtst6 libxv1 >/dev/null 2>&1 || true
curl -sSfL https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip -o g.zip; unzip -qo g.zip; mv -f Godot_v4.8-stable_linux.x86_64 godot; chmod +x godot
curl -sSfL https://github.com/VirtualGL/virtualgl/releases/download/3.1.1/virtualgl_3.1.1_amd64.deb -o v.deb; dpkg -i v.deb >/dev/null 2>&1 || apt-get -qq -f install -y
(pgrep Xvfb || (nohup Xvfb :9 -screen 0 1920x1080x24 +extension GLX >/dev/null 2>&1 &)) ; ldconfig 2>/dev/null; mkdir -p /usr/share/glvnd/egl_vendor.d; echo '{"file_format_version":"1.0.0","ICD":{"library_path":"/usr/lib64-nvidia/libEGL_nvidia.so.0"}}' > /usr/share/glvnd/egl_vendor.d/10_nvidia.json; nvidia-smi -L || true; ls /usr/lib64-nvidia 2>/dev/null | grep -iE "egl|glx" | head; ls /usr/share/glvnd/egl_vendor.d /etc/glvnd/egl_vendor.d 2>/dev/null; nproc; ./godot --version
'''
def files():
    keep = ["game", "tools", "docs"]
    for k in keep:
        for f in (R / k).rglob("*"):
            if f.is_file() and ".godot" not in f.parts and "__pycache__" not in f.parts: yield f
def raw():
    return []
def _old_raw():
    return [R / 'data/raw' / n for n in ('osm.json', 'overture.parquet')]
def sync():
    old = json.load(open(STATE)) if STATE.exists() else {}; new = {f.relative_to(R).as_posix(): hashlib.md5(f.read_bytes()).hexdigest() for f in [*files(), *raw()]}
    ch = [k for k in new if old.get(k) != new[k]]; gone = [k for k in old if k not in new]; print(len(ch), "changed", len(gone), "removed"); part, size, n = [], 0, 0
    def send(names, n):
        z_ = B / f"s{n}.zip"
        with zipfile.ZipFile(z_, "w", zipfile.ZIP_DEFLATED, compresslevel=3) as z: [z.write(R / k, k) for k in names]
        colab("upload", "-s", S, z_, f"/content/s{n}.zip", quiet=True); print("sent", len(names), "files", z_.stat().st_size >> 10, "KB", flush=True); z_.unlink()
    for k in ch:
        part.append(k); size += (R / k).stat().st_size
        if size > 30e6: send(part, n); part, size, n = [], 0, n + 1
    if part: send(part, n); n += 1
    rm = " ".join(f"'{k}'" for k in gone)
    if ch or gone:
        sh(f"for i in $(seq 0 {n-1}); do unzip -qo /content/s$i.zip -d /content/p && rm /content/s$i.zip; done; {'rm -f '+rm+';' if rm else ''} /content/godot --headless --path game --import 2>&1 | grep -iE 'script error|parse error|shader error|failed' | head -20; echo imported"); json.dump(new, open(STATE, "w"))
c, a = sys.argv[1], sys.argv[2:]
if c == "start":
    STATE.unlink(missing_ok=True); colab("new", "-s", S, *(["--gpu", a[0]] if a else [])); (B / "x").write_text("")
    f = B / "mk.py"; f.write_text("import os; os.makedirs('/content/p',exist_ok=True)"); colab("exec", "-s", S, "-f", f, quiet=True); sh(SETUP)
elif c == "sync": sync()
elif c == "sh": sh(a[0], int(a[1]) if len(a) > 1 else 1200)
elif c == "godot": sh("export DISPLAY=:9; " + ("/content/godot --path game " if "--headless" in a else GODOT + " --audio-driver Dummy ") + " ".join(f"'{x}'" for x in a))
elif c == "shots":
    n = a[::2]; run = "; ".join(f"echo -n '{k}: '; timeout 150 env {GODOT} --audio-driver Dummy --resolution 1600x900 -- {v} --out=/content/shots/{k}.jpg.png 2>&1 | grep -v ALSA | grep -iE 'SHOT|BENCH|error|at:|Device' | head -6" for k, v in zip(n, a[1::2]))
    sh(f"export DISPLAY=:9 VGL_LOGO=0; rm -rf /content/shots; mkdir -p /content/shots; {run}; cd /content/shots; python3 -c \"import glob;from PIL import Image;[Image.open(f).convert('RGB').save(f[:-4],quality=90) for f in glob.glob('*.png')]\"; rm *.png; zip -q0r /content/shots.zip .")
    colab("download", "-s", S, "/content/shots.zip", B / "shots.zip", quiet=True); zipfile.ZipFile(B / "shots.zip").extractall(SHOTS)
    from PIL import Image
    im = [Image.open(SHOTS / f"{k}.jpg").resize((960, 540)) for k in n if (SHOTS / f"{k}.jpg").exists()]; o = Image.new("RGB", (1920, 540 * ((len(im) + 1) // 2)))
    for i, m in enumerate(im): o.paste(m, (i % 2 * 960, i // 2 * 540))
    o.save(SHOTS / "sheet.jpg", quality=88)
elif c == "get": colab("download", "-s", S, a[0], a[1])
elif c == "stop": colab("stop", "-s", S, quiet=True); STATE.unlink(missing_ok=True); print("stopped")
