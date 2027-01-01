# Deosai appearance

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
| Original photos from the running game, English block letters with Urdu underneath | Painted selection cards, text in the photographs | A player sees the actual surfaces they will drive on. Lettering can be drawn over different photos at different UI sizes. |
