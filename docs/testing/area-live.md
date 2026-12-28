# Live checks for P2B and area orders

28 December 2026 · Single-player · 2560 × 1440 · Carbon sprites · `develop/phase-4-scenarios`

See the [later close Attack Move trials](attack-move-live.md) for the timing changes and verified limits following this checkpoint.

These are focused field checks. No branch was merged. The scenario editor modules remain offline. The [prior endurance run](integrated-milestone.md) applies to its own build.

## Fire discipline and search

| Check | Build and result |
| --- | --- |
| Opposing Security Attack Moves at Meadow | On [`e25def5`](https://github.com/diskondire/GTA-VI-RTS/commit/e25def53a70fe42a0ac7eb6b295418726ebe9382), close contact at about 4 m was followed by resumed movement before firing. Blue reacquired and spent ammunition 3.41 s after initial acquisition. On [`d0af7ad`](https://github.com/diskondire/GTA-VI-RTS/commit/d0af7ad304f4d30f184da348c48f9fcae5e0c2c1), both sides spent ammunition before their route resumed, at 2.34 and 2.66 s. Both lost health. Blue subsequently arrived. The routes were comparable, with different contact geometry. |
| Measurement | The P2B crossing recorded two same-weapon ammunition decreases in 52 samples but no sampled shooting flag. Sampling can miss short shots. A separate mirrored test below reproduced a walk-past. One inactivity flag in a different trial followed an exchange of fire. It cannot diagnose the cause on its own. |
| Hold fire and Return fire | On P2B, a mixed selection returned to the same mode, group 1 recalled 2/2 and manual attack was blocked under Hold fire. The initial 2v1 observation showed no ammunition or health loss. A verified shot made only its actual target eligible to respond. One response window expired without a shot. In a separate run Blue acquired on Red's observed shot, matched the native target and spent ammunition 1.89 s later. |
| Seek & Destroy | On P2B an unopposed four-leg sweep ended in Stop. Queue append was refused. Hold fire stopped another sweep. A two-point patrol completed its loop and accepted replacement by Seek, then Move. On the opposed sweep Blue advanced, acquired with sight at 17.4 m and spent ammunition 1.71 s later. The target lost health. Blue resumed, reached all four checkpoints and stopped. A further Stop recorded 0.00 m over 20 samples. |
| Shuttle | On P2B the driver and front passenger both boarded. U returned both to foot and both arrived at a fresh Move. On a second trip U cancelled a queued drive before the first confirmed seat. Both boarding animations finished and both exited. No dispatch or departure was observed. Both arrived on foot again. Cleanup retried once before Field clear. Borrowed vehicles were outside this check. |

The baseline and P2B ran in the same game process. These small tests establish examples of actual behaviour. They do not establish a general fix for missed shots, long-range combat, law-unit friendliness, firing through obstacles or [issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1). Long sweeps, a forced blocked detour and expiry remain offline coverage.

## Establish Defence and Secure Area

On [`2bdcdfb`](https://github.com/diskondire/GTA-VI-RTS/commit/2bdcdfb57eecb77c538d6e3dbcc80f3900d3d1bc) the first edge click hit an entity. The picker kept the centre and accepted a second edge on clear terrain. Two soldiers reached separate posts on the 17 m ring. A fresh Move replaced defence and both arrived.

* **Face Outward** corrected measured bearing errors of 59.3° and 115.7° to 0.0°. A stationary opponent inside the ring remained behind both soldiers with neither reporting sight. Moving that opponent into the northern sector led to acquisition at 6.9 m, a shot 1.96 s later and six rounds spent. Both soldiers stayed on their posts at recorded precision. The firing soldier faced off-axis after the exchange. A single initial turn can leave gaps.
* **Fixed Post** and ordinary defence both produced zero sampled displacement against a stopped target in the eastern sector. The ordinary pair spent 16 rounds and the fixed pair 17. Both fixed soldiers subsequently reached a roughly 20 m Move. This comparison showed no additional drift benefit. On [`8b3a2eb`](https://github.com/diskondire/GTA-VI-RTS/commit/8b3a2eb138e7b53f1a24d7a44aceef693df7835e) the game confirmed movement mode 0 on four separate defenders. Stopping group 1 left group 2 defending. Both shortcuts recalled 2/2 and were cleared.
* **Secure Area** completed a single-person sweep and a two-person cross-slope sweep. The pair completed six movement arrivals, switched to defence roughly five seconds later and returned to their posts. Hold fire cancelled another sweep. During an opposed run, a target-matched shot and ammunition loss preceded both soldiers moving again, finishing and returning to defence.

### Uneven terrain

Three paired searches at Meadow originally ended incomplete. Two displayed 17 m and one 12 m. Tracing on [`8b3a2eb`](https://github.com/diskondire/GTA-VI-RTS/commit/8b3a2eb138e7b53f1a24d7a44aceef693df7835e) reproduced ground-height rejection on waves three and four at the original centre. The points were using the centre elevation across a slope. Neither failure awarded an all-clear.

On [`ca3fa41`](https://github.com/diskondire/GTA-VI-RTS/commit/ca3fa411508f6b6f59fc7ffa9d70c2cbd5416af2), only a generated search leg rejected for height can follow a sequence of dry, collision-loaded ground samples. Steps are at most 2.5 m apart. The existing 0.8 m ground tolerance applies at each step. The controller checks at most one step per actor observation. It keeps the original horizontal goal and still checks the destination, occupancy, reservations and observed arrival. Stale progress fails closed. The field clock and search deadline continue.

All three routes then completed in game. The original 17 m and 12 m rings used the same centre and edge. A nearby 17 m repeat used the same inputs with under 0.1 m of observed pick variation. About 5.3 s elapsed from the last search arrival to each defence handoff. Both soldiers returned after each sweep.

### Opposed search after the fixes

On [`0eb2e80`](https://github.com/diskondire/GTA-VI-RTS/commit/0eb2e80d030cf778014d828515caa6b80da6e046), two soldiers searched the 17 m slope with Face, Fixed and Auto enabled. After contact at 13.3 m one fired 1.61 s later, spent 11 rounds and the opponent lost 102 HP. Both resumed moving, completed the outer legs and returned to their posts. Both reported movement mode 0. Heading errors fell from 141.0° and 167.3° to 0.0°. The outdoor probe checked eight of 13 nearby objects and found no door. Both recorded zero Stop displacement over 19 observations. The field cleared.

### Automatic Garrison

* On `2bdcdfb` manual entry at the gas station used an approach hint. An interior and room were observed. Room View worked and the same entrance returned the soldier to the street. At the motel the holstered pair had no Area action. A manual office entry worked. Stop inside did not remove the Exit requirement. Street exit was confirmed at 3.4 m depth.
* On `8b3a2eb` an automatic probe expired without scanning. Soldier origins were roughly a metre above pavement. On `ca3fa41` the arrival gate uses the surface beneath the actual soldier, verifies its height against the post, bounds the soldier offset and checks slope, water, collision and ownership again before dispatch. The gas station probe now ran. It checked eight of 122 objects and found no verified entrance, including on a repeat after manual entry.
* On `0eb2e80` one marked physical door takes the place of the generic batch when available. Its identity, geometry, lock and room conditions must pass fresh reads. Hints and aliases cannot qualify. The marker was already visible on the first run in this previously visited area. Both before and after another manual visit the automatic check reported **no interior navigation point**. The soldiers stayed outside. Manual entry reached a real room at 2.1 m depth and exited at 2.5 m with both street checks zero. The two stopped and the field cleared.

Safe refusal is confirmed at this door. Automatic traversal is unverified there. A manual crossing does not establish the independent interior navigation sample required by Auto.

At the motel on `0eb2e80`, a manual search identified a physical, unlocked, one-sided office door. Two eligible soldiers placed on the gravel apron reached posts on a 19 m ring. The automatic check returned the same **no interior navigation point** result. Manual Garrison from the street-side post reached a confirmed room after one retry, 2.1 m inside. Stop measured 0.00 m over 18 samples. Exit remained available. Room View and its return worked. Manual Exit through that door reached a street depth of 3.3 m, with both room and interior zero. The identical centre and edge produced the same automatic refusal after the visit. Both stopped at 0.00 m over 18 samples.

The two refusals identify the same gate at two entrances. The current result does not distinguish a failed safe-coordinate call from a returned point outside the depth, distance or height tolerances. Keep those checks. An automatic approach, cancellation during that approach, room combat, locked or changing entrances and shared-door contention remain unverified in game.

## Close Attack Move crossing on `0eb2e80`

**Reproduced.** Two K17 Security soldiers passed one another without firing during a close encounter. They later exchanged fire after each arrived. This reproduces the reported behaviour in a controlled setting. The exact historical encounter remains unknown.

At Meadow both Attack Moves were issued while neutral. Changing diplomacy to Enemy while they were moving gave a controlled late contact. The three 26.2 m trials used the same four ground points within 0.1 m. In the mirrored run the teams traded starting positions and the first order remained on the same route. This is sensitive to path, timing, terrain and facing. It does not estimate frequency during ordinary play.

| Starting distance | First order | Observation |
| --- | --- | --- |
| 26.2 m | Blue | Red acquired at 5.0 m, Blue at 3.8 m. Minimum separation 3.45 m. Red lost sight for eight consecutive observations over 1.19 s, facing dot down to −0.94, while still in native combat with the correct target and full ammunition. Blue spent ammunition after 2.61 s. Red HP fell from 150 to 49. Blue arrived. No incident in 122 samples. |
| 26.2 m repeat | Blue | Same four picks within 0.07 m. Both acquired. Red lost sight, faced away and resumed moving at 4.25 m with 100 rounds. Red HP subsequently fell from 150 to zero. No shooting flag or ammunition change in the 40 samples before the fight ended, so the source of that damage is unconfirmed. |
| 26.2 m mirrored | Red | Both acquired with sight at 4.1 and 3.8 m. Closest sample 3.76 m. Their relative positions reversed. With ammunition still 100 each, both resumed at about 5.6 m and reached opposite destinations. Red and Blue first spent ammunition **9.56 and 11.66 s after their initial acquisitions**, at 24.4 m. Both subsequently had target-matched firing flags. A truce stopped combat and both recorded 0.00 m over 19 Stop samples. |
| 36.7 m | Red | The first placement on one side was obstructed. An adjacent clear point was used. Acquisitions were still close at 6.1 and 3.7 m. Red spent ammunition after 3.32 s, Blue lost health and Red resumed and arrived. |
| 49.6 m | Blue | Blue resumed after losing sight, then reacquired at 8.9 m. Both spent ammunition. Red arrived. |
| 49.6 m mirrored | Red | Both acquired with sight at 16.8 and 13.6 m. Ammunition fell 1.74 and 1.39 s later respectively, before either resumed. Blue arrived. |

In the mirrored close trial Red and Blue had ten and nine consecutive samples respectively with matching assigned and native targets, permission to fire, native combat true, negative facing dot, reported sight false, no reload, no knockdown, no shot and unchanged ammunition. No samples were skipped. The two inactivity alerts in 275 observations both came **after** the exchange started. Neither identified the pass.

The [detector](../../scripts/lib/rts_telemetry.luau) looks for sustained sight without native combat for a missed crossing. The dry-fire rule instead requires sight and forward facing during native combat. Neither fits the observed loss of sight. The [advance controller](../../scripts/lib/rts_battle.luau) normally allows a 1.5 s sight gap, with a separate check for recent firing activity. The observed resume is consistent with that expiry. The traces do not say why the engine rotated the soldiers, or whether any particular surface blocked their sight. A body heading is not a weapon aim vector.

## Performance and regression

Each row summarizes game title counters sampled about every two seconds. The p95 is over those readings. It cannot represent the slowest 5% of individual frames. Camera contents, time of day, streaming history and selection timing differed. Treat small changes as descriptive.

| Scene and revision | Samples | Median FPS | Median ms | p95 ms | Median draws |
| --- | ---: | ---: | ---: | ---: | ---: |
| Meadow K17 3v3, first 30 s · `e25def5` | 16 | 52 | 19.3 | 19.8 | 1,327 |
| Same · `d0af7ad` | 14 | 54 | 18.4 | 18.7 | 1,203 |
| Same · `0eb2e80` | 15 | 52 | 19.2 | 19.5 | 1,823 |
| 40v40 staging · historical `b6deb32` | 23 | 49 | 20.5 | 22.3 | 2,047 |
| 40v40 staging · `0eb2e80` | 22 | 48 | 20.75 | 22.4 | 2,106 |
| 40v40 combat · historical `b6deb32` | 19 | 42 | 24.1 | 32.1 | 3,854 |
| 40v40 combat · `0eb2e80` | 21 | 41 | 24.3 | 29.7 | 3,924 |

All six in the final 3v3 showed a firing flag or spent ammunition. First ammunition loss came 1.65 s after acquisition. The stationary P2B 1v1 trace-off and trace-on windows had 13 and 14 readings respectively, both at 56 FPS and 17.9 ms median, 18.1 ms p95. On `8b3a2eb` one resting pair versus two pairs gave 19.55 and 19.5 ms median over six and 12 observations. These small windows cannot bound overhead. A roughly 76.7 ms VISE hitch during final sprite startup is separate from steady combat.

The Meadow 40v40 used Security, FRA, stock armour, overhead catalogue open and trace off. Staging took 44.69 s and combat 41.13 s versus 45.06 s and 39.16 s [previously](integrated-milestone.md). Blue selection happened 11.48 s into combat versus 8.85 s previously. Seven HUD reports from staging through victory peaked at 198 of 360 pieces, with no tick gaps or drops reported. All 80 soldiers were verified. Firing flags covered 31, ammunition decreases 37, with 49 unique across both (23 Blue and 26 Red). The other 31 are unconfirmed. Red won. All 16 survivors reached a new Move in about 13.5 s and accepted Stop. The field cleared. Both team presets returned to K17.

**Offline** · `d0af7ad` passed 281 Luau test groups, eight Python tests and 24 strict VISE checks. `0eb2e80` passed 335 groups, eight Python tests and 29 strict checks including three experiments. Quiet mocked eight-squad load measured 29.98 and 33.35 actor calls per tick with options off and on, with the same 202 peak. All 454 staged RTS files matched the installed set. All 26 installed runtime scripts passed strict validation with no errors or warnings.

## Boundaries and cleanup

Phase 3 vehicles and scenario scoring are separate. No automatic fortifications, door unlocking, guard-task overrides or player relocation were tested. Automatic entry, reliable close crossing fire, broad cover effectiveness, casualty redistribution and owner acceptance remain open. No fresh endurance run was requested.

Backspace completed each field reset before another trial. At the final `0eb2e80` stop the field was clear, streaming focus was released and RTS reported OFF after two camera cleanup attempts. The normal player view was visible. The game remained open. Saved squad data matched the original copy. Only aggregate results are published.
