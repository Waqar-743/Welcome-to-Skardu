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
| Woven ibex cloth with typeset names | Lettering generated in the image | Preserve spelling |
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
| Truck-art borders in four fabric dyes with type added afterwards | New sponsor logos or generated lettering | Keeps print legible on distant cloth and avoids misshapen glyphs |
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

# Night work, 31 December 2026
These are newer than everything above. Every number mentioned is in `game/settings.gd`.

## Lead
| Chosen | Other options | Why |
|---|---|---|
| All cars keep the WAQAR AHMED strip, also the rivals | Rival names on their cars | You asked for the name on the cars. On the results the rivals have their own names |
| First launch: 3 rivals, Medium, 1 lap | Time trial first; 5 rivals | Shows the race at once and stays quick on this laptop |
| Sun at 16:27 | 15:45 as before; closer to sunset | Long shadows and gold light while the road stays readable |
| Seven jumps placed into the baked road, dunes up to the road side | Dunes only at a distance | You asked for no flat plain |
| A missed gate asks for a return to that gate; the lap and the race do not count for records | End the run at once | You can still finish and watch the replay |
| Lap records count per lap: one missed gate does not spoil the later laps | Whole race invalid | Fairer over 5 laps |
| A lap with a wreck does not count, even after the Easy repair | Count it with the penalty | The repair gives 65 health back |
| Softer drops, thinner blown sand, larger mud lumps than first delivered | The stronger first versions | They covered the car or looked like stripes |

## Desert, road and light
| Chosen | Other options | Why |
|---|---|---|
| Keep the original east-southeast wind, with 146 m and 32 m ridge spacings and curved, tapering tips | Isolated equal-sized crescents or a continuous sawtooth | Broad ridges read from a moving car. Gaps between them let the smaller dunes show through. |
| Scale the length of each slip face with its height | Fixed crest fraction | Keeps a similar angle on low and high dunes. |
| Preserve the first 24 m of bank and ease the dunes in beyond it and the 48 m rim | Stop relief at a sharp boundary | Keeps the shoreline and the join to the real 8 m ground continuous. |
| Open a shallow left sightline approaching the bluff and a steeper one from 464 to 645 m | Cut the full 500 m stretch equally deeply | The river comes closest in the middle. A deep cut on the approach would make a trench. |
| Grade the road to fixed elevations with a double crest near 1930 and 2058 m, a dip at 3410 m and two short sets of whoops | Follow every generated crest or flatten the racing line | Keeps the landings and long climbs predictable when the dune height is tuned. |
| Seven rounded launches at 604, 884, 1266, 1772, 2288, 3220 and 3550 m | Keep the old 4180 m jump or use taller lips | The last bends need grip. Four launches lead into old landing windows. A simple suspension check predicted heavy compression at 120 km/h with taller lips. |
| Exclude radii below 100 m from 16 m before to 60 m after launch | Check only the crest or exclude only hairpins | Leaves the car on a shallow arc through takeoff and landing. |
| Keep the old sand resistance envelope along the race line | Drive resistance from the new dune coverage | Preserves the pilot’s pace and variation in loose sand on the road. |
| Project station along the tangent and store a folded 50 m cycle in surface alpha under the road, with a filtering margin | Add a sampler, use the river channel or project onto a world axis | Bilinear filtering works through the wrap and bends. Alpha remains sand beyond the shoulder. |
| Faded ivory paint on a warm grey base, short dashes every 12.5 m, sparse rectangular repairs and small broken spots | Fresh white paint or a continuous line | Gives a worn road a readable centre without covering the aggregate. |
| Reuse drift fissures under tyres, the signed bank and a normal 20 m ahead for the braking stain | Generate cells per pixel or add a curvature map | Reuses filtered cracks and anticipates bends with one extra road-only lookup. |
| Let sand tongues reach in from the shoulders with soft, intermittent drifts in the middle | Uniform dusty overlay | The edges break up while rubber and cracks stay legible at speed. |
| Darken local hollows and warp wind-aligned ripples on the backs | Regular stripes on every face | The smooth slip faces and gravel floors separate in low light. |
| One rock mesh per 256 m tile in the race square, with seeded groups around a larger stone and a second scatter pass by the track | Stream the original sparse rock tiles or give every boulder its own node | Some original tiles are absent. The mesh and physics share one persistent layout even after a camera cut. |
| Use 0.5–1.6 m collision radii and a 64 m lookup grid | Mesh collisions or a scan of all stones | Shares sphere shapes and keeps nearby queries local. A 1.5 m margin covers nearest-vertex mask error. |
| Bake up to 270 m towards the sun with a widening penumbra. Use the lower of baked and live direct visibility | Multiply both shadows into albedo or draw more shadow layers | Terrain never casts live shadows. The sky fill remains visible in overlapping shadows. |
| Cool clear-weather fill, amber key, stronger sun halo, light sunward fog and slightly brighter neutral snow on distant peaks | Uniform warm fog or higher exposure everywhere | Keeps distant ridges and shaded dune faces distinct. Storms keep their own fog and skip baked sun shadows. |
| Anchor curved dune heads and hollows on alternating sides of the course | Increase the height of the whole field uniformly | The view at 1400 m opens down one flank, 2700 m enters a cut and 3000 m climbs between staggered crests. |
| Blend from 8 to 23 m on ordinary shoulders and 14 to 45 m on the outside of tight bends and after jumps | Keep the old 44 m transition everywhere | The old blend gave the dunes only 7% of their height at 14 m. The wider recovery areas still give a driver room to straighten up. |
| Correct steep triangles locally with the road vertices held fixed | Smooth all the shoulders again | Keeps the sharp tips and the road profile that passed the lap tests. |
| Neutral aggregate under warm light, a thin film of dust near the verge and less wet darkening on pavement | Lighten the entire frame or boost the centre paint | Keeps the lighter stones and the repairs visible in the wet without changing the puddle map. |
| Use two smooth world-space waves to move the tracks and vary the length of each pair with local dust | Steer with the road normal or use a constant lateral offset | The old steering factor magnified an 8-bit normal step to nearly 10 cm. The normal still controls braking intensity. |
| Smooth and slightly darken snow where the wheels press it | Expose a strip of tar under each tyre | Compacted snow retains its pale colour in overcast light. |
| Widen the ripples to about 27 cm and suppress them on snowy or lee faces | Increase contrast on the original fine pattern | The wider ripples survive filtering farther from the car. Coarser stones and darker gravel distinguish the hollow floors. |
| Warm the clear key and increase its energy by 9% | Raise exposure or reduce the sky fill | Separates sunlit slopes from shaded ones while keeping the old storm intensity. |
| Sample broad red-channel noise with a curved wind projection for the drifts | Stretch the high-frequency green channel | Avoids the parallel scratches visible on the 1000 m approach. |
| Keep the stems upright through 46? and fit the root edge to the slope | Tilt the entire card from chase height | The base stays planted across a bank. Overhead views still see the broad side of the card. |
| Use taller, narrower tufts and a 12% close alpha cutoff for sparse grass | One cutoff for all four plants | At 16 pixels the old cutoff erased the upper half of the grass. Denser bushes can keep sharper leaf edges. |
| Give bushes a faint contact about 59% of their width and skip grass and small pebbles | Give every instance a dark oval | Fine blades can disappear between pixels. An isolated dark spot then reads as a hole. |
| Tilt each rock to four samples around its base and bury it deeper on convex ground | Lower every rock by a fixed height | The downhill rim stays in the sand without hiding small stones on level ground. |
| Warm the binder and carry a light dust film across the centre at every distance | Change the sky colour or tint only the near texture | Keeps the road grey under blue skylight and preserves the light on the dunes. |
| Save a compressed copy of the surface blue channel for the car | Read the texture back in the browser | Four byte lookups match the shader grid and use about 2.25 MiB of CPU memory. |
| Check a 12 m span in all directions around each group and sightlines to seated spectators from alongside and 18 m back | Check only the slope across the road | Captures diagonal slopes and the dune that screened the group at 2880 m. |
| Ease the spectator ground to a 9% uphill or 2.5% downhill slope, including the locally steep rows at 2230 and 4270 m | Flatten every group completely | Lets the back row see over the rail and blends into the dune without moving the road. |

