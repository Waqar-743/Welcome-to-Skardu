"""Colab workstation for the browser game: build, tests and real Chrome on a T4. Give each agent its own RIG name.

  export RIG=r3-myteam                       (then always `stop` at the end, also after a failure)
  python app/tools/rig.py start              T4 runtime with Node 22 and Chrome
  python app/tools/rig.py push               send changed files of app/ (not node_modules), then npm ci if needed and a build
  python app/tools/rig.py shot OUT "URL-QUERY" ["URL-QUERY" ...]    pictures + measurements, see tools/shoot.mjs; saved to app/.rig/<RIG>/OUT
  python app/tools/rig.py sh "command" [seconds]   in /content/app, default limit 500 s
  python app/tools/rig.py put LOCAL REMOTE | get REMOTE LOCAL
  python app/tools/rig.py daemon             bring the command runner back if the rig stops answering
  python app/tools/rig.py stop
"""
import hashlib, json, os, pathlib, re, subprocess, sys, time, zipfile
sys.stdout.reconfigure(encoding="utf-8", errors="replace"); APP = pathlib.Path(__file__).resolve().parents[1]; S = os.environ.get("RIG", "r3-lead"); B = APP / ".rig" / S; B.mkdir(parents=True, exist_ok=True); STATE = B / "state.json"
COLAB = os.getenv("COLAB_CLI") or str(pathlib.Path.home() / "tools/colab-cli/Scripts/colab.exe")
env = dict(os.environ, PYTHONUTF8="1", PYTHONIOENCODING="utf-8", MSYS_NO_PATHCONV="1", COLUMNS="200")
def colab(*c, quiet=False, limit=1500):
    tries, limit = (5, 150) if c[0] in ("upload", "download") else (3 if limit < 140 else 1, limit)
    for t in range(tries):
        p = subprocess.Popen([COLAB, *map(str, c)], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
        try: out, _ = p.communicate(timeout=limit)
        except subprocess.TimeoutExpired: subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True); print(f"colab {c[0]} hung, try {t + 1}", flush=True); continue
        if not quiet or (p.returncode and t == tries - 1): print(re.sub(r"token=\S+", "token=...", out[-9000:]), flush=True)
        if p.returncode == 0: return
    raise SystemExit(f"colab {c[0]} failed")
DAEMON = r"""
import glob,os,subprocess,threading,time
os.makedirs('/content/q',exist_ok=True); os.makedirs('/content/app',exist_ok=True)
def run(f):
    k=f[:-3]; o=open(k+'.out','w'); limit=int(open(f).readline()[1:]); p=subprocess.Popen(['bash',f],cwd='/content/app',stdout=o,stderr=subprocess.STDOUT,start_new_session=True,env=dict(os.environ,PATH='/content/node/bin:'+os.environ['PATH']))
    try: p.wait(limit)
    except subprocess.TimeoutExpired: os.killpg(p.pid,9); o.write('TIME LIMIT'+chr(10))
    o.flush(); t=open(k+'.out',errors='replace').read()[-9000:]+chr(10)+'EXIT '+str(p.poll()); open(k+'.tmp','w').write(t); os.rename(k+'.tmp',k+'.done')
while True:
    for f in glob.glob('/content/q/*.sh'):
        g=f+'.taken'
        if not os.path.exists(g): open(g,'w').close(); time.sleep(.3); threading.Thread(target=run,args=(f,),daemon=True).start()
    time.sleep(.4)
"""
def daemon():
    """Commands travel as files, not over the notebook line, which hangs when the internet blinks."""
    f = B / "daemon.py"; f.write_text("import subprocess\nopen('/content/daemon.py','w').write(" + repr(DAEMON) + ")\nsubprocess.Popen(['python3','/content/daemon.py'],start_new_session=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL); print('daemon up')", encoding="utf-8")
    for t in range(4):
        p = subprocess.Popen([COLAB, "exec", "-s", S, "--timeout", "60", "-f", str(f)], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
        try: out, _ = p.communicate(timeout=45)
        except subprocess.TimeoutExpired: subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True); subprocess.run([COLAB, "restart-kernel", "-s", S], env=env, capture_output=True, timeout=120); continue
        if "daemon up" in out: print("rig ready", flush=True); return
    raise SystemExit("no answer from the rig")
