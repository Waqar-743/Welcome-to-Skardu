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
