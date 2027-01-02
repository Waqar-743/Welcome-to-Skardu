"""A small Colab session of our own (CPU unless a GPU is asked for), for the asset jobs of the stage team.

  python tools/trackside/colab.py start SESSION [T4]
  python tools/trackside/colab.py put SESSION LOCAL REMOTE
  python tools/trackside/colab.py sh SESSION "command" [seconds]
  python tools/trackside/colab.py get SESSION REMOTE LOCAL
  python tools/trackside/colab.py stop SESSION          always do this at the end
"""
import os, pathlib, subprocess, sys
COLAB = os.getenv("COLAB_CLI") or str(pathlib.Path.home() / "tools/colab-cli/Scripts/colab.exe")
B = pathlib.Path(__file__).resolve().parents[2] / ".rig" / "trackside"; B.mkdir(parents=True, exist_ok=True)
env = dict(os.environ, PYTHONUTF8="1", PYTHONIOENCODING="utf-8", MSYS_NO_PATHCONV="1", COLUMNS="200")

def colab(*c, limit=1500, quiet=False):
    tries, limit = (4, 300) if c[0] in ("upload", "download") else (1, limit)
    for t in range(tries):
        p = subprocess.Popen([COLAB, *map(str, c)], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
        try:
            out, _ = p.communicate(timeout=limit)
        except subprocess.TimeoutExpired:
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True); print(f"colab {c[0]} hung, try {t + 1}", flush=True); continue
        if not quiet or p.returncode: print(out[-9000:], flush=True)
        if p.returncode == 0: return
    raise SystemExit(f"colab {c[0]} failed")

def sh(session, cmd, limit):
    f = B / f"cmd{os.getpid()}.py"
    f.write_text(f"""
import subprocess,time,os
os.makedirs('/content/st',exist_ok=True); o=open('/content/st.log','w'); p=subprocess.Popen(['bash','-c',{cmd!r}],cwd='/content/st',stdout=o,stderr=subprocess.STDOUT); t=time.time()
while p.poll() is None and time.time()-t<{limit}:
    time.sleep(1)
    if int(time.time()-t)%15==0: print('.',end='',flush=True)
if p.poll() is None: p.kill(); print('TIME LIMIT')
print(open('/content/st.log',errors='replace').read()[-8500:]); print('EXIT',p.poll())
""", encoding="utf-8")
    colab("exec", "-s", session, "--timeout", limit + 60, "-f", f, limit=limit + 120); f.unlink()

def main(a):
    verb, s = a[0], a[1]
    if verb == "start": colab("new", "-s", s, *(["--gpu", a[2]] if len(a) > 2 else []))
    elif verb == "put": colab("upload", "-s", s, a[2], a[3], quiet=True); print("sent", a[2])
    elif verb == "get": pathlib.Path(a[3]).parent.mkdir(parents=True, exist_ok=True); colab("download", "-s", s, a[2], a[3], quiet=True); print("got", a[3])
    elif verb == "sh": sh(s, a[2], int(a[3]) if len(a) > 3 else 500)
    elif verb == "stop": colab("stop", "-s", s)
    else: print(__doc__)

main(sys.argv[1:])
