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
