# Keyboard handling and flight

| Chosen | Other options | Why |
|---|---|---|
| Keep the existing four-contact rig in `tools/cars/drive.py` and compare both controllers in one run | Separate handling script, single-track model | The same engine, friction budget and weather apply to each pair. The launch and drop checks remain available with `--legacy`. |
| Start a press just after a 25 or 60 Hz input sample and hold each sample through the 60 Hz steps | Ideal physics-tick presses, random event phase | Include input delay and make repeat runs comparable. |
| Rescale speed along the current velocity in steering trials only | Let speed fall during long snow turns | A given test speed means the same thing on the different surfaces. Drift trials retain drag and power. |
| Use the last quarter second before 45° for steady yaw and the first 90% crossing for response | Fit a response curve, take the highest yaw | A brief turn-in transient can exceed the steady rate. |
| Take the worse heading error on a 45° out-and-back lane change and measure release separately | Measure lateral distance after one turn | This exposes late direction changes and tail swing in the same units. |
| Require yaw below 0.06 rad/s and body slip below 3° through the rest of a two-second release | First crossing of zero | A correction that snakes across centre must settle again. |
| Enter at 17 m/s, tap for 140 ms, measure time to 15° and average the last half second before release at 2.5 s | Long handbrake hold, score peak angle alone | The original long-pull test exercises a different manoeuvre. A peak can hide a slide that disappears on power. |
| Keep the pilot and rival angle conversion and assistance on their existing command path | Convert their preview angle into a keyboard request | They already divide by the speed-dependent steering limit and use their own braking plans. |
| Give player steering a fast first movement and taper the rate as lock builds | Linear ramp, immediate full steering | Two or three ticks can correct a line. Reversals cross centre faster. |
| Blend out parking lock from 3 to 7 m/s, then aim 1.8 curve widths past the knee relative to front axle travel | Fixed speed fade, constant wheel angle | This gives about 95% of lateral grip before combined slip. The axle velocity includes yaw and wheelbase. |
| Use rear slip to correct the grip-limited yaw request and retain 14% of the unassisted moment in ordinary turns | Angle control alone, set angular velocity directly | The short car needed stability at speed. Accounting for rear axle speed reduced excessive slip in tight turns. |
| Remember a brake entry for 0.34 s and a lift for 0.25 s | Require simultaneous pedal and steering changes | A keyboard driver can change pedals over several uneven frames. |
| Require 0.6 s (0.32 s at first) of full throttle and near-full steering on a loose or wet surface for power-over | Immediate power slide, brake entries only | Leave ordinary corrections and dry asphalt bends planted. |
| Only arm donuts from low speed | Allow a fast corner to slow into a pivot | Long turns should continue as turns. |
| Aim for about 25° on pavement and 34° on sand, with 63% of that angle on opposite lock | Opposite input starts an immediate reverse slide | Maintain the original turn while tightening the drift. A short neutral gap lets fingers switch keys. |
| Add travel yaw to the slip correction and return up to 80% of lateral scrub work under power | Constant speed boost, hold a fixed yaw rate | The same angle works on different radii. Only a loaded, sliding tyre contributes to speed retention. |
| Ease out from the measured slip over 0.29 s and fade guidance over the end of a 0.85 s recovery | Centre on the body axis immediately | Limit snap as the rear regains grip. |
| Add tyre force leverage to the physical springs and increase it during slides | Tilt the mesh alone | The driver, collision body, wheels and recorded pose stay together. |
| Up raises the nose, Down lowers it and steering trims yaw. Restore stronger damping as tilt grows | Pitch down on throttle, clamp attitude | A small nose-up bias protects the front on a crest while the car carries rotation. |
| Soften fast compression on touchdown and slow extension for 0.52 s | Increase compression damping, apply a landing impulse | The model uses more of the available travel with little rebound. |
| Spread the landing penalty over the settling time and base it on slope-relative tilt | Penalise every jump by height | A level landing should preserve momentum. |
| Filter chase lift and use one downward pulse on landing, with separate crash shake | Add continuous airborne vibration, roll with the car | Keep the road readable at low frame rates. More velocity weighting opens the view into the slide. |
| Keep the latest physical binding per axis and latch short taps for one tick | Poll actions alone, extend every tap to a full display frame | Opposing keys have an order and quick taps retain the same minimum duration at different frame rates. |
| Use contact velocity minus tread speed to bias the existing spray, and roll the same cloud cards faster | More emitters, fixed symmetric fans | The rear plume changes sides with the slide while the current pool and area caps remain in force. |
| Queue landing energy per wheel and suppress a repeat burst from an early axle | One central burst, fire four at the first contact | Touchdown can span multiple frames. |
| Retain sliding tracks 55% longer, fade the skid imprint and smear out tread blocks | More strip slots, constant tyre print | A sliding tread scuffs a continuous path. Brief unloading can bridge a mark while a real jump breaks it. |

The estimates use flat ground, quasi-static load transfer and a separate vertical drop. They cannot establish lap times, crest attitude, rendered appearance or browser cost.