## Driving, camera and engine sound
| Chosen | Other options | Why |
|---|---|---|
| Round combined tyre force exponentially above 70% of available grip and ease grip down as load rises | Hard clamp, separate longitudinal and lateral peaks | Braking progressively uses up the same grip needed for steering. |
| Project each contact from the car’s continuous track offset and blend across 2.5 m centred on the shoulder | Read the closest mask pixel, switch all wheels together | The 2 m grid would change friction in steps. One axle can straddle the edge. |
| Keep launch torque and increase drag near rated speed, with extra rolling resistance on sand | Increase air drag throughout the run | Preserve the run up to jumps and get a similar sand speed penalty across the four cars. |
| Scale engine force and the onset of extra drag with power, and increase drag as power falls | Clip velocity at a speed limit | Damage can slow a car gradually while hills still affect its speed. |
| Use pedal ramps and speed-dependent lock and steering rate | Instant keyboard steering | Short taps at speed leave room for corrections. |
| Soften the loaded front brakes, reduce rear grip and assist yaw towards about 31° on a deliberate brake turn | Lock the rear axle under all braking, set the orientation directly | Preserve straight stops and make the slide respond to opposite lock or throttle. |
| Fade in rear drive, a limited force slowing the front axle and a yaw target at full low-speed lock | Rely on engine torque alone | Make a repeatable tight turn possible even on snow. The assist fades with lost support. |
| Keep handbrake lock separate and ramp it in and out | Instant rear lock | Preserve the powered handbrake flick without a sudden grip change. |
| Disable deliberate slide triggers for the lap pilot and give a non-null command priority while controls are enabled | Let the pilot use every player assist | Keep automated braking on line and let a computer driver request a slide independently. |
| Read jump distances or records with an s field, with 30 m/s general, 20 m/s compact and 15.5 m/s late crest limits | Use one approach speed for all chassis | The short car and the bend around 4180 m have less landing margin. |
| Lower the centre of mass and use physical pitch and roll, progressive stops and separate roll damping | Move only the shell, clamp body angles | Keep the cabin, driver, cameras, collision body and replay aligned and allow crash rolls. |
| Give the pickup the softest springs and the wagon the firmest, with modest extra compression damping | Equal rates, high landing damping | The first drop estimate used only about 7 cm of travel. Softer damping leaves a visible squat. |
| Aim at the terrain normal 0.32 s ahead and damp angular velocity in flight | Align to world up, hold the take-off angle | Prepare for a sloped landing without continuous spin. |
| Animate individual tread speeds on the live car and retain one spin angle in recordings | Extend the ghost packet | Show rear spin and lock while keeping old recordings readable. |
| Bias the lagged chase direction towards sideways travel, with a 0.34 s vertical landing pulse at 11% amplitude inside | Roll the horizon, add random vibration | Keep the slide visible and dashboard movement small. |
| Use coupled speed for shift decisions and let audible revs flare independently | Shift on flared rpm | Avoid repeated upshifts while spinning the wheels or jumping. |
| Pitch gravel higher and quieter on pavement, use a brighter skid there and a low overrun layer | One gravel mix on both surfaces | Separate the surfaces and power states using the existing samples. |
| Limit the main car bus at −2 dB and rank rivals once per frame, using the 3600 rpm loop within 43 m | Four loops on every car, fixed player index | Leave mix headroom and keep the camera target or standalone replay prominent. |
| Temporarily replace the in-memory height and track arrays for level and 20° tests, then restore them | Pick an uneven section of the live course | Compare speed and grip at equal grades while retaining the real course for the lap suite. |
| Two consecutive turns from rest and 30 km/h in opposite directions, 54 s terminal speed runs and seeded keyboard sequences | Single turn, short speed sample, unseeded inputs | Detect changing spin rates, allow slow cars to converge and reproduce failures. |
| Estimate the horizontal tyre forces with quasi-static weight transfer and check vertical drops separately in Python | Duplicate the whole engine | Keep local tuning cheap. Only the headless suite exercises Jolt and the actual suspension together. |

