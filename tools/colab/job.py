"""Run one job on Colab and bring the results back.

  python tools/colab/job.py NAME script.py --out DIR [--in FILE_OR_DIR ...] [--blender] [--gpu T4] [--timeout 1500]

The script runs in /content/job with the inputs beside it (same relative names). Everything it writes to ./out comes back into DIR.
With --blender the script runs inside `blender -b --python`, so `import bpy` works. The runtime is always stopped at the end.
"""
import argparse, os, pathlib, shutil, subprocess, sys, zipfile
A = argparse.ArgumentParser(); A.add_argument("name"); A.add_argument("script"); A.add_argument("--out", required=True)
A.add_argument("--in", dest="inp", nargs="*", default=[]); A.add_argument("--blender", action="store_true"); A.add_argument("--gpu"); A.add_argument("--timeout", type=int, default=1500)
a = A.parse_args(); ROOT = pathlib.Path(__file__).resolve().parents[2]; B = ROOT / "build/jobs" / a.name; B.mkdir(parents=True, exist_ok=True)
COLAB = os.getenv("COLAB_CLI") or shutil.which("colab") or pathlib.Path.home() / "tools/colab-cli/Scripts/colab.exe"
S = "sar-" + a.name
env = dict(os.environ, PYTHONUTF8="1", PYTHONIOENCODING="utf-8", MSYS_NO_PATHCONV="1", COLUMNS="200")
def run(*c, check=True):
    p = subprocess.run([COLAB, *map(str, c)], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace"); print(p.stdout[-12000:], flush=True)
    if check and p.returncode: raise SystemExit(f"colab {c[0]} failed ({p.returncode})")
with zipfile.ZipFile(B / "in.zip", "w", zipfile.ZIP_DEFLATED) as z:
    z.write(a.script, "main_job.py")
    for i in map(pathlib.Path, a.inp):
        for f in ([i] if i.is_file() else [f for f in i.rglob("*") if f.is_file()]): z.write(f, f.relative_to(i.parent))
cmd = ["/content/blender/blender", "-b", "--python-exit-code", "1", "--python", "/content/job/main_job.py"] if a.blender else [ "python", "-u", "main_job.py"]
boot = f'''
import os,subprocess,zipfile,shutil,glob
os.makedirs("/content/job/out",exist_ok=True); zipfile.ZipFile("/content/in.zip").extractall("/content/job")
if {a.blender} and not os.path.exists("/content/blender"):
    v="4.5.3"; subprocess.run(f"cd /content && curl -sSfL https://download.blender.org/release/Blender4.5/blender-{{v}}-linux-x64.tar.xz -o b.tar.xz && tar xf b.tar.xz && mv blender-{{v}}-linux-x64 blender && apt-get -qq install -y libxi6 libxkbcommon0 libsm6 libgl1 libegl1 libxrender1 libxfixes3 > /dev/null 2>&1",shell=True,check=True)
p=subprocess.Popen({cmd!r},cwd="/content/job",stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
import threading,time
def beat():
    while p.poll() is None: time.sleep(20); print(".",flush=True)
threading.Thread(target=beat,daemon=True).start()
for l in p.stdout: print(l,end="",flush=True)
p.wait(); print("JOB EXIT",p.returncode)
if p.returncode: print("JOB FAILED")
shutil.make_archive("/content/out","zip","/content/job/out")
'''
(B / "boot.py").write_text(boot, encoding="utf-8")
run("new", "-s", S, *(["--gpu", a.gpu] if a.gpu else []))
try:
    run("upload", "-s", S, B / "in.zip", "/content/in.zip"); run("exec", "-s", S, "--timeout", a.timeout, "-f", B / "boot.py")
    run("download", "-s", S, "/content/out.zip", B / "out.zip")
finally: run("stop", "-s", S, check=False)
pathlib.Path(a.out).mkdir(parents=True, exist_ok=True); zipfile.ZipFile(B / "out.zip").extractall(a.out); print("saved to", a.out)
