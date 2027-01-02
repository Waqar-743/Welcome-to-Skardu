| Chosen | Other options | Why |
|---|---|---|
| Fixed 120 Hz, independent drawing state | Variable timestep | Repeatable steering, impacts and replay |
| Assisted yaw and separate travel direction | Unassisted tyre model | Space controls slide angle even with digital steering |
| Static racing line with local passing decisions | Recorded AI paths | Rivals can react to another car and run the same tyres |
| Baked float32 line with map signature and a runtime fallback | Solve at every construction | Cold line solve exceeded 60 ms under load. A changed map can still race immediately |
| 14 bytes per car per sample at 20 Hz | Store full body state | Five measured Deosai laps fit in 1.84 MB. Replay is visual only |
| Up to 5.5% gap power for rivals, Hard adds 6% power and 8.5% grip | Larger hidden boosts | Seeded bots can fight the player without overriding their position |
| Ghost outside the competitive field | Seventh collidable car | Results, damage, rank and contact events stay independent of saved runs |
