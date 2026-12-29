"""Push only car sources via rig, leaving other teams' imports alone."""
import os, sys, runpy, pathlib, zipfile
assert os.environ["RIG"]=="sar-cars"
cmd=sys.argv[1]
sys.argv=["rig.py","lib"]
rig=runpy.run_path("tools/colab/rig.py")
archive=rig["B"]/"cars.zip"
with zipfile.ZipFile(archive,"w",zipfile.ZIP_DEFLATED) as z:
    for path in [pathlib.Path("game/tests/test_cars.gd"),*pathlib.Path("tools/cars").glob("*"),*pathlib.Path("game/vehicles").glob("*")]:
        if path.suffix in [".gd",".gdshader",".tscn",".py",".sh"]: z.write(path)
    z.write("game/vehicles/wear.jpg.import")
    z.write("game/world/weather.gd")
    for f in pathlib.Path("game/world").glob("panorama*"):
        if f.suffix!=".import": z.write(f)
rig["colab"]("upload","-s","sar-cars",archive,"/content/cars.zip",quiet=True)
rig["sh"]("unzip -oq /content/cars.zip; "+cmd)
