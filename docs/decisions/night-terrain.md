# Sarfaranga terrain, road and light

| Chosen | Other options | Why |
| --- | --- | --- |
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