def sh(cmd, limit=500):
    k = f"{int(time.time() * 1000)}"; f = B / f"{k}.sh"; f.write_bytes(f"#{limit}\n{cmd}\n".encode()); colab("upload", "-s", S, f, f"/content/q/{k}.sh", quiet=True); f.unlink(); out = B / f"{k}.done"; t0 = time.time()
    while time.time() - t0 < limit + 90:
        time.sleep(1.5)
        try: p = subprocess.run([COLAB, "download", "-s", S, f"/content/q/{k}.done", str(out)], env=env, capture_output=True, timeout=40)
        except subprocess.TimeoutExpired: continue
        if p.returncode == 0 and out.exists(): print(out.read_text(encoding="utf-8", errors="replace"), flush=True); out.unlink(); return
    print("NO RESULT in time", flush=True)
SETUP = r'''
cd /content; mkdir -p node; curl -sSfL https://nodejs.org/dist/v22.14.0/node-v22.14.0-linux-x64.tar.xz | tar xJ --strip-components=1 -C node
which google-chrome >/dev/null || { curl -sSfL https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb -o c.deb; apt-get -qq update >/dev/null 2>&1; apt-get install -y -qq ./c.deb >/dev/null 2>&1; }
mkdir -p /usr/share/glvnd/egl_vendor.d; echo '{"file_format_version":"1.0.0","ICD":{"library_path":"/usr/lib64-nvidia/libEGL_nvidia.so.0"}}' > /usr/share/glvnd/egl_vendor.d/10_nvidia.json
node -v; google-chrome --version; nvidia-smi -L; nproc
'''
SKIP = {"node_modules", "dist", ".rig", ".vite"}
def push():
    old = json.loads(STATE.read_text()) if STATE.exists() else {}
    new = {f.relative_to(APP).as_posix(): hashlib.md5(f.read_bytes()).hexdigest() for f in APP.rglob("*") if f.is_file() and not SKIP & set(f.relative_to(APP).parts)}
    changed = [k for k in new if old.get(k) != new[k]]; gone = [k for k in old if k not in new]; print(len(changed), "changed", len(gone), "gone", flush=True)
    parts, size, part = [], 0, []
    for k in changed:
        n = (APP / k).stat().st_size
        if part and size + n > 5e6: parts.append(part); part, size = [], 0
        part.append(k); size += n
    if part: parts.append(part)
    for i, names in enumerate(parts):
        with zipfile.ZipFile(B / "s.zip", "w", zipfile.ZIP_DEFLATED) as z: [z.write(APP / k, k) for k in names]
        colab("upload", "-s", S, B / "s.zip", f"/content/s{i}.zip", quiet=True)
        old.update({k: new[k] for k in names}); STATE.write_text(json.dumps(old)); print("sent", i + 1, "of", len(parts), flush=True)      # a dropped line costs one part only
    rm = " ".join(f"'{g}'" for g in gone)
    sh("for f in /content/s[0-9]*.zip; do [ -f $f ] && unzip -qo $f && rm $f; done; " + (f"rm -f {rm}; " if rm else "") + "[ package-lock.json -ot node_modules/.ok ] || { npm ci --no-audit --no-fund 2>&1 | tail -2; touch node_modules/.ok; }; npx vite build 2>&1 | tail -15", 90)
    STATE.write_text(json.dumps(new))
def main(a):
    a = [re.sub(r"^[A-Z]:/Program Files/Git/content", "/content", x) for x in a]      # Git Bash rewrites /content
    if a[0] == "start": STATE.unlink(missing_ok=True); colab("new", "-s", S, *([] if a[1:] == ["cpu"] else ["--gpu", "T4"])); daemon(); sh(SETUP)
    elif a[0] == "daemon": daemon()
    elif a[0] == "push": push()
    elif a[0] == "sh": sh(a[1], int(a[2]) if len(a) > 2 else 500)
    elif a[0] == "put": colab("upload", "-s", S, a[1], a[2], quiet=True)
    elif a[0] == "get": pathlib.Path(a[2]).parent.mkdir(parents=True, exist_ok=True); colab("download", "-s", S, a[1], a[2], quiet=True); print(a[2])
    elif a[0] == "shot":
        q = " ".join("'" + x.replace("'", "") + "'" for x in a[2:]); sh(f"rm -rf /content/shots; node tools/shoot.mjs /content/shots {q}; cd /content/shots && zip -q /content/shots.zip -r . ; true")
        colab("download", "-s", S, "/content/shots.zip", B / "shots.zip", quiet=True); out = B / a[1]; out.mkdir(parents=True, exist_ok=True); zipfile.ZipFile(B / "shots.zip").extractall(out); sh("rm -f /content/shots.zip"); print("saved to", out)
    elif a[0] == "stop": colab("stop", "-s", S)
    else: print(__doc__)
main(sys.argv[1:] or ["help"])
