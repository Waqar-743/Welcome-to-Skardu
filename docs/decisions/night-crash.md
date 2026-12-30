# Night shift — off-road driving, crashes and recovery

| Chosen | Other options | Why |
| --- | --- | --- |
| Cross each gate in the race direction, measured at the car centre in the horizontal plane. | Count a reverse crossing or a wheel touching a flag. | A turn back gives another run at the gate. The same width works for each body and on slopes. |
| Keep the first missing gate active through the finish. A later clean crossing clears the warning but the run stays off the leaderboard. | End the run immediately or erase the miss. | Players can still finish and watch their replay. |
| Search the wider track after 24 m away and every 12 m of travel out there. Sample every 20 m and refine locally. | Scan all road samples on every tick. | A driver can pick up a different bend without paying the full search cost each frame. |
| Warn 110 m inside the detailed area and return 8 m inside it, with no time charge. | A solid wall or a timed reset. | Leaves room to turn at racing speed. Only the map boundary interrupts free driving. |
| Replace the event's deep spectator boxes with four narrow spans per visible fence. | Keep the entire pen solid or drive through the rope. | Hidden back rows on Low should leave no wall. Match the event's 4 m spacing and 1.23 m posts. |
| Use sideways Jolt contact impulses measured by the change in normal velocity. Ignore upward contacts and custom suspension forces, including belly landings. | Estimate damage from total acceleration or add a separate belly sensor. | Keeps normal jumps and kerbs safe. Jolt already takes speed out of a hit. |
| Use 70%, 100% and 125% health and power loss by difficulty. Vehicle impacts use 65% of measured speed before classification. | Change the wreck speed with difficulty or treat cars like stone. | A severe wall hit still ends the drive on Easy. Rival contact leaves more room to race. |
| Merge equal or weaker bounces over 0.22 s. Medium hits take 10% power down to a 62% floor. | Charge every contact point or stall the engine. | One bumper can have several contacts. A damaged car can still finish. |
| Six local dents, a sagging lower bumper and dark rough paint below the windows. Keep the strongest bend at each vertex. | Detached parts, a moving bonnet or stacking displacements. | Limits stretching around the livery and avoids new body surfaces. |
| One batch of 14 short sparks and 10 grey puffs using the existing smoke atlas. Pitch up a separate gravel loop while sliding. | Extra particle systems and a new recording. | Reuses shipped assets and costs one draw while active. |
| Stop the race clock during the impact and pause the scene on the wreck card. Pause or losing focus suspends the impact. | Continue running physics behind the card or skip slow motion on pause. | The player can resume the same impact without losing time while away. |
| Easy restores 65 health and full power, removes dents and adds 10 s. Ordinary recovery keeps all damage. | Full health, retained smoke or restart only. | Repair has a visible cost and leaves less margin for another accident. |
| Recover at the latest upright road position capped by current progress, with 9 m of room before an outstanding gate. | Always go to the previous checkpoint. | Avoids replaying a whole sector or landing beyond a gate. |
| Less than 2 m of movement with a pedal held for 3 s triggers the hint. Show it immediately when wading or tipped on a side. | Use wheel speed or a timer while idle. | Spinning tyres and intentional stops give different results. |
| Put health above the rev counter and a large recovery button above that. Switch from mint to orange at 40 health. | Centre overlay or permanent desktop button. | Keeps the road and map visible. Touch keeps the button available throughout the drive. |
