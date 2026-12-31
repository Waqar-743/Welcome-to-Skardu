# Vehicle finish and pilot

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

## Geometry estimates

Original and revised counts come from the source generators. Exterior counts include the two shell surfaces, four wheels, a 2,600 triangle cabin target, the full seated pilot and 816 triangles for the auxiliary bar on each closed car. The showroom includes the full dashboard and standing figure. Halos, shadows and effects are excluded. Blender decimation and automatic pilot LOD can change the measured totals.

| Car | Old exterior | New exterior | New onboard | New showroom | Near rival change |
| --- | ---: | ---: | ---: | ---: | ---: |
| Jeep | 29,698 | 31,846 | 37,554 | 40,410 | +7.08% |
| Wagon | 29,268 | 30,724 | 35,828 | 38,684 | +4.52% |
| Pickup | 30,713 | 31,753 | 37,285 | 40,141 | +2.76% |
| Compact | 30,028 | 31,980 | 37,196 | 40,052 | +6.25% |

The tyre goes from 1,368 to 1,816 triangles. The seated pilot goes from 5,548 to 6,052 and the standing pilot from 8,260 to 8,908. The distant shell, tyre and cabin targets remain 2,740, 530 and 2,600. The local wear preview uses the existing lettering above the new tile. The cloud bake redraws that lettering from the original fonts and its archive is authoritative.