## Wheel effects and blown sand
| Chosen | Other options | Why |
|---|---|---|
| Keep 120 slots on the player and give 20 to landing bursts | A larger pool or fewer impact particles | Five spokes per tyre can form a ring without increasing the total particle count. |
| Start each tyre's four emission clocks at different phases | Simultaneous pulses on all four wheels | Staggered births keep the low spray continuous at browser frame rates. |
| Measure horizontal travel at each contact, including yaw | Use centre speed for every wheel | The outside tyres keep throwing sand during a tight spin. |
| Scale launch by slip and the square root of load | Linear pressure or a brake button boost | Light tyres still give a fine spray and locked wheels can smoke independently. |
| On older cars estimate slip from tread speed and pressure from compression | Give the whole car one slip and load | A locked rear axle can leave rubber while the front wheels are rolling. |
| Without wheel surface data blend the track sand sample into loose shoulders and use the hard centre for ghosts | Assume all four wheels are on sand | The replay can cross the road edge without another surface map. |
| Keep brown silt near the tread and use brief neutral grey smoke above the skid threshold | White smoke at every turn | Asphalt stays readable at normal cornering speeds. |
| Give fast slides wider, taller jets and reserve most of the hanging veil for them | Constant large clouds | Clean runs leave a low trail and spend less time shading overlapping cards. |
| Fade clouds in the central driving sightline and cap projected card area | Cap world diameter or fade the whole plume | Side spray stays visible while turning back through a drift. |
| Give powder a longer hang time and light the glints on the existing grain and puff atlas | Separate sparkle particles | The snow catches the sun within the same draw. |
| Throw wet clumps ballistically with a low mist and scattered drops between puddles | Full water sheets throughout rain | Mud stays dark and actual pools have a distinct entry fan. |
| Use speed squared for puddle force and keep river entry independent of suspension pressure | A fixed fan or require load in deep water | A fast entry rises sharply and the floating car still has a wake. |
| Hold landing strength until each airborne tyre returns and estimate it from airtime during replay | One simultaneous burst at the car centre | Staggered touchdowns follow the actual axle order. |
| Use 224 slots at roughly metre spacing and sample pivots from wheel motion | Denser short strips or a terrain decal texture | Four paths fit a single dynamic mesh with small updates and room for a full bend. |
| Orient each strip across its own motion and pack slip, material, pressure and lighting into UV2 | Align every strip to the chassis or split meshes | Sideways tracks retain their width and different surfaces share one draw. |
| Press blue-grey snow, raise sandy lips, add wet edges to mud and smear rubber lengthwise | Recolour one identical tread | The surface is readable even after the cloud has blown away. |
| Fade ruts over 7.6 seconds and let rubber stay up to 21 seconds within the ring | Equal lifetimes or permanent marks | Skids remain visible after a turn without unbounded storage. |
| Pick the effects level when the car enters the tree and use the light pool for the ghost | Allocate every layer on every car | Each nearby rival uses one shared material and 30 slots. Distant cars skip wheel work. |
| Keep 81 wind patches within 31 m and 64 airborne grains in one batch | Add a second layer of haze | Six sections per patch follow the ground with the existing draw and texture budget. |
| Settle 8.6 m by 2.7 m patches about 20 cm above ground with a small lift on the far side | Upright ribbons or perfectly level patches | A low veil stays broad from the chase camera and keeps some depth from the cockpit. |
| Smooth the height along the wind with the two existing crest samples | Add more subdivisions or flatten the whole patch | Small bumps soften while the sand can still lift over the dune lip. |
| Group patches in threes and vary drift speed by row | Uniform spacing or independent velocities | Overlapping ends travel together and leave clear gaps between gusts. |
| Feather all edges with a squared falloff and curve only the density | Bend the mesh along a sine wave | The centre can wander without exposing straight sections or sharp corners. |
| Scroll elongated detail through a faint base of haze and reduce peak opacity and backlight | Cut holes with a noise threshold or add particle streaks | One texture sample gives soft internal motion and keeps overlapping patches translucent. |
| Fade patches approaching five pixels across in either direction | Keep full brightness at grazing angles | A distant or edge-on veil disappears before it reads as a scratch. |
| Reduce both dimensions near the eye and in high views | Narrow just the width or reduce opacity alone | The shape stays broad and the GPU draws fewer pixels where a flat patch would fill the view. |
| Stage sand shots on low-relief shoulders, use the hard start straight for asphalt and drive the spin with a fixed yaw rate | Depend on a single handling tune to spin unaided | The review samples real suspension, wheel inputs and pool depth across handling changes. |
| Add optional paired captures on the start straight and in the dunes from chase, far chase and cockpit | Judge only the low backlit still | Two moments in a gust show changes in the haze from actual driving positions. |
| Use the signed road distance to keep tall veils on convex shoulders, with warm forward scattering into the sun | Raise all the sand or light every direction equally | The crest can smoke without putting a wall of sand across the driving line. |
| Drive the gust from simulation time and photograph the first peak looking back from 2,450 m | Use render time and a fixed capture frame on the start straight | The capture tool skips most rendered frames and the straight has very little relief. |
| Magnify the centre of each mud clump and carry some wheel speed into the arc | More particles or larger cards | The lumps stay readable while rising close to the tread. |
| Use the dense middle of the drop texture with a soil tint between puddles | White spray on every wet surface | A short fan of larger brown beads separates the mud from the bright pool splash. |
| Shear grey smoke along the wake and darken fresh rubber earlier in the slide | Larger smoke puffs or a separate rubber pass | The player can see the skid through the smoke without another draw. |
| Use a slower drop onto the flat shoulder and count physics ticks from the landing signal | Photograph the fast downhill landing after five render frames | The tyre contacts and expanding rings stay in the same view. |
| Compare the saved wind and asphalt views with one batch hidden at the same instant | Judge from the image alone | The check distinguishes the moving sand and new skid marks from baked ground detail. |

## Off-road, crashes and recovery
| Chosen | Other options | Why |
|---|---|---|
| Cross each gate in the race direction, measured at the car centre in the horizontal plane. | Count a reverse crossing or a wheel touching a flag. | A turn back gives another run at the gate. The same width works for each body and on slopes. |
| Keep the first missing gate active through the finish. A later clean crossing clears the warning but the run stays off the leaderboard. | End the run immediately or erase the miss. | Players can still finish and watch their replay. |
| Search the wider track after 24 m away and every 12 m of travel out there. Sample every 20 m and refine locally. | Scan all road samples on every tick. | A driver can pick up a different bend without paying the full search cost each frame. |
| Warn 110 m inside the detailed area and return 8 m inside it, with no time charge. | A solid wall or a timed reset. | Leaves room to turn at racing speed. Only the map boundary interrupts free driving. |
| Replace the event's deep spectator boxes with four narrow spans per visible fence. | Keep the entire pen solid or drive through the rope. | Hidden back rows on Low should leave no wall. Match the event's 4 m spacing and 1.23 m posts. |
| Use sideways Jolt contact impulses measured by the change in normal velocity. Ignore upward contacts and custom suspension forces, including belly landings. | Estimate damage from total acceleration or add a separate belly sensor. | Keeps normal jumps and kerbs safe. Jolt already takes speed out of a hit. |
| Use 70%, 100% and 125% health and power loss by difficulty. Vehicle impacts use 65% of measured speed before classification. | Change the wreck speed with difficulty or treat cars like stone. | A severe wall hit still ends the drive on Easy. Rival contact leaves more room to race. |
| Merge equal or weaker bounces over 0.22 s. Medium hits take 10% power down to a 62% floor. | Charge every contact point or stall the engine. | One bumper can have several contacts. A damaged car can still finish. |
| Six local dents, a sagging lower bumper and dark rough paint below the windows. Keep the strongest bend at each vertex. | Detached parts, a moving bonnet or stacking displacements. | Limits stretching around the livery and avoids new body surfaces. |
| One batch of 14 short sparks and 10 grey puffs using the existing smoke atlas. Pitch up a separate gravel loop while sliding. | Extra particle systems and a new recording. | Reuses shipped assets and costs one draw while active. |
| Stop the race clock during the impact and pause the scene on the wreck card. Pause or losing focus suspends the impact. | Continue running physics behind the card or skip slow motion on pause. | The player can resume the same impact without losing time while away. |
| Easy restores 65 health and full power, removes dents and adds 10 s. Ordinary recovery keeps all damage. | Full health, retained smoke or restart only. | Repair has a visible cost and leaves less margin for another accident. |
| Recover at the latest upright road position capped by current progress, with 9 m of room before an outstanding gate. | Always go to the previous checkpoint. | Avoids replaying a whole sector or landing beyond a gate. |
| Less than 2 m of movement with a pedal held for 3 s triggers the hint. Show it immediately when wading or tipped on a side. | Use wheel speed or a timer while idle. | Spinning tyres and intentional stops give different results. |
| Put health above the rev counter and a large recovery button above that. Switch from mint to orange at 40 health. | Centre overlay or permanent desktop button. | Keeps the road and map visible. Touch keeps the button available throughout the drive. |

