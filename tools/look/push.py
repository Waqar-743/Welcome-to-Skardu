"""Stage small art-only updates during a full rig sync, via the same sar-look session."""
import os
from pathlib import Path
import runpy
import sys
import zipfile

assert os.environ['RIG']=='sar-look'
args = sys.argv[1:]
sys.argv[:]=['tools/colab/rig.py','look']
rig=runpy.run_path(sys.argv[0])
archive=rig['B']/'look-push.zip'
with zipfile.ZipFile(archive,'w') as out:
    for item in args:
        path=Path(item)
        for f in path.rglob('*') if path.is_dir() else (path,):
            if f.is_file() and '__pycache__' not in f.parts:
                out.write(f,f.as_posix())
rig['colab']('upload','-s',rig['S'],archive,'/content/look-push.zip',quiet=True)
rig['sh']('unzip -oq /content/look-push.zip')
archive.unlink()
