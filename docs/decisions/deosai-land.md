# Landscape and stage decisions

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
