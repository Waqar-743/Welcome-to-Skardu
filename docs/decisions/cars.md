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
| Packed-road friction of 0.65 times each vehicle's grip, rounded force saturation and weather-dependent braking scrub | Scale the old friction circle uniformly | Separate braking loss from lateral grip so a driver can sustain and recover a powered slide. |
| Limit low-speed torque, increase high-speed reserve, and look 180 m ahead for braking | Tighten all gear ratios or cap speed on bends | Keep launch and plain speed credible while giving the pilot enough room to stop on snow. |
| Integrate missing normal support for the landing pulse | Trigger for every unloaded wheel or at fixed track positions | Includes float over crests without creating upward forces or requiring all wheels to lose contact. |
| Test each car in all weather for acceleration and stopping, with a full-lock 43-tick handbrake flick followed by power and opposite lock | Test a single reference car or set yaw directly | Exercise the real action mapping, gearbox, and tyre physics together. |
| Cross sections for the crowned panels, scalloped sills and flares, with split normals at sharp folds | Subdivision on complete bodies or flat boxes with decals | Control the curves and wheel gaps separately within the near and parked budgets. |
| Muted ochre jeep with low cut doors, lifted arches, grey steel rims and exposed ladder frame | Bright orange full doors or a roofed hardtop | Preserve the old open expedition silhouette and leave suspension visible in chase view. |
| Separate window trapezoids, slanted pickup pillars and shallow bed with a ribbed liner, rear spare on the narrow compact, ivory wagon with roof rails | One stretched passenger cabin | Match the different rooflines, overhangs and rear windows in the reference photos. |
| One 1024 atlas for all four vehicles, including instrument dials and plates, and procedural local-space dirt | Four separate atlases, or a larger hero texture | Reserve pixels for legible text while noise repeats independently of long body panels. |
| Render the interpolated eye once, late in the frame, with a compact dashboard mesh for exterior cameras | Parent the camera to the rigid body or use two cameras | Keep the orbit and chase modes consistent and avoid the extra frame of lag in Chrome. |
| Project enamel wear in metres on horizontal panels with mipmaps | Stretch one patch over the bonnet | Avoid long streaks close to the windscreen. |
| Use a dimmed rear panorama angled towards the horizon | Render a second viewport | Maintain a visible moving reflection without redrawing the track. |
| One strip with degenerate joins and distance-based chevrons, plus 112 billboard slots per active vehicle | Per-wheel strips or a full-screen dust pass | Limit the player effects to two surfaces, fade near the lens, and allow a separate ghost wake. |
| Count unweighting events above 0.13 seconds of equivalent lost support, verify gears at 2580 and 4360 m | Count all short unloads or change upshift speed without exit data | The measured impulse separates minor motions from three substantial clear-weather crests. |
| Use a 28-segment tread and a 2600-triangle dashboard for exterior cameras | Use the 36-segment tyre and cockpit dashboard at all times | Save about twelve thousand triangles when chasing the car, with no extra draw calls. |
| Darken reflected light and add a cool tint to snow particles | Use unmodified panorama brightness and near-white powder | T4 captures showed a white mirror and a wake that disappeared against snowy sand. |
| Raise the wagon and pickup bonnet lip to 1.23 m, give the screens 178 and 224 mm of rake and enlarge their visual tyres by 10.6% with matching hub offsets | Raise the complete body or change suspension | Keep the approved camera, tyre contact plane and driving behaviour while filling the arches. |
| End the double cab just ahead of the rear wheel and leave a 54 mm gap before the lined bed | Paint a seam over a continuous side | Keep the separation visible from the side and above. |
| Use an ivory helmet with a single rust stripe and a narrow smoke visor, plus charcoal gloves with curved finger sections | Separate fittings on the temples and sewn leather patches | Keep the silhouette legible at five metres and use shape to show the grip at eye level. |
| Feather both ends of the track over 1.5 m and break up the pressure with several wavelengths | Repeat sharp chevrons at a fixed pitch | Reduce shimmer and keep the contrast near that of the baked grooves. |
| Use pale Fresnel coverage on the selected vehicle LOD, with a denser tyre pass and a 2.8 to 6 m fade | Blend all surfaces or force every replay to the same model | Preserve the replay dimensions and depth testing while keeping the centre clear. |
| Warm the snow wake to neutral grey | Retain the blue tint | Separate it from the sky reflection without making the wake look like water. |