## Rivals, race rules and menu
| Chosen | Other options | Why |
|---|---|---|
| Keep Start selected, then Car, Rivals, Difficulty, Laps, Weather and Settings | Put Start last | Enter still launches the remembered event. The showroom and weather previews follow their rows. |
| Keep the merged first launch of three rivals and one lap on Medium | Start in time trial | Show the grid on first launch. Choosing zero rivals brings back the time trial and ghost. |
| Stagger the two columns by 1.5 m, with 8 m between rows and the first car 4 m back | Level pairs, single file | Give each car a distinct initial rank, room for the long pickup and a view of the line. |
| Let the engine rev with the clutch open until GO. Releasing a manually pulled handbrake engages drive early. Reset a jump over half a metre to the grid at GO and add five seconds once | Require the brake throughout, ignore movement, let the jump stand | Ordinary throttle holds work and a jump cannot buy track position. |
| Use Tserin, Shafal, Rongzin, Nayal and Zarmin as fictional calls on the timing sheet | Repeat the crew label or use surnames | Short distinct names fit the table and leave WAQAR AHMED on the cars. |
| Rotate chassis from the next car in the catalogue and repaint body vertices from the existing palette. Swap the units digits of the first four door numbers in a shared copy of the wear atlas | Add decal meshes, change the paint shader, repeat stock liveries | All six door numbers differ, the fifth rival keeps its stock number and the original texture and meshes stay intact. |
| Use a shared 4 m speed plan from the baked bends, sand and seven jumps, with a separate limit for the compact | Use the player pilot on every car | Backward braking distances are inexpensive to look up. Individual pace and lines separate the field. |
| Seed mistakes per driver and schedule by distance. Use a 2.5% maximum target adjustment, capped at 4% in code | Use time intervals, random starts or extra motor torque | Runs are reproducible and slow laps do not attract more penalties. Rated speed still limits every car. |
| Use 88%, 97.5% and 102.5% starting pace with small driver differences. Use 90%, 95.8% and 102.5% on snow | Equal pace with different error counts | Close the measured Easy gap and keep the tested clear and rain targets. Snow needs room for the tyre limit on Hard. |
| Hold a passing side until clear. Use the same traffic check for the automatic player's offset and braking ceiling | Follow the centre rigidly, switch sides every decision | Reduce weaving and let the built-in pilot respond to stopped cars while keeping its own speed planning. |
| Recover backwards into empty road beyond 25 m from the eye. Apply the same timed recovery to an unattended test pilot | Wait for a clear camera, place directly at the checkpoint | Avoid overlap and a permanent wait when the camera stays put. |
| Retain four tyre contacts, suspension, damage and rigid bodies at every distance. Share one normal, reduce wet sampling, skip upright belly checks and thin distant animation | Switch to a kinematic spline or run full visual work everywhere | Keep collisions and landing continuity while reducing ground reads and draw cost. |
| Add one model per loading frame. Use the existing body and tyre meshes at two detail levels, plus a distant cutoff for cabin and wheel updates | Build all five at once or use only the coarse mesh | Spread setup and preserve detail beside the camera. |
| Keep the old split sheet for one solo lap. Use a compact classification with a highlighted player and tildes for estimated totals otherwise | Replace all result screens, wait for the last car | Preserve checkpoint comparisons and allow immediate restart. Unfinished drivers use average progress plus their penalties, wrecks sort last. |
| Separate time trials from races, share records across nonzero grid sizes, and key both by car, weather, laps and difficulty | Split every grid size, overwrite old ghost files | Keep old solo ghosts as a fallback. Store lap and total improvements independently. |
| Record the player only and keep cumulative distance in the replay stream | Record six cars or disable race replays | Keep the existing frame format, camera modes and replay memory cost. |
| Accept difficulty names and zero-based indices in the test flag. Keep automation out of preferences and records | Save benchmark choices like menu choices | Repeated browser measurements leave the player's setup intact. |
| Test all nine weather and difficulty pairs and keep racing through the last rival finish headlessly | Stop at the estimated results | Check actual finishers, speed, stalls, changes in order and median best laps. |
| Limit wet and snowy target speeds per chassis after driver differences, mistakes and catch-up | Scale every car by the same weather fraction | Both corner force and braking distance depend on speed squared. The pickup has the lowest grip rating. |
| On snow reserve braking grip for turns, interpolate the speed samples and ease brake input at high steering lock | Reduce straight speed everywhere | The combined demand peaked on tightening bends. Drivers still brake for traffic. |
| Use gentler lane changes, a narrower line and at most 1% catch-up on snow | Keep the dry passing line and 2.5% adjustment | Leave room for steering corrections and preserve the pace gap at low grip. |
| Deform optical covers and move the wet-weather lamp halos with their housings | Hide damaged lenses | Preserve the shape and light of surviving lamps using the existing draws. |
| Start medium hits at 70% depth, bend the struck bumper end and expose short steel scratches in the fold | Darker dirt or extra decal geometry | Read the impact direction at racing distance and reuse the wear texture up close. |
| Average two axle samples at 10 Hz, filter over 0.15 s and keep 10% direct light in full shade | Sample once at the centre or per pixel | Avoid a hard switch at the edge and keep ambient light, sky reflections and brake lamps independent. |
| Tint the seated pilot through instance colour and reduce the unlit ghost opacity slightly | Change the shared pilot and ghost shaders | Keep the driver material, vertex alpha tags and ghost overlap fade with the permitted files. |
| Sweep a limited arc from the side at the finish and frame the car to the right of the classification | Full orbit or fixed chase view | Keep the long pickup clear of the panel and show the bodywork after a cockpit finish. |
| Mark classified rivals blue on the map and timing sheet. Retire stopped finishers beyond 25 m from the eye | Leave cars parked on the road or remove them at the line | A lapped car still races and a finished leader retains its place without blocking the next lap. |
| With the long flag, check storage at lap changes, finish and restart | Count nodes every physics tick | Detect retained state and compare replay bytes to the exact 15 Hz recording budget without slowing the normal suite. |

# New start, icons and names, 31 December 2026

## Sarfaranga Rally screens

