# Sarfaranga Rally icons

The 59 HUD and menu pictograms and the web logo are original vector drawings by
Codex for Sarfaranga Rally. The four silhouettes refer to the game's own vehicles
in `docs/images/night-damage.jpg`. These drawings replace the earlier generated
atlas and mountain symbol mentioned in `event.md`. No outside icon set is used.

Edit the 64-unit originals in `tools/ui/icons/`. The exporter supports solid
circles, rounded rectangles and absolute M, L, Q, C and Z paths with even-odd
holes or round strokes. Use the same attributes as the existing sources.

Run `python tools/ui/icons.py` from the checkout with Pillow, NumPy and SciPy.
It writes 128 px lossless WebPs, the 256 px web PNG and `build/icons_sheet.png`.
The sheet uses the project's OFL Plex font from `game/fonts/` for labels only.
Each pair shows 96, 32 and 24 px on the two petrol colours. The last pair also
shows the logo at 16 px.
