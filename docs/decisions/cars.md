| Chosen | Other options | Why |
|---|---|---|
| Kesar 17 amber, Shigar 42 ivory, Braldu 63 slate blue, Kacho 28 sage | bright sponsor wraps, monochrome field | distinguish silhouettes at distance in dusty light |
| Body origin at sprung mass, implicit tyre relaxation, finite travel, passive yaw damping | kinematic follower, explicit stiff wheel inertia | stable at 60 Hz while retaining Jolt impacts |
| Preview bends with braking envelope and pursue a point ahead | recorded path, rails | exercise player physics on all surfaces |
| Q/E gear, M manual, X rear, R recover, Backspace restart | arrows only | separate recovery and race restart |
| Shared worn atlas, baked Blender meshes and one tyre MultiMesh | individual materials, imported scene hierarchy | both high and decimated versions have predictable surface counts |
| Dashboard geometry animated in the paint shader using UV tags | individual gauge and wiper nodes | retains depth at the wheel and combines moving groups into a single draw |
| Helmet and ochre gauntlets, paired cream-on-black gauges | bare head, digital cluster | coherent amateur rally retrofit and easy needle contrast |
| Two lit CPU plume emitters and two short triangle strips | mesh smoke, decals per tyre | bounded memory, no screen or depth reads |
| Low-pass cockpit bus and seeded 4-cylinder combustion pulses with intake noise | recordings or runtime oscillators | seamless pitch response and reproducible original sounds |
| Limit approach at the late crest to 15.5 m/s | invisible stabilizer | short chassis rolled in the test lap at the abrupt crest |
| Read road height and normal at each wheel, solve contact patch speed implicitly | explicit wheel angular acceleration, kinematic drive | keeps longitudinal slip defined at low speed while allowing a locked rear axle |
| Pin rest pose only below walking speed with brake or idle | sleeping rigid body, high static damping | avoids gravity creep on a slope without missing throttle input |
| Decimated alpha-hashed ghost | transparent body and wheels, outline | depth tests prevent sorting problems and match the parked meshes |
| Right-stick rear view and X recovery | B rear view | B opens the race pause menu |
| Dark raised flares, sill trim, pickup bull bar and narrower glass | plain sides and shared front end | separate the classes after checking the first captures against rally truck and station wagon photos |
| Paired glove and rim movement with a lowered footwell | static driver hands, torso mesh visible from eye view | prevent clipping and preserve the view of the instrument panel |
| Slow the short compact in advance of all four fast crests | general speed cap | its short wheelbase pitched it over the bluff at race pace |
| Bake with Blender 4.5.3 and pack two compressed Godot meshes per body on the persistent CPU rig | new GPU job for each iteration | T4 allocation refused, retaining the same Colab session avoids uploading the project repeatedly |
| Shared screen-space stipple on the whole ghost | standard alpha hash, transparent blending | first capture accumulated several layers and almost completely obscured the road |
| Screened dust with a long fade | faster, low-opacity puffs | the initial gradient faded before the particles grew large enough to see |
| Distance-spaced puffs in a 96-slot MultiMesh with shader-driven advection | two independent CPU emitters | the low-frame-rate road test showed isolated blobs. Interpolating between tyre positions keeps a continuous wake and uses one draw |