| Chosen | Other options | Why |
| --- | --- | --- |
| Keep the petrol blue, warm ivory, orange rule and bilingual road emblem. Use square panels and a quieter blue for unselected rows. | Black glass, a new badge, checkered trim | The existing colours read well over both sand and snow and already belong to the rally. |
| Centre a 1280 × 720 composition. Keep the 464 px panel 48 px from its left and 32 px from its top. | Anchor everything to the window edges, stretch to fit | The driver, wheels and text keep their separation on tall and ultrawide screens. |
| Centre a 2520 × 1080 photograph at window height. Beyond 7:3, fill the width and crop top and bottom. | Blurred edge extensions, letterboxing | The first live frame uses the same projection and the whole screen stays sharp. |
| Move the opening camera a little farther back and bring the car closer to centre. On tall screens ease out to the full showroom width after the cover fades. | A fixed close view, an immediate lens change | The opening still matches the first live frame. The long pickup has room as the camera drifts. |
| Use both game fonts in the split export and installed fonts for a standalone shell. | Ship two extra files, always use system fonts | Stable title widths in the published game without extra font requests. |
| Use the north-up course on all three screens, with a tall grid and 500 m dots during download. | Rotate the loading loop sideways | A driver can follow the same bends from download to race. |
| Show 2,236 m at the start. | A regional average, a rounded height | The architecture gives a 2,180 m datum and the first point in world_data/rally.json is 56 m above it. |
| Separate the orange road fill from the moving light after the download. | A timed progress percentage | Only received bytes advance the route. A moving light can continue through synchronous shader compilation. |
| Keep the menu front quarter view near 2.35 radians and let it drift about 14 degrees each way. Keep all cars at the same distance and compress the springs briefly on selection. | Orbit, adjust zoom to body length, swap stills | The standing driver stays beside the front door and the scenery stays still during a change. |
| Use the clear Kesar for the photograph and restore saved choices before the live reveal. | Always reset to clear weather | Returning drivers keep their selection. The background can dissolve to a different vehicle or sky. |
| Hold the masthead through the change to the stage card. Use a gently enlarging view of the chosen weather behind a blue gradient. Pause the drift on slow frames. | A solid field, a live grid camera | The pictures give a view of the course while the camera visits the cabin and bonnet out of sight. |
| Offer three approaches to jumps and one reverse view for each weather at the game's late afternoon hour. Leave out the event props and cars. | Start gate, overhead map | The angled road shows the shape of the dunes and keeps the mountain skyline visible. |
| Trace the course in ivory and orange over a dark edge. Offset numbered checkpoints and S on short leaders, with the selected vehicle in an orange ring. | Numbers centred on the road, a plain dot | The labels stay clear of the car and the road reads against both sand and snow. |
| Ease the meter towards completed work. Vehicle, grid and ground share half, opponents share a quarter and shader views get the remainder. | Equal steps, a clock-based estimate | Slow ground preparation has more weight. A solo start gives the extra share to camera views. |
| Start the move on the outside of the player's grid column and widen the lens as the camera rises. | Cross the centreline, start high overhead | The nearest rival stays on the far side of the car. A straight segment allows a complete box intersection test. |
| Use a short blue dip for scene and replay changes, with a direct match from the dolly to chase. | Crossfade two rendered views | A single camera can render each frame. A replay recovery already detected after a jump gets a covered frame and fade up. |
| Pair a fixed 46 px icon tile with 32 px symbols and 22 px labels. Use drawn chevrons, warm selection, lighter hover and a brief press highlight. | Scale the whole row, use text arrows | Text and hit areas stay still as a player moves down the list. |
| Use two columns of labelled keycaps with 16 px text. | Icons beside every key | Two columns keep the full guide readable without tiny symbols. |
| Put the clock and large orange place number together above the checkpoints, lap and best. Group speed, gear, revs and health across the road from the map. | A long narrow list, analogue dials | The larger values are quick to find without covering the cars at the start. |
| Use emboldened Plex for 36 px time, 48 px rank, 52 px speed and 34 px gear. Use 20 px ivory captions and 32 px icons. | Ship a second font file | The existing OFL font can supply heavier digits at runtime while the smaller type stays legible. |
| Use a 100 px signal on a feathered dark plate. Scale up briefly with each new signal and change orange to green at GO. | A light bar, outlined numerals | The dark edge separates the signal from the gate and leaves the road open. |
| Use medals for the first three positions, a podium for completion and an orange row for the player. | One generic trophy for every finish | Distinguish finishing position from a new personal record. |
| Size classification to the field and omit unused best lap and penalty columns. Put actions immediately below the table. | A fixed six-row sheet | Short races leave more room to see the finish camera. |

## Rally pictograms

| Chosen | Other options | Why |
| --- | --- | --- |
| Round 5 and 8 unit strokes, mostly 2 unit corners on small blocks | Thin detail lines, fully rounded blocks | Even the lighter strokes occupy nearly two pixels at 24 px. Sharp arrow tips and peaks keep their direction. |
| Cut through to the tile for windows, holes and spaces around moving parts | Fill holes with one petrol colour | Both tile colours show through the same texture. |
| Right-facing profiles with matching wheels | Three-quarter views, different wheel diameters | Wheel size gives a common scale for comparing cab length and body shape. |
| Orange snorkel, rack, bull bar and short 4x4 door stripe | Colour all wheels | The accent points to what distinguishes each vehicle. |
| Three rows of checks on a straight start flag | Waving flag, crossed flags | The squares survive downsampling and the gate keeps the paired flags. |
| Two staggered car fronts for rivals | Two side profiles | The two windshields fit without shrinking either car too far. |
| One to three increasingly steep dunes under the sun | Bars, stars | The slope and number of crests both show the increase in difficulty. |
| Oval course with arrow or slash | Circular loop | Leaves the round arrows for retry and replay. |
| Orange weather details on a disc, cloud or six-arm snow crystal | One cloud with different marks beneath it | The outer shapes still identify the weather at a glance. |
| Gear with an orange hub and star with a recessed centre | Sliders for settings, diamond for quality | A gear and a star are familiar menu symbols with distinct contours. |
| Monitor with two outward arrows for resolution | Pixel grid | Shows screen dimensions and avoids the start flag checks. |
| Stacked frames with a play triangle for FPS | Graph, gauge | The gauge belongs to road speed. |
| Vibration marks around the camera | Tilted camera | Keeps camera shake distinct from changing the view. |
| Microphone for voice, sound waves for volume, short rays for the bulb horn | Two speaker icons, musical notes | The three audio controls have different silhouettes. |
| Side view of a moving ghost car | Front view with horizontal trails | Trails align with the direction of travel. |
| Straight back arrow, curved retry arrow and clockwise replay with play symbol | Two circular arrows, filled chevrons | Replay and retry sit close together in results. |
| Leading bar on resume and open doorway on home | Plain triangle, windowed house | The accents remain separate at small sizes. |
| Cutout star with flat gold, silver or copper face and orange straps | Pale star on a metal disc | The dark star has higher contrast on all three metals. |
| Star above a stepped podium and star on a cup for record | Laurel leaves or timing marks | Places and best times have different outer shapes. |
| Split grille with impact burst for wreck | Smoke, overturned car | The break stays visible without fine detail. |
| Crossed tools for repair and wrench inside a shield for health | Two wrench icons, pulse across a car | The enclosing shield separates vehicle condition from an action. |
| Matching stopwatches with needle and plus | Separate clock shapes | The orange mark distinguishes an added time from a reading. |
| Arrow or cross between the same gate posts | Diagonal line over the flags | Both flags stay visible on a missed checkpoint. |
| Highlighted row in the standings for position | Map pin | The HUD shows race rank. A pin suggests a map location. |
| Lift arrow between short road marks for recover | Tow hook, crane | Leaves space for a full car above the arrow. |
| No-entry disc for wrong way and folded map with return arrow for edge | Two U-turn signs | The map boundary and the direction warning need different shapes. |
| Drop above waves for river | Waves alone | The drop distinguishes water from a rough road. |
| Lit start signal beside a forward arrow for false start | Crossed flag | Keeps the gate error distinct. |
| Staggered key rows and shift gate with one selected knob | Labelled keys, shift lever | The controls read without text. |
| Brake warning disc with brackets | Hand lever | Fits the same space as the other dashboard symbols. |
| Rear-view mirror and down arrow for look back | Reversed car | The mirror shows the direction of the view. |
| Large tail lamps for chase, smaller car under peaks for far chase | Same car at two scales | The horizon still identifies the far camera after resizing. |
| Wheel hub for cockpit and centre stripe meeting the road for bonnet | Two windscreen views | The foreground names the camera position. |
| Offset lens on a stepped mount for onboard, suspended lens under rotors for drone | Same camera with small direction arrows | The support changes the silhouette. |
| Two drops over separate lamp beams | Cloud over the lamp | Leaves the weather cloud for the rain setting. |
| Petrol tile with a broad road cut through an orange dune below a snow ridge | Fine road markings, transparent sky | The road bend and peak remain visible against a light browser tab. |

## Driver names

