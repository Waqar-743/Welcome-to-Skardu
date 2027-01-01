# Browser build on the rig -> /content/web.zip
set -e
cd /content/p
rm -f /content/web.zip
D=~/.local/share/godot/export_templates/4.8.stable
if [ ! -f "$D/web_nothreads_release.zip" ]; then
  mkdir -p "$D"
  curl -sSfL https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz -o /content/t.tpz
  unzip -qjo /content/t.tpz templates/web_nothreads_release.zip templates/version.txt -d "$D"
  rm -f /content/t.tpz
fi
rm -rf build/web
mkdir -p build/web
/content/godot --headless --path game --export-release Web /content/p/build/web/index.html >build/export.log 2>&1 || { tail -50 build/export.log; exit 1; }
grep -iE "error|warn" build/export.log | sort | uniq -c | head
/content/godot --headless --path game -s res://web/pack.gd -- /content/p/build/web
cp game/web/loading.jpg game/web/icon.png build/web/
python3 tools/web/credits.py build/web
if command -v node >/dev/null; then
  node tools/web/split.mjs build/web
else
  echo "Node is missing. Keeping both .pck files for local play. Run tools/web/publish.sh to split it before publishing."
fi
cd build/web
ls -la
zip -q9r /content/web.zip .
ls -la /content/web.zip
