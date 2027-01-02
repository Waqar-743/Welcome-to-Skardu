| Chosen | Other options | Why |
|---|---|---|
| Three.js, TypeScript and own GLSL | Stay in Godot, Babylon.js | 18 MB instead of 148 MB, full control of the picture, no engine start |
| WebGL 2 | WebGPU | Runs in every browser the players have |
| Own driving model in plain TypeScript | Rapier, cannon-es | Repeatable, runs without a browser for tests, 0.3 ms for six cars |
| One draw call for the whole 16 km of land, patches that melt into each other | Chunks with levels of detail | No popping, nothing for the processor to do |
| Sun shadows of dunes and mountains worked out once at loading | Large shadow maps every frame | Long evening shadows for free, the live shadow map only covers the cars |
| Sky, sun colour, haze and soft light from one atmosphere model | Sky photographs | Every hour and weather fits together |
| Ray-marched clouds painted once into a sky picture | Clouds every frame | Real volume at no cost while driving |
| Ten photo scans give structure, satellite pictures give colour | A ground photo per place | 9 MB for both stages, no visible repeat |
| Water mirrors the land by walking the height map | A second picture of the scene | Mirrors mountains at the price of a few reads |
| Picture size follows the measured frame time | Fixed size | Stays fluid on laptop graphics |
| Edge samples 4, on laptop chips 2, on Low none plus a cheap filter | The same for all | Edge samples were the dearest part on Intel graphics |
| A rival that covers the camera dissolves | Camera climbs over it | The player's car is never hidden and the view stays calm |