| Chosen | Other options | Why |
|---|---|---|
| Centre uppercase callsigns using the player's Plex weight, cap height, baseline and horizontal scale | Stretch each name across the plate, use title case | Short names keep the same stroke width and leave more enamel visible at each end. |
| Keep the gold keyline on blank parked plates and on the backs of transfers | Remove the plates, invent more crews | Parked cars still look prepared for the event. Blank backs prevent reversed lettering through openings or after damage. |
| Keep both flanks, the seat back and the rear plate in their baked positions | Add a bonnet name or replace the windscreen banner | All eight shell meshes use these four positions. The banner carries the event title. |
| Fade tiny lettering into the dark ground of the strip | Keep sharpening distant text, allow coarser mixed rows | At mip 4 the name is only a few texels tall. The 16 pixel guards still isolate each row there. |
| Give the ghost a cool translucent version of the player's strip with the same overlap fade as the shell | Opaque enamel, unmarked silhouette | The original ghost shader ignored all labels. Tint and translucency keep the ghost distinct from a solid car. |
| Use an ivory full-face helmet, smoke visor, dark green jacket and khaki shoulders for all five rivals | Open helmets, five suit liveries | The light crown is visible through glass. The shoulders and covered face distinguish rivals from the player in the open jeep. |
| Keep the harness and omit the rival suit badges | Print smaller copies of each callsign on the suit | Removing the patch geometry leaves the woven cloth visible and keeps one shared pilot mesh and material. |

## Land, light and drift clouds

| Chosen | Other options | Why |
| --- | --- | --- |
| Draw gullies on the far mountains along the fall of the slope | Sharper photographs, more triangles | The peaks gain real relief at no extra download or geometry. |
| Two sizes of wind waves on the dunes, 7 m and 30 m | One size, real extra geometry | Large plain dunes looked empty between the fine ripples and the dune crest. |
| Warm light bounced from the sand into the shadows of dunes and cars | Darker, cooler shadows | Shaded sand in the evening is brown, not grey, and the car stays readable. |
| Richer evening colour | A neutral picture, a strong film look | Matches the low sun without hiding the road. |
| New drawn plate of shrubs and grass that stay airy far away | Keep the round bushes, add 3D plants | The old bushes turned into dark balls at a distance. |
| Slides throw larger, higher clouds, white smoke on asphalt and sand on the dunes | Same clouds at every speed | A drift is the best moment in the game. Clouds stay small on straights so the road remains visible. |
| Player's car corners 30% harder while the tyres grip | Same grip as the rivals, automatic brakes | At 60 km/h the arrow keys felt slow. Drifts and braking are unchanged. |
| Weaker gravity for the player only while all four wheels are off the ground | Higher crests, a jump key | Jumps last about 0.75 seconds instead of 0.5 on the same road. |
| Wait 0.6 seconds of full lock and full throttle before sand breaks into a slide | 0.32 seconds | An ordinary turn on sand no longer ends sideways. |

## Keyboard handling and flight

| Chosen | Other options | Why |
|---|---|---|
| Keep the existing four-contact rig in `tools/cars/drive.py` and compare both controllers in one run | Separate handling script, single-track model | The same engine, friction budget and weather apply to each pair. The launch and drop checks remain available with `--legacy`. |
| Start a press just after a 25 or 60 Hz input sample and hold each sample through the 60 Hz steps | Ideal physics-tick presses, random event phase | Include input delay and make repeat runs comparable. |
| Rescale speed along the current velocity in steering trials only | Let speed fall during long snow turns | A given test speed means the same thing on the different surfaces. Drift trials retain drag and power. |
| Use the last quarter second before 45° for steady yaw and the first 90% crossing for response | Fit a response curve, take the highest yaw | A brief turn-in transient can exceed the steady rate. |
| Take the worse heading error on a 45° out-and-back lane change and measure release separately | Measure lateral distance after one turn | This exposes late direction changes and tail swing in the same units. |
| Require yaw below 0.06 rad/s and body slip below 3° through the rest of a two-second release | First crossing of zero | A correction that snakes across centre must settle again. |
| Enter at 17 m/s, tap for 140 ms, measure time to 15° and average the last half second before release at 2.5 s | Long handbrake hold, score peak angle alone | The original long-pull test exercises a different manoeuvre. A peak can hide a slide that disappears on power. |
| Keep the pilot and rival angle conversion and assistance on their existing command path | Convert their preview angle into a keyboard request | They already divide by the speed-dependent steering limit and use their own braking plans. |
| Give player steering a fast first movement and taper the rate as lock builds | Linear ramp, immediate full steering | Two or three ticks can correct a line. Reversals cross centre faster. |
| Blend out parking lock from 3 to 7 m/s, then aim 1.8 curve widths past the knee relative to front axle travel | Fixed speed fade, constant wheel angle | This gives about 95% of lateral grip before combined slip. The axle velocity includes yaw and wheelbase. |
| Use rear slip to correct the grip-limited yaw request and retain 14% of the unassisted moment in ordinary turns | Angle control alone, set angular velocity directly | The short car needed stability at speed. Accounting for rear axle speed reduced excessive slip in tight turns. |
| Remember a brake entry for 0.34 s and a lift for 0.25 s | Require simultaneous pedal and steering changes | A keyboard driver can change pedals over several uneven frames. |
| Require 0.6 s (0.32 s at first) of full throttle and near-full steering on a loose or wet surface for power-over | Immediate power slide, brake entries only | Leave ordinary corrections and dry asphalt bends planted. |
| Only arm donuts from low speed | Allow a fast corner to slow into a pivot | Long turns should continue as turns. |
| Aim for about 25° on pavement and 34° on sand, with 63% of that angle on opposite lock | Opposite input starts an immediate reverse slide | Maintain the original turn while tightening the drift. A short neutral gap lets fingers switch keys. |
| Add travel yaw to the slip correction and return up to 80% of lateral scrub work under power | Constant speed boost, hold a fixed yaw rate | The same angle works on different radii. Only a loaded, sliding tyre contributes to speed retention. |
| Ease out from the measured slip over 0.29 s and fade guidance over the end of a 0.85 s recovery | Centre on the body axis immediately | Limit snap as the rear regains grip. |
| Add tyre force leverage to the physical springs and increase it during slides | Tilt the mesh alone | The driver, collision body, wheels and recorded pose stay together. |
| Up raises the nose, Down lowers it and steering trims yaw. Restore stronger damping as tilt grows | Pitch down on throttle, clamp attitude | A small nose-up bias protects the front on a crest while the car carries rotation. |
| Soften fast compression on touchdown and slow extension for 0.52 s | Increase compression damping, apply a landing impulse | The model uses more of the available travel with little rebound. |
| Spread the landing penalty over the settling time and base it on slope-relative tilt | Penalise every jump by height | A level landing should preserve momentum. |
| Filter chase lift and use one downward pulse on landing, with separate crash shake | Add continuous airborne vibration, roll with the car | Keep the road readable at low frame rates. More velocity weighting opens the view into the slide. |
| Keep the latest physical binding per axis and latch short taps for one tick | Poll actions alone, extend every tap to a full display frame | Opposing keys have an order and quick taps retain the same minimum duration at different frame rates. |
| Use contact velocity minus tread speed to bias the existing spray, and roll the same cloud cards faster | More emitters, fixed symmetric fans | The rear plume changes sides with the slide while the current pool and area caps remain in force. |
| Queue landing energy per wheel and suppress a repeat burst from an early axle | One central burst, fire four at the first contact | Touchdown can span multiple frames. |
| Retain sliding tracks 55% longer, fade the skid imprint and smear out tread blocks | More strip slots, constant tyre print | A sliding tread scuffs a continuous path. Brief unloading can bridge a mark while a real jump breaks it. |

