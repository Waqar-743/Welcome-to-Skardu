# Deosai field and design guide

## Evidence for the setting

The [GB Tourism Department](https://e-tourism.visitgilgitbaltistan.gov.pk/tourist-destinations/deosai) describes summer wildflowers, the open plateau and the jeep road. From Skardu the approach climbs past Satpara to the high plain. Westbound the road crosses Bara Pani, then Kala Pani and reaches Sheosar before Chilim and Astore. The [trip account](https://explorepakistan.live/destinations/guides/kala-pani-deosai) distinguishes the broad bridge crossing from the smaller dark-looking clear stream. OSM ways 335516606 and 335516599 put the road bridges at about 35.01886 N 75.41430 E and 35.00376 N 75.33203 E respectively. They are separate localities, many kilometres apart.

Use late July to early August. [The park management plan](https://mountaingenius.org/wp-content/uploads/2021/08/Deosai-NP-Management-plan.pdf) describes coarse, gravelly, eroded sandy loam and deeper marsh soils on the flats (§1.1.4), peat, meltwater pools, scree and boulder habitat. [Pakistan's UNESCO submission](https://whc.unesco.org/en/tentativelists/6115) describes grassland interrupted by drier stony ground and dwarf willows on streams. Keep the skyline open. [Nawaz's field research](https://static02.nmbu.no/mina/forskning/drgrader/2008-Nawaz.pdf#page=74) associates grasses, sedges, yellow marsh saxifrage and violet monkshood with wet hollows. Brown bears favour productive ground, especially marshy areas with golden marmots. Above about 4,500 m exposed rock and ice become more common. [IUCN's alpine meadow account](https://portals.iucn.org/library/efiles/documents/2003-095_2.pdf#page=22) also supports primulas, anemones and Poa.

[July 2016 observation](https://commons.wikimedia.org/wiki/File:Sheosar_Lake_with_reflection_of_majestic_Nanga_Parbat.jpg) documents Nanga Parbat across Sheosar under clear conditions. Use the [summit coordinate](https://www.peakbagger.com/peak.aspx?pid=10603) for sight lines. The [GB wetlands survey](https://fwegb.gov.pk/wp-content/uploads/2023/11/Wetlands-of-Baltistan.pdf) and tourist sources disagree on lake elevation. Use the sampled water plateau for the game. Visual references only, no photographs shipped.

## Art direction for LOOK

The proposed sRGB colours and dimensions in metres are artistic estimates.

| Site | Cover, visual rhythm and scale |
| --- | --- |
| Sheltered flats | Short 0.07–0.18 m Poa clumps, olive #818744 with lime tips #ADB05C, low cream anemones and violet primula in small islands separated by open grass. |
| Wet runnels | Dark banks #44392F, 0.15–0.35 m sedge fans #546831 with yellow saxifrage #E8BF49 and occasional taller violet spires #7668AD. A little wet stone glint. |
| Convex ridge | Lower cushions 0.05–0.12 m, straw tips #BBA368, bare grit. Grey angular stones #817F77, dark seams #494945, olive lichen on upper faces, 0.05–0.30 m fragments grouped below 0.6–2.4 m partly buried blocks. Avoid uniform scatter. |
| Water and sky | Grey rounded cobbles under transparent shallows, blue-green #407478 near shore to wind-ruffled blue #2F5569 in deeper water. Cold white cloud towers with broad blue-grey undersides against cobalt sky, low cloud and mist in rain. |
| Wildlife | Ochre marmots close to burrows at grass and rock boundaries, solitary cinnamon bear on a distant wet meadow, always separated from vehicles. No trees. |

## Fictional race for GAME

The protected park and the real through road provide context. The event, road cuts, minor channels, jump lips and ford depths are fictional. These are gameplay notes. The actual bridges do not become fords. Brake before loose downhill turns, especially adverse camber. Keep the line straight across shallow water and blind crests. Allow recovery distance before rocks and sharp bends. Dark peat should drag, stony washboard should shake. Thin air costs acceleration on climbs. Snow here is a weather variant with turf showing through. The driving advice applies only to the game.

## Measured site choice

`tools/maps/deosai/geo.py` samples a 3,072 m square at 16 m spacing from each proposed centre. Gentle means slope below 15%, including water. This is a screening measure of room for a 6 km closed course. An 80 m corridor along 6 km occupies about 48 ha, but contiguous centres and turning space still matter. OSM lengths are line intersections with the window and include minor roads. The area column counts only filled water polygons.

| Initial centre N, E | GLO-30 range | Gentle ha | Water ha, stream km | Road km | Nanga Parbat bearing, distance, apparent elevation vs intervening high point |
| --- | --- | --- | --- | --- | --- |
| East Sheosar 34.99497, 75.24939 | 4,010–4,700 m | 311 | 105, 0.03 | 3.94 | 294.2°, 65.94 km, 3.13° vs 6.72° |
| Kala Pani bridge 35.00376, 75.33203 | 3,950–4,336 m | 415 | 0, 3.80 | 4.32 | 291.1°, 72.52 km, 2.95° vs 16.70° |
| Bara Pani bridge 35.01886, 75.41430 | 3,849–4,130 m | 699 | 0, 4.65 | 7.51 | 288.0°, 79.02 km, 2.74° vs 3.58° |

The two river sites offer ample room. Bara Pani is the gentlest and has the longest through-road network. Sheosar has a stronger visual anchor, and its east shore opens the view to the snow peak. The initial east window cut off the west bank. Shift it 940 m west and 520 m south to include the whole lake and follow the break in slope above the water. The final stage stays on dry terrain except for the three designed channels. It parallels the mapped park road on the northern shore before turning back on the eastern saddle. The south and west portions are invented.

The world origin is UTM 43N (517470, 3868410), WGS84 34.958071 N 75.191351 E. The driving window centres 4352 m east and 3584 m north of that origin. The reference lake point 34.99139 N 75.23667 E lies inside the dark-water component, within about 60 m of its centroid. Optical open water covers 125.35 ha. The game uses the inner DEM median of 4137.22 m, represented by Y 37.21875. Shore and bottom have been modelled.

## Sight lines

For the summit at 35.238512 N 74.589243 E and 8,126 m, use a ray at 20 m intervals, subtracting distance squared divided by Earth diameter. Observer height is 2 m above the ground. Bearings are clockwise from grid north. Terrain alone cannot predict cloud or haze. In the first east sample the local hillside blocks the view. From the road near station 2220 the summit is at 294.6°, 65.85 km, about 3.16° up. The maximum angle before the final 5 km of the massif is 1.80°. The high sample just below the peak is about 3.07°. From the south spillway near s4250 the intervening slope reaches about 10.2° and blocks it. Use the WNW view as a brief reveal. Other skyline vertices follow the DEM, without invented labels. The horizon mesh includes Earth curvature and projects the outer mountains towards the lake to fit the camera range. Near relief is drawn at real distance.

Using the same method with other peaks from [Rakhiot](https://www.peakbagger.com/peak.aspx?pid=10602), [Chongra](https://www.peakbagger.com/peak.aspx?pid=35255) and [Rupal](https://en.wikipedia.org/wiki/Rupal_Peak) gives this result at s2220. The maximum intervening slope excludes the last 120 m of each ray. Margins of tenths of a degree are sensitive to observer position and sampling. At s2540 Chongra just clears the intervening ridge by 0.042°. The game uses a simplified triangle mesh for this distant relief. Only Nanga Parbat is pinned to the specified summit elevation.

| Summit | Bearing | Distance | Apparent angle | Highest intervening angle | Terrain visibility |
| --- | --- | --- | --- | --- | --- |
| Nanga Parbat, 8,126 m | 294.573° | 65.845 km | 3.164° | 3.070° | Clear |
| Rakhiot, 7,070 m | 298.097° | 62.902 km | 2.379° | 2.271° | Clear |
| Chongra, 6,830 m | 305.185° | 63.637 km | 2.129° | 3.042° | Screened |
| Rupal Peak, 5,642 m | 286.942° | 59.824 km | 1.164° | 3.032° | Screened |

## Bake and material contract

The summer layer uses tile 43SEU and dates 2025-07-05, 08-21, 08-22 and 08-29, with scene classification rejection and four-pixel buffers. The clear fractions are 100%, 78.32%, 96.95% and 99.64%, respectively. Every output pixel had at least one clear observation. The median of clear observations supplies colour, near IR and shortwave IR. Very dark lake pixels can have both visible and near IR reflectance close to zero. A low SWIR test supplements the normalized water index.

The 2 m mask is interleaved half-float lateral metres and local water Y, with −1000 on dry ground beyond the banks. Use the second channel or the ford level in the descriptor to sample the ford surface. The runtime 32 m dictionary is too coarse for such small crossings. The splat is RGBA turf, mud, rock and water. Under the road blue highlights the washboard. Surface RG is normal XZ, B is sun visibility and A is folded station within 10 m of the centreline, moisture farther out. Other than the painted OSM corridor, roads use the track distance field. The street and tree tile indices are empty by design. Rocks and alpine vegetation come from the runtime scatterers.

The station list and intervals in `game/maps/deosai/map.json` are authoritative. At the three fords the water planes stay horizontal across the race corridor. The actual wet edges vary slightly on the 2 m grid. Start at 4,152 m. The low eastern saddle and its switchbacks lead into a west-facing climb. Peat precedes the switchbacks, and moraine and an exposed traverse follow the southern outlet. The sector flags are 540 m apart. The jumps have broad shoulders and sweeping exits.
