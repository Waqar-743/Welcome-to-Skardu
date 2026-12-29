# EVENT art and verification

The in-game artwork and sounds are ready to import in game. The web export needs loading.jpg and icon.png copied beside index.html from game/web. Set application/config/icon to res://web/icon.png in the lead-owned project settings.

The source images correspond to prompts.md in this order by filename prefix: d80b, b78f, d650, 3846, 5eb8. The Sound source WAVs and matching continuation data are retained outside the game.

Run the full Colab media job from the repo root with the tools Python environment and RIG=sar-event. Stop any existing sar-event session first since job.py creates its own and stops it afterward.

    python tools/colab/job.py event tools/event/assets.py --in tools/event/input tools/event/voices.py --out tools/event/out

Copy the files under tools/event/out to the corresponding game directories. To rebuild only voices, use the following.

    python tools/colab/job.py event tools/event/voices.py --out game/audio

On a fresh sar-event rig after sync, run the scripted test and take proof pictures.

    python tools/colab/rig.py godot --headless --quit-after 4000 -s res://tests/test_race.gd
    python tools/colab/rig.py shots menu "--eventpage=menu" settings "--eventpage=settings" drive "--eventpage=drive"
    python tools/colab/rig.py shots gate "--shot=4968 --up=2" rain "--shot=40 --weather=rain --yaw=35" dune "--shot=2110 --up=2 --weather=snow"
    python tools/colab/rig.py stop

Race controls use arrows and Enter in menus. Escape pauses, R recovers with a five second charge, Backspace restarts. Personal records use user://stage_{vehicle}_{weather}.sar. The file begins with a version, uncompressed length and checksum, followed by a deflated array of cumulative split times and 28 byte replay frames. A new incompatible course or frame layout needs a different version.

