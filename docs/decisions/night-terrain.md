# Sarfaranga terrain, road and light

| Chosen | Other options | Why |
| --- | --- | --- |
| Keep the original east-southeast wind, with 158 m and 39 m ridge spacings and curved, tapering tips | Isolated equal-sized crescents or a continuous sawtooth | Broad ridges read from a moving car. Gaps between them let the smaller dunes show through. |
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
| Let sand tongues reach in from the shoulders with thinner crosswind streaks in the middle | Uniform dusty overlay | The edges break up while rubber and cracks stay legible at speed. |
| Darken local hollows and warp wind-aligned ripples on the backs | Regular stripes on every face | The smooth slip faces and gravel floors separate in low light. |
| One rock mesh per 256 m tile in the race square, with seeded groups around a larger stone and a second scatter pass by the track | Stream the original sparse rock tiles or give every boulder its own node | Some original tiles are absent. The mesh and physics share one persistent layout even after a camera cut. |
| Use 0.5–1.6 m collision radii and a 64 m lookup grid | Mesh collisions or a scan of all stones | Shares sphere shapes and keeps nearby queries local. A 1.5 m margin covers nearest-vertex mask error. |
| Bake up to 270 m towards the sun with a widening penumbra. Use the lower of baked and live direct visibility | Multiply both shadows into albedo or draw more shadow layers | Terrain never casts live shadows. The sky fill remains visible in overlapping shadows. |
| Cool clear-weather fill, amber key, stronger sun halo, light sunward fog and slightly brighter neutral snow on distant peaks | Uniform warm fog or higher exposure everywhere | Keeps distant ridges and shaded dune faces distinct. Storms keep their own fog and skip baked sun shadows. |