The estimates use flat ground, quasi-static load transfer and a separate vertical drop. They cannot establish lap times, crest attitude, rendered appearance or browser cost.

## Vehicle finish and pilot

| Chosen | Other options | Why |
| --- | --- | --- |
| Keep each original wheelbase, track, ride height, windscreen rake, and camera eye | Lengthen the nose or lower the shell | Preserve contact patches, steering clearance, driver sightlines and replay registration. Change the open jeep shoulder and the depth of the trim instead. |
| Use the lower wear tile for red-channel dust, green-channel chips and blue-channel lacquer grain | Additional texture or procedural hash in the fragment shader | Reuse one filtered fetch, leaving dial and number cells alone. |
| Save the finished JPEG at quality 92 with full chroma resolution | Keep quality 97 or subsample chroma | Retain narrow chip marks and red lettering while limiting the download. |
| Use a muted warm top fade, finer edge glints, brown primer around chips and dull zinc | Mirror polish or uniformly faded paint | Keep the existing liveries legible against sand, even with the rear in shade. |
| Cool green-grey glass with stronger reflections at grazing angles and dust at the blade limits | Dark smoke glass or constant opacity | Keep the driver visible straight through the windscreen. Retain the cockpit rain and splash masks. |
| Use fluted optical covers and a paired reflector on the pickup | Single flat rectangular element | Preserve a different front silhouette and readable depth at menu distance. |
| Share indexed auxiliary lamp bars by car type | Rebuild per car or add another baked mesh file | Reuse the showroom work when the grid appears. Each car keeps its own paint, dent and light inputs. |
| Keep 24 rim segments and use 22 staggered pairs of shoulder blocks | More continuous tread or taller tyres | Make the gaps and worn shoulders read in profile while retaining the contact radius. |
| Put detail on lips, mounting points, seats and the spare. Simplify tiny bevels and cap corners | Subdivide every casting | Offset the cost of tyre and trim detail on the near rival mesh. |
| Fit tan spare straps to the two rear carriers, tie downs to the wagon and a handled can to the jeep | Uniform expedition gear on every vehicle | Preserve the pickup bed, the open cage and the identities of the four silhouettes. |
| Run the winch tail above the plate to the right shackle | Centred hanging hook | Keep the registration readable. |
| Keep the swept hair and tie. Lower the chin by 7 mm, fill the neck, narrow the eye opening and feather the hairline | Larger head, higher collar or a new hairstyle | Keep the existing person recognisable in a side shot with less exposed neck and sclera. |
| Set the standing weight over one boot and shear the suit folds and trim together | Symmetric stance and level cloth rings | Break up the silhouette without letting the stripe separate at the knee. |
| Retain the glove and forearm in steering group 2. Use a second V value for showroom removal | Move hands into the pilot mesh | The cockpit hides the pilot mesh. Hands still need to move with the rim there. |
| Smooth measured acceleration and steering in the player instance. Approximate replay velocity from recorded heading and speed | Store additional channels in the lap or add bones | Preserve lap compatibility and the single pilot surface. Only a visible player needs motion updates. |
| Use a small sinusoidal chest lift in both poses. Pack amplitude and frequency from Settings | Separate animation track or per-frame material copies | The standing figure has no controller and shares the pilot shader. Rerun pilot_pack.gd after changing these two constants. |
| Keep the old distant triangle targets and count the full pilot for near estimates | Rely on automatic pilot simplification for the budget | Leave headroom for close onboard and showroom shots. |

### Geometry estimates

Original and revised counts come from the source generators. Exterior counts include the two shell surfaces, four wheels, a 2,600 triangle cabin target, the full seated pilot and 816 triangles for the auxiliary bar on each closed car. The showroom includes the full dashboard and standing figure. Halos, shadows and effects are excluded. Blender decimation and automatic pilot LOD can change the measured totals.

| Car | Old exterior | New exterior | New onboard | New showroom | Near rival change |
| --- | ---: | ---: | ---: | ---: | ---: |
| Jeep | 29,698 | 31,846 | 37,554 | 40,410 | +7.08% |
| Wagon | 29,268 | 30,724 | 35,828 | 38,684 | +4.52% |
| Pickup | 30,713 | 31,753 | 37,285 | 40,141 | +2.76% |
| Compact | 30,028 | 31,980 | 37,196 | 40,052 | +6.25% |

The tyre goes from 1,368 to 1,816 triangles. The seated pilot goes from 5,548 to 6,052 and the standing pilot from 8,260 to 8,908. The distant shell, tyre and cabin targets remain 2,740, 530 and 2,600. The local wear preview uses the existing lettering above the new tile. The cloud bake redraws that lettering from the original fonts and its archive is authoritative.

## Sarfaranga at late light

| Chosen | Other options | Why |
| --- | --- | --- |
| Two lines of hand-drawn, forward-sloping capitals | Set both titles in Plex, or use a mountain badge | The narrow cuts give the long name room to breathe. The two SVGs are original lettering drawn for this game. |
| Warm ivory, apricot and charcoal, with three slash marks at the stage heading | Team colours or white on black | They pick up the low sun and the existing icon inks. Reserve mint for good news and GO. |
| Existing clear dune photograph as an inline first paint, rejecting the old 2100 × 900 shot | Empty colour or the old blurred title image | The cover works even before the new game photograph arrives. The capture tool also prints a matching small preview for the manager to substitute. |
| Kesar on the right shoulder from station 3690, 17° vertical lens, one second of real wheel dust | Chase camera at the gate, or a parked jeep | Sun on the sand, room for the lettering and a clear line of sight across the shoulder. The capture hides the pilot. |
| Elevations every 20 m and ticks every half kilometre | A simplified mountain silhouette | The small undulations belong to this stage. The line fills with actual download progress. |
| One tip every 6.5 seconds with a stepped amber marker during preparation | Cycling illustrations or a spinner | Time to read each note and minimal animation work during startup. |
| Front three-quarter showroom drift with a small pullback and no stand model | Full orbit or a fixed side profile | The bonnet stays recognisable while the pickup clears the title and selector. |
| Cut amber START with a light edge, paired chevrons, Enter stamp and existing beep | Round button or a separate new sound | Echoes the letter cut and the countdown without adding audio assets. |
| Power, grip and mass under the car, with setup in a horizontal footer | Four bars, descriptive paragraph or pop-up card | Keep three useful comparisons visible without covering the body. The vehicle focus adds its description and top speed. Mass shows actual weight, not a score. |
| Direct weather chips, tap either half of a stepper, K or menu Y for controls and one hint per session | Cycle weather on every click or use H | A visible choice should be selectable directly. K is free and keeps the horn on H. |
| Stagger related groups by 72 ms and ease upward once | Bounce, continuous shimmer or all at once | Short travel preserves the reading order and the pointer targets move with their labels. |
| Large north-up route, numbered gates, distance and progress on the photograph | Repeat the whole race setup | The route leads into the grid camera. The progress comes from the existing preparation meter. |
| Three diminishing marks below the countdown and a mint GO | Lamp panel or a traffic light | The colour and count both change at launch. |
| Edge fades with one accent slash for selection, totals aligned right and replay buttons always visible | Opaque cards or keyboard-only replay | Keeps the landscape in view and seeking available after the key hints expire. |
| Corner instruments, a single health icon, a smaller map and no full-frame vignette | Keep every instrument icon and heavy backing | Give the road more space and reduce texture switches and blended pixels. |
| Local velocity angle with a slip and speed threshold, degree-seconds per slide, air time on landing | Raw tyre slip score or a live jump timer | Rejects wheelspin, bumps and reverse. The landing gets priority. Readings never enter the race rules or record. |

