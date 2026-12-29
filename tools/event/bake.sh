# Run from /content/p on a synced sar-event rig.
set -eu
python tools/event/atlas.py > /content/atlas.log 2>&1 &
art=$!
python -u tools/event/mix.py > /content/mix.log 2>&1 &
audio=$!
/content/godot --headless --path game -s ../tools/event/parked.gd > /content/parked.log 2>&1 || cat /content/parked.log
wait "$art" || cat /content/atlas.log
wait "$audio" || cat /content/mix.log
cat /content/parked.log
tail -38 /content/mix.log
/content/godot --headless --path game --import >/content/event-import.log 2>&1
grep -iE 'error|failed' /content/event-import.log | head || true
zip -q /content/event2.zip game/audio/*.ogg game/audio/*.ogg.import game/event/*.res game/event/crowd.webp game/event/signs.webp game/event/signs.webp.import game/event/lorry_enamel.jpg.import game/event/*.uid game/race/showroom.gd.uid
cd /content
zip -q /content/eventproof.zip cutouts.png signs.jpg mix.log parked.log
