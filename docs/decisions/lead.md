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