# Deosai Plains, 1 January 2027

## Landscape and stage

| Chosen | Other options | Why |
| --- | --- | --- |
| Circumnavigate Sheosar clockwise | Bara Pani, Kala Pani, one-bank loop | The lake provides a persistent landmark, with the road climbing out of sight of it before revealing it again. There is room for an east saddle switchback facing Nanga Parbat. The bridge sites have more open floor and much less standing water. |
| 6,480 m and twelve 540 m sectors | Ten longer sectors, variable spacing | Simple marker spacing keeps a gate between most hazards. The 7 m track has three linked opposing hairpins and a broad start straight. |
| DEM median lake level, optical boundary | Published tourist elevations, road polygons | Published heights vary by over 100 m. Sampling the same datum as the land avoids a large discontinuity. |
| Three modelled melt channels at DEM lows | Repurpose the actual park bridges | The bridges are many kilometres outside this lake circuit. Two hollows drain towards the lake, the south spillway drains away. |
| Four-date L2A median | A single sunny frame | Cloud and shadow rejection still leaves a valid pixel everywhere. Keep terrain shade separate from albedo. |
| 71 km DSM ring with denser WNW samples | Stop at 30 km, painted skyline, increase camera far plane | The peak is about 66 km away. Project along rays into the existing 40 km far plane, with curvature of Earth and elevation-preserving angles about the lake. |
| No tree or secondary street geometry | Extrude the through road as a second drivable ribbon | The circuit follows parts of the jeep corridor. Another intersecting mesh would cut across the graded road. OSM routes affect only distant ground colour. |
| Packed lateral and water mask, station in surface alpha, mud and corrugations in existing splat | More terrain samplers | Preserve compatibility with the browser sampler limit. |
| Clock at 16.65 solar hours and 82% engine output | Midday light, stronger altitude penalty | Afternoon shadows show grass and the road crown. A moderate power loss leaves climbing room in the less powerful cars. This is a gameplay tune. |
| Fixed-width start apron and wider shoulders at crests | Narrow continuous verge | The grid fits a full start. Grading extends to 12 m from the centre at jump landings and on the outside of tight curves. |
| Seven groups of spectators | Ten groups | Three candidate sites failed the visibility or slope test. |
| Cube reflections at s2220, 4 m above the road | Analytic sky gradient, multiple probes | The eastern saddle gives a long view across the plateau. One 2,048 × 1,024 image per weather mode fits the download budget. |
| 624 bearings and 75 range samples | Even sampling, a larger ring mesh | A smaller step around the WNW massif recovers the peak profile at 92,352 triangles. |

## Picture

| Chosen | Other options | Why |
|---|---|---|
| A branch on each map's own ground material, with a small alpine include | A second terrain shader, new sampler arrays | The two stages use the same displacement, road mask, weather and light code. The browser has no sampler to spare. |
| Centred grey detail in drift RGB for short turf, dry sedge and cobbles. Track grey plus signed slopes in gravel RGB | Separate PBR sets for every cover type | Two 512² tiles fit the download budget. Satellite colour, slope and dampness drive the broader field colours. Rotated projections help break up the repeat. |
| Soft-edged paired ruts and islands of grass between them | A manicured racing line or uniform gravel | The 7 m route needs to read as a jeep track with wider, loose shoulders. |
| One summer cumulus bank with the sun calculated separately | Painted peaks in a skybox, live volumetric clouds | The skyline remains LAND's terrain. A single sky lookup can show fine cloud edges on integrated graphics. |
| Keep most summer snowfall on wind-sheltered turf and let vehicles press through it | Uniform winter coverage | Retains a route through the white and leaves enough turf visible to tell the maps apart. |
| Raised check post, stowed barrier, two woven shelters and ropes | More service vehicles and tents | Marks the park entrance. Geometry shares the event sector's existing draw. |
| Front and back rows of padded coats mixed with the existing wool shawls | All new people | Preserves seated and family poses while giving the most visible spectators warm layers. |
| Small groups of 7–32 cm sedges and cushion flowers, dithered alpha cutout | Individual triangle blades, blended flower planes | Short meadow plants only need geometry near the tyres. Alpha coverage falls off before mip levels turn foliage into dots. |
| Grounded wildlife portraits, simple mesh birds, no wildlife collision | Physical animal actors crossing the road | A marmot ducks when any car approaches. A whole-circuit check excludes the bear from the road and nearby hairpins. |
| Pennants for the gates and painted pictograms ahead of hazards | Sponsor panels, text-only warnings | A simple shape can be read early. Shared colours and lettering match the existing rally artwork. |
| Original photos from the running game, English block letters | Painted selection cards, text in the photographs | A player sees the actual surfaces they will drive on. Lettering can be drawn over different photos at different UI sizes. |

## Driving and loading

| Chosen | Other options | Why |
| --- | --- | --- |
| A Change map button, M shortcut and two large cards | Fit the cards into the showroom | Keep the jeep visible, the start control in place and the two routes easy to compare. |
| Retain the old map throughout the download and cover the scene only during the swap | Tear down the running world immediately | Cancelling and retrying keep the original route intact. A single mounted pack serves repeat visits in this tab. |
| Separate Deosai pack with ten megabyte parts | Same forty megabyte threshold as the base game | Retry only a small failed part. Keep all route textures out of the first visit except the menu artwork. |
| Prefix Deosai record and ghost keys | Migrate player files | Every existing Sarfaranga replay and time keeps its original name. |
| One target speed per baked road point, with a backward braking pass | Reduce top speed throughout | Straights remain quick, downhill approaches get earlier braking, and the three hairpins still require the driver to slow down. |
| Wet brakes for a short time after each shallow crossing | Deep river recovery rule | A driver can cross on the throttle and needs additional stopping room on the bank. |
| Distance and symbol on the HUD plus a spoken warning | Voice alone | The player can mute speech and still anticipate hidden obstacles. |

## Driving and rivals, second version

| Chosen | Other options | Why |
| --- | --- | --- |
| Arrow keys only steer. Space with a direction drifts | Drift from braking, lifting or full lock | A player who only wants to take a bend never slides by surprise. |
| Full lock keeps 40% of the engine's pull | Cut all power at full lock | Holding an arrow key through a long bend no longer feels like braking. |
| 160 to 170 km/h top speed and about 6 s to 100 | Keep the earlier 125 km/h | The old cars never felt fast. Brakes are stronger to match. |
| Above Easy, two drivers by grid place hunt the player. Two may attack at once on Hard, one on Medium | Every rival attacks | The player is always under pressure while the others race for the win. |
| No contact near fords, boulders, crests, hairpins or sharp bends | Attack anywhere | A hit there ends in a wreck the player can't avoid. |
| Crashes from 60 to 115 km/h cost 35 to 75 health, above that the car is wrecked | Wreck at 60 km/h | With faster cars the old limit ended most careless races at the first mistake. |
| Open ground beyond 3 to 9 m beside the road brakes the car towards 100 km/h | Invisible walls, time penalties | Cutting across the desert was faster than the road. |
| All lettering and speech in English | Bilingual signs | Asked for by the owner. |
