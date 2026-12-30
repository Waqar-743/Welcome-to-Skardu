# Wheel effects and blown sand

| Chosen | Other options | Why |
| --- | --- | --- |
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
| Use a wind-aligned 9 by 9 lattice of six-section strips with 84 nearby grains in the same batch | Flat sprites or a separate grain pass | Bent strips follow the height field with one extra draw and no new image. |
| Lift streamers over convex ground and lean the top edges across the wind | Uniform height or vertical cards | Sand curls off dune lips and stays visible from high cameras. |
| Modulate the shared gust with local phases and reuse the ground detail image for density | Fully synchronised waves or procedural fragment noise | The snakes thin out unevenly with one texture sample per fragment. |
| Stage sand shots on low-relief shoulders, use the hard start straight for asphalt and drive the spin with a fixed yaw rate | Depend on a single handling tune to spin unaided | The review samples real suspension, wheel inputs and pool depth across handling changes. |
