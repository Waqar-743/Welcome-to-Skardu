# Night report, 31 December 2026

Everything is on the local branch `night-work` (nothing pushed, `master` untouched, you are the only author).
To play: double-click `Play Sarfaranga Rally.bat`. If the browser still shows the old game, press Ctrl+F5 once.

Pictures: `docs/images/night-race.jpg`, `night-offroad.jpg`, `night-damage.jpg`, `night-crash-snow.jpg`.

## Done
| Step | What is in the game now |
|---|---|
| Desert | High and low dunes up to the road, dips, seven jumps, 2,980 rocks, snowy mountains |
| Road | Worn asphalt with cracks, patches, sandy edges, faded paint and tyre marks, blended into the sand |
| Light | Low golden sun (16:27), long dune shadows, light haze |
| Drifting | Brake while turning: the back slides out. Full steering with gas: a 360 in 4 to 4.5 seconds. No flipping |
| Wheel effects | Sand, dust, snow powder, mud and splashes from each wheel, stronger with speed and sliding. Tracks in sand and snow |
| Feel | Wind-blown sand, moving suspension, landing shake, new engine and tyre sound |
| Off-road | Drive anywhere. Top speed on sand is 89 to 90% of the road. No invisible walls. A missed checkpoint is shown and the lap does not count |
| Crashes | Health bar; light, medium and heavy hits; dents, sparks, smoke, less power; WRECKED screen. Easy can return to the last checkpoint (+10 s) |
| Stuck | "Press R to recover", 3-second penalty, also a touch button |
| Rivals | 1 to 5. They overtake, avoid rocks and cars, make mistakes and recover |
| Difficulty | Easy, Medium, Hard. Rivals use the same engines and tyres as you, so no impossible speeds |
| Race rules | 3-2-1, false start (+5 s), 1 to 5 laps, live position, lap time, wrong way, results with Restart and Menu, best times saved |
| Menu | Car, rivals, difficulty, laps, weather, settings, Start |
| Settings | All numbers are in `game/settings.gd`, each with a comment. Only the dune height is in `tools/track/bake_track.py`, because the ground must be baked again |

The driver, the name WAQAR AHMED on the cars, ghost, replay, cameras, voices, rain and snow are still there.

## Full races in Chrome on this laptop
Real web export, 5 rivals, 1 lap, picture quality Medium. The game's own autopilot drove your car. No errors in any run.

| Race | Your place | Your time | Rivals (s) | Average FPS | Lowest 10 s |
|---|---|---|---|---|---|
| Easy, clear | 1 of 6 | 242.2 s | 247.6 to 273.6 | 41 | 33 |
| Medium, clear | 4 of 6 | 239.0 s | 232.5 to 252.5 | 38 | 28 |
| Hard, clear | 6 of 6 | 249.3 s | 225.3 to 248.6 | 44 | 36 |
| Medium, snow | 1 of 6 | 292.2 s | 293.3 to 310.3 | 40 | 31 |
| Hard, rain | 4 of 6 | 257.8 s | not kept | about 38 | 30 |

- During the first half of the Medium race another program was working on the laptop, so that speed is a little too low. An earlier Medium race gave 33 to 42 FPS.
- The slowest part is always the same place, about 40 seconds after the start. It is below the 40 FPS goal there.
- The rain race was run before the last changes (dents, shade on cars, finish camera, small fixes). The three clear races and the snow race had those in, except two tiny fixes to records and pause text.
- Rival times are estimates for the cars still driving when you finish. They are marked with "~".

## Races without pictures (automatic test, 5 rivals, 2 laps)
| Weather | Easy | Medium | Hard |
|---|---|---|---|
| Clear | 1st (you 230, rivals 241) | 4th (230 / 229) | 5th (230 / 221) |
| Rain | 1st (250 / 262) | 4th (250 / 249) | 5th (250 / 241) |
| Snow | 1st (284 / 302) | 2nd (284 / 286) | 4th (284 / 280) |

Best lap in seconds, rivals = the middle rival. All rivals finished all nine races. A five-lap race also ran to the end without problems.

## Other tests, all passed
- Handling: all four cars, clear, rain and snow. 60 random key sequences per car, on flat ground and on a slope: no flip.
- Rules: checkpoints, missed gate, wrong way, false start, laps, records, recovery, pause.
- Crashes: all hit levels, wreck, repair, rival contact.
- Ground: jumps, rocks, edge of the map.
- In Chrome: crashes, rolled-over car, recovery, wreck screen, off-road, pause, results, replay, menu. 38 to 47 FPS, with one drop to 29.
- A small Astra model checked the code and pictures twice. Its real findings are fixed, except the rival name question below.

## Not done, or weak
- **No touch steering.** Only the Recover button works by touch. A keyboard or gamepad is needed.
- Hitting the ground hard with the belly after a jump causes no damage. Only side and front hits count.
- The rivals also carry WAQAR AHMED on their cars. On the results they have their own names.
- The wheel-spray and blown sand are drawn pictures, not a real simulation. Very close they look soft.

## Not tested
- No person has driven it. How drifting, sound and difficulty *feel* needs your hands and ears.
- Gamepad, touch screen, phones, Firefox, Safari and other computers.
- Nobody has listened to the new sound.
- Races of 2 to 5 laps in the browser (only in the automatic test).

## If you want to change something
Open `game/settings.gd`, then make a new browser build (see `README.md`).
| Wish | Number |
|---|---|
| Faster or slower rivals | `pace` in `DIFFICULTY` |
| More or less sliding | `DRIFT_ANGLE`, `DRIFT_REAR` |
| More or less dust | `DUST_DENSITY`, `DUST_SIZE` |
| More or less blown sand | `BLOWN_ALPHA` |
| Lighter or darker road | `ASPHALT_LIGHTNESS` |
| Softer crashes | `CRASH_MEDIUM`, `CRASH_HEAVY` |

All taste decisions with the other options are in `docs/DECISIONS.md`, under "Night work".

## How it was made
Three Codex logins were used. Codex wrote the features, and I reviewed them, tuned numbers and fixed small problems. One ran out of credits at the very end, just before it could write its last summary. Its code was complete: I read it and it passed the tests. Nothing was bought. Colab worked, so no notebook was needed; both Colab machines are stopped.
