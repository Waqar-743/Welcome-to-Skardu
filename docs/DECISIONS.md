# All taste and design decisions
Collected from the working notes. Where two rows disagree, the later one is in the game (for example the driver's helmet, which was removed on request).

## Whole game
| Chosen | Other options | Why |
|---|---|---|
| Stay on Godot 4.8 and export to the browser | Three.js rewrite; Unity; Unreal (cannot run in a browser or on this laptop) | All terrain, cars and tools already work in it and speed on this laptop is known |
| "One jeep" is the default car; a few extra local 4x4s can also be picked | Strictly one car; a large garage | You first asked for one jeep, later for several local cars. The jeep stays the hero |
| Clear, rain and snow are three conditions on the same 5 km track | Clear only; three separate tracks | You asked for version 1 and also for rain and snow |
| Snow and rain are daytime too | Dark storm; night | You asked for daytime |
| Track placed on the plain between the Indus bend and the dunes | At the "Sarfaranga" map pin on the flat gravel plain; along the real road | Only spot with river, cliffs and dunes inside 5 km |
| Closed loop, start = finish | Point to point like many real rallies | Quick retries, one crowd area, a fair ghost |
| New 2 m ground grid, 3 x 3 km, only for the race area | Keep 8 m ground (lumpy at speed); 1 m (four times the memory) | Dune crests and berms need it; the rest of the map stays 8 m |
| Dunes reshaped by hand: long windward back, steep lee, up to 8-10 m | Keep the old rounder dunes; flat, as in the elevation data | Real 30 m data cannot show them; placed only where the satellite shows sand |
| Dune field extended 100-200 m south-west so the track runs through it | Move the track and lose the river view | Both river and dunes within 5 km |
| Five gentle crests, two washboard sections, banked bends | Flat piste; big jumps | Rhythm without stunt-game jumps |
| 10 m wide piste, tightest bend 33 m radius | Narrow single track; wide highway | Room for mistakes, still needs braking |
| Sun fixed at 15:45, late October | 10:00 as in the old game; noon; sunset | Low light makes dunes and mountains readable |
| Town of Skardu, story, walking removed | Keep them | Smaller download, more speed |
| Three teams by subject: ground, cars, event | One feature each in turn | They can work at the same time without touching each other's files |
| Co-driver pace notes and a stage announcer as "voices" | Crowd noise only; recorded local voices (need your recordings) | Fits rally, useful while driving; can be switched off |
| Default render scale 85% on Medium | 100%; automatic scaling | A little more headroom on a Full HD screen. Measured gain is small, because triangles, not pixels, are the limit; automatic scaling would therefore not help |
| Page script answers the engine's scissor question from memory | Patch and compile the engine; leave it | The question made Chrome wait about 15 ms in every frame. Two lines in the page remove it |
| Draw car and people first, near ground next, far mountains last | Engine default order | Hidden sand is never shaded; the picture is identical |
| Prepare cockpit, bonnet and every plant behind the loading card | Shorter loading, with a freeze of over a second at the first trees | A freeze during a timed run is worse than waiting before it |
| Codex 2 and 3 ran out of credits; the lead finished their last small points | Move their work to another account; wait for a refill | The rest was small, and moving accounts was not agreed |
| The river bend runs along the edge of the bluff, with the shoulder cut down between 420 and 690 m | Leave the piste 110 m inland, where the river cannot be seen; move the river | The driver must see the water. The river itself stays where the map has it |
| Driving into the Indus stops the car: it floats to the doors, R costs 5 s | Sink and restart the run; an invisible wall at the bank | Clear, forgiving, and nobody drives on water |
| Gate, tents, parked vehicles, rocks and the crowd area are solid; people are never hit | Drive through them; people who can be knocked over | Believable, and no violence |
| The game pauses when the window loses focus | Keep running in the background | The clock should not run while you are elsewhere |
| After the finish the car brakes by itself and still follows the road | Lock the wheels; let the player drive on | Looks natural behind the result card |
| Ghost is a clear pale teal shell | Dotted (dithered) shell; solid second car | The dots looked like picture noise |
| Menu photo is a real picture from the game | The generated painting | The painting showed a car that is not in the game |
| Last chosen car and weather are remembered | Always start with the jeep in clear weather | Fewer clicks for returning players |
| A rolled car lies where it stopped and shows "Rolled over, press R" | Put it back on its wheels by itself; make rolling impossible | Believable, and the +5 s keeps it a real mistake |
| The ghost fades out while it overlaps your car | Always visible | It covered the view in close races |
| From the rally clip you sent: a television replay after the finish, with eight cameras and a director that cuts between them | Save a video file; replay from the chase camera only | Closest to what makes the clip look good, and it costs nothing while racing |
| The replay skips the five seconds a recovery holds the car still, and works out engine sound and wheel travel from the recorded path | Record everything; silent replay | Existing records and ghosts stay valid, files stay small |
| Fifth driving view: between the seats, past the driver's helmet | Replace the driver's-seat view | The clip's best shot; the plain cockpit is easier to drive from |
| Rally liveries: raked bands, coloured sill, bonnet stripes, car name, event name on the windscreen | Plain paint; invented sponsor names | Reads as a rally at once. No sponsors, because invented ones may match a real company |
| Four rally lamps on each car, lit only in rain and snow, drawn as glow | Real light beams; always lit | Real lights cost too much on this graphics chip, and daylight does not need them |
| Raindrops on the windscreen that each wiper stroke clears | Rain only in the air; blurred glass | Makes the wipers mean something; blurring needs a second picture of the scene |
| Slightly deeper contrast and dark picture corners | Heavy film look with grain and motion blur; no change | Hints at the clip without hiding the road or costing speed |
| Golden dusk light from the clip was not copied | Evening stage as a fourth weather | You asked for daytime |
| No names, car shape or logos from the clip | Copy its livery | Ideas are free to borrow, the design is not |
| Flag marshals are photo-like people from the crowd set | The old modelled figure with a painted face | Up close the figure looked like a clay doll beside the others |
| Driver as a slightly stylised modelled character | Photo projected on the face; photorealistic scan; keep the helmet with only a name | Private photos stay out of the game files, and the figure fits the look and the triangle budget. The hairstyle, beard and name carry the resemblance. |
| Name on both sides, rear panel, seat back, chest, sleeve and back of the suit | Only on the back; replacing the car names | The seat hides the driver's back from most cameras, so the seat back and car carry the name too. |
| The driver stands beside the chosen car in the menu | Only seated; a separate driver page | The face and hair are otherwise hardly seen while racing. |
| Menu shows the real 3D car for any choice other than jeep and clear | Always the photograph; always 3D | The photograph loads at once, but must not contradict the chosen car or weather. |
| Driver mesh with three automatic coarser versions, which start early | One mesh; hiding the driver at a distance | Costs less in far replay views and in the shadow, with no visible jump in the pictures. |
| Visible puddles slow the car | Keep the old hidden pattern along the track | What the player sees is what the car feels. |
| A big splash covers the windscreen for up to two seconds | No effect on the view; mud that stays | A small driving consequence without blocking the road for long. |
| Dust fuller and warmer than first delivered, without bright rims | Thin grey dust; the first version with glowing edges | The chase view showed too little dust, and the edges looked like flames. |
| Dirt builds up over one lap and resets at a restart | Always dirty; always clean | The car tells how far it has come. |

## Ground, weather, water, sky
| Chosen | Other options | Why |
|---|---|---|
| Keep baked route, berms and dune geometry | Reshape crests | Preserve wheel heights and racing line while improving lee contrast |
| Six square views from the bluff stitched to lat-long, +X at centre, +Z at 75% | Cylindrical strip | Includes zenith and ground for curved car panels |
| One panorama_tex uniform per material bound by Weather.bind_panorama | Three live samplers, project globals | Shares one texture and needs no project settings |
| Keep the eight scan layers used by terrain and roads at 512 px | All 16 at 1024 | Mips and a separate fine grain field cover close detail within download budget |
| Keep tiles in corridor with extra space beyond high-quality streaming radii | All valley tiles | Race stays within the same 5 km corridor |
| Six drifting storm and clear cloud samples over fixed October light | Animated sun | Keep timing stable and let overcast reduce direct sunlight |
| World-wrapped precipitation in one MultiMesh | CPU particles, screen overlays | Travel through streaks at speed, keep ground contacts and one draw |
| Three wandering wheel pairs and an irregular shoulder | Baked track ribbons | Reuse the signed mask without a second mesh or z fighting |
| Clustered buckthorn and stones in 100 m groups | Random scattering every frame | Deterministic placement and cheap culling |
| Medium split .84, Low .76 | Original 1.1 | Recover vertex budget for weather and plants |
| Smooth phase shifts on the three wheel pairs with faded tread marks | Detail noise as rut offset | The first capture showed impossible zigzags and solid black grooves |
| A shared default on the glass and finish shaders plus Weather.bind_panorama for other materials | Per-car setup | Parked vehicles can share reflections without script changes |
| 94 quality WebP for satellite colour and lossless packed maps | Downsize satellite or compress normals | Retain pixel alignment and exact surface weights |
| Raise overcast horizon light and reduce storm fog | Dense uniform grey | The first storm pass flattened the mountains and showed a hard skyline |
| Keep all three original tree species and use the far buckthorn mesh | Remove whole species or draw detailed bushes | All three species still have instances inside the retained corridor |
| A colour probe in rendered tests, global declarations in headless tests | RenderingServer getter | Godot explicitly rejects global shader reads outside the editor |
| Isolate the landscape and reuse the round-one 42 m river camera with an 11 degree downward pitch | Include the changing event scene or stay at ground level | Keeps the GPU comparison repeatable and shows both banks |
| Use a seed-grown four-panel alpha atlas for buckthorn, seed heads, tuft grass and lone leaning trees | Heavy branch meshes or the dense far tree cards | Thin twigs and gaps at eye height, one material and a stable silhouette |
| Reuse the contact batch with exact 2 m triangle heights | Draw a separate shadow plane on every bush or use shadow maps for all the roadside grass | One additional height lookup source fixes floating contacts without new draws |
| Separate sparse stone chips from the ripple and fissure channels | Scale the stone scan down or flatten all gravel | Chips need a small footprint and shadows without introducing another pavement texture |
| Four wandering wheel pairs with a 236 mm rim spacing and normals derived from the lateral mask | Painted ruts or a mesh strip with baked normals | Follow bends without changing the collision grid, and fade the relief with its footprint |
| Keep wind ripples and fissures outside the wheel corridor | Apply the old layers uniformly | Compacted sand loses the sharp crosswind relief |
| Split the river reflection and the moving sun facets | A tight specular material or a second water pass | Preserve a coherent mountain image while breaking up glare |
| Tilt the horizon rock bands and shade from the real mesh normals | Finite differences of isotropic noise | Stops repeated pits from appearing on a whole mountainside |
| Adjust storm fog, overcast ambient colour and precipitation in the existing batch | Post-process each weather mode | Wet sand and snow need different response, with no extra screen reads |
| Skip the valley scans in the near race area at full sand coverage | Sample cliffs and distant fields before overwriting them | Saves texture and shading work in the largest part of a driving frame |
| Measure the left, centre and right foreground in fixed camera views | Tune by eye from the review montage alone | The existing centre varies from 71 red in the dune cut to 147 red at the start, so a uniform boost risks clipping the plain |
| Calibrate dry and rain albedo separately and reduce the stacked valley and dune occlusion on sand | Multiply both modes by a global exposure | First pass reached 239 red on the plain while the rain colour already matched the target |
| Project storm banks by azimuth and elevation | Modulate cloud banks with the terrain detail map | First-pass streaks followed rock gullies like snow in rain |
| Thin the alpha cutout progressively at distance and darken the roots | Uniformly lower the alpha threshold | Keep the plant outlines open as mipmaps average the stems |
| On CPU-only Colab, compare the same 30 second Medium route at 640 by 360 with process wall time as well as frame statistics | Use simulated FPS alone or compare against a different GPU | Slow software rendering can hit the simulation time-step limit, which hides changes in throughput |
| Break the larger rain pools with metre-scale high spots between individual wheel paths | Uniformly lower the water level across the map | The third render still flooded both foreground lanes in otherwise good rain scenes |
| Medium patch split .79, leaving the 2 m driving area and Low and High settings intact | Further reduce precipitation count or shorten the view distance | Offset added close shading work without reducing the visible horizon |
| Re-capture all three environment maps at the original bluff viewpoint | Keep the round-one reflections | The rain skyline changed, and the new ground and snow colours should match on paint and in puddles |
| Radial contact opacity from receiver UVs and a camera-centred bounds box | Vertex colour falloff on the old plane | A close-up test showed receivers were placed correctly but invisible. Fragment falloff restored soft shadows under the smallest clumps and stones |
| Set puddle depth with local hollows and weaker influence from tyre relief | Use tyre indentation as the main water mask | The fourth rain pass still had straight flooded grooves spanning the foreground |

## Cars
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

## Event, people, sound, menus
| Chosen | Other options | Why |
|---|---|---|
| Petrol, ivory and orange road emblem, documentary cold desert menu | Metallic racing graphics, moving showroom | Echo the real landscape and keep bright controls distinct |
| Woven ibex cloth with typeset bilingual names | Lettering generated in the image | Preserve Urdu spelling |
| Stationary start on the timing line | Rolling start | Repeatable ghost timing |
| Single local file per combination | Separate times and replays | A damaged replay cannot leave an orphan best |
| Female navigator and male stage caller | One shared voice | Separate driving guidance from timing |
| Screen printed stage card with amber focus bar | Browser form, translucent menu over driving | Clear focus with keyboard on bright sand |
| Ten scenery meshes plus MultiMesh groups | Individual prop nodes, one global mesh | Group by 500 m so distant areas cull without per-prop calls |
| One sprite group mixed with 12 local mesh flag officials | All mesh crowd, all billboard crowd | Include phone, camera and shawl silhouettes while preserving real volume |
| One local personal best, 60 minute replay cap | Unlimited append-only file | Bound allocations from saves |
| Monophonic calls with speed-based lead | Overlapping calls or fixed distance | Keep the next instruction intelligible |
| Single saved replay for each vehicle and weather, no automatic pilot saves | Shared record | Protect human times from test runs |
| Five-second hold in replay on recovery | Skip the recovery gap | Keep ghost clock aligned with the charged time |
| Mipmaps on cloth, unshaded billboard photographs | Lit billboards, sharp single level cloth | First render washed out the faces and shimmered along distant trim |
| Parked LOD vehicles with shadow casting disabled | Full dynamic vehicle shadows | Isolated gate render fell from 29 calls and 222912 triangles to 18 calls and 75880 after merging the crowd and reducing shadow work |
| Same generated mountain photograph on the web loader and menu | Two unrelated splash images | Keep a stable visual transition into the first keyboard selection |
| Cached full detail car visuals with an orbiting camera offset from centre | Physics cars on a rotating platform | Real suspension height, no extra running engines and no churn on hover |
| Left chevron goes back, label and right chevron advance, wheel edits under the pointer | Separate drop downs | Keep one keyboard and mouse focus, same row bounds and same actions |
| Three quarter rear atlas, coloured shawl groups and seated rug gatherings | Rotating a single front view or 300 animated rigs | A recognisable family group from both directions within the geometry budget |
| Truck-art borders in four fabric dyes with type added afterwards | New sponsor logos or generated lettering | Keeps print legible on distant cloth and avoids synthetic Urdu glyphs |
| Keep the established music opening and extend it with a new instrumental section | Crossfade repeated 16 second takes | Retain the existing menu identity without repeating the tune every few seconds |
| Reuse the original traffic GLBs assembled into parked meshes | Import every separate tyre or build a new simplified freight truck | Preserve the enamel and the correct axle offsets without per-wheel draw calls |
| Shader-driven seven-segment board in the scenery surface | SubViewport timer or separate 3D labels | Updates with the physics clock, avoids a second render target |
| Trackside crowd density changes by visible instance count | Allocate fresh instances when quality changes | Instant setting changes, with priority given to rugs and umbrella positions |
| Equal-power overlap and a low sample-difference loop boundary | Hard repeat or silence at the loop seam | Keep ambience continuous and reduce decoder boundary clicks |
| Paired measurements in a separate sky and camera scene | Subtract draws while terrain tiles stream | Remove changes from the terrain streamer when isolating event costs |

## River bank, snow, flags
| Chosen | Other options | Why |
|---|---|---|
| One blended surface over the real bed | Opaque turquoise edge, second foam mesh | Keeps bed grain visible without another surface or screen copy. |
| Thin broken foam and a roughly metre-wide damp fringe | Uniform white stripe, broad wet splat | Keeps the scale legible against the sand. |
| Slightly dimmer powder, packed piste and darker tracks | Fully white piste, exposed earth | Preserves dune ripples and carries the driving line beyond the individual tyre marks. |
| Tapered bamboo with four faces | Contact decal, thicker constant post | Wider base covers shadow texels and keeps the top light with the same triangle budget. |

## Driver suit and dashboards
| Chosen | Other options | Why |
|---|---|---|
| Cream shell, swept oxblood, navy and gold bands, crew 01 | Car numbers or solid paint | One shared driver reads clearly from the left rear in all four vehicles. |
| Slate suit, orange yoke, cream piping and red webbing | All black | Keeps the restraint distinct under closed roofs. |
| Header map lamp | Extinguisher at the footwell | Visible even in the open jeep without another light source. |
| Hinged steel locker, striped veneer, twin-knob radio, reset LCD | Shared passenger grip | Makes each car identifiable from the camera between the seats. |
| Tapered scoop and raised compact crown | Taller boxes | Retains the painted bands and the existing front hardware. |

## Icons and screens
| Chosen | Other options | Why |
|---|---|---|
| Cream and burnt orange on a dark icon square | Full orange selected row | Keeps the small symbols legible when selected. |
| Keyboard and horn beside their keys, rain lamp status on rain preview | Additional menu rows | Names existing controls and automatic lamps without new targets. |
| Fixed input canvas and aspect-preserving photo crop at 44% horizontal, 62% vertical | Stretch, bars, centered crop | Fills the window while keeping the jeep and wheels in view. |
| Large finish time and medal above a striped table with right-aligned figures | Repeat the title above a compact list | Makes room for all ten times, bests and gaps above Retry. |
| Mint minus, peach plus, neutral tie, dashes for missing data | One accent for all gaps | Distinguishes gains from losses without relying on colour alone. |
| Lower-left replay panel, progress line and separate temporary help | Full-width black bars | Leaves the car and horizon visible and respects the chosen speed units. |
| Bottom-centre view cue with a shared chase symbol | Persistent badge or separate far icon | Keeps the map and speedometer clear, with text distinguishing chase distances. |

## Driving through water
| Chosen | Other options | Why |
|---|---|---|
| World-space pools with fixed detail sampling | Camera-dependent grooves | Tyres hit the same puddles across camera cuts. |
| Translucent curved fans with bright torn edges and distinct rear tails | Mist billboards, opaque sheets | Preserves the tyre silhouette and shows speed and direction. |
| Eight swept wheel segments in terrain uniforms | Decals, individual stamps | Reuses the ground pass, costs zero extra draws and avoids gaps at speed. |
| Broken foam, narrow glints and irregular rings | White wake lines and regular circles | Shows the current and rain while keeping reflected mountain shapes readable. |
| Hull opening and depth in the existing pass | Separate occluder mesh | Keeps the interior clear and hides submerged trim within the draw budget. |

## Car paint and dirt
| Chosen | Other options | Why |
|---|---|---|
| Restrained panorama reflection over saturated paint | Mirror-like body | Keeps the liveries distinct and catches light on folds. |
| One outward steel dish and broad staggered lugs | Detailed faces on both sides | Frees enough triangles for real vent returns and fasteners. |
| Cream Plex on navy with a fine gold edge | Bare lettering, white plate | Holds contrast on four colours and stays distinct from the race number. |
| Lower spare carrier for rear names on jeep and compact | Centre of tailgate | Clears the spare, can and registration. |
| Uneven grit, dark splash fans and broken snow banks | Uniform brown or white coat | Keeps the hardware and paint visible through the weather. |

## Dust and tracks
| Chosen | Other options | Why |
|---|---|---|
| Eight asymmetric tufts with baked normals | Radial falloff, procedural fragment noise | Lobed edges catch the real sun in one texture read. |
| Short jets, slower rolling sand, sparse long-lived silt | One continuous cone | The tyre contact stays readable and old silt can drift with cloud shadows. |
| Cold shaded powder, dark wet gravel | Recolouring the same cloud | Snow lingers while wet sand falls back quickly. The separate water effect still owns puddle spray. |
| Angled blocks and a sunlit lip | Uniform dark lines | Gives a sense of compression without modifying the terrain material. |

## The driver
| Chosen | Other options | Why |
|---|---|---|
| Sculpted sweeps, tapering strands and a fixed tie | Hair cards or animated wind | Clean silhouette without alpha sorting or moving through the collar. |
| Painted eyes and facial hair on shaped planes | Separate eyes and beard shells | Keeps the head under 4,000 triangles and preserves cheek stubble. |
| Smaller seated patch, full-width standing patch | Equal widths | The harness covers the ends of a full-width badge. |
