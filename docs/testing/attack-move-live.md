# Close Attack Move comparisons

Later [return-fire trials](red-response.md) began about 210 m apart and tracked individual targets, shots, reserve changes and model profiles. Keep the short-distance results here separate from those approaches.

28 December 2026 · Single-player · `develop/phase-4-scenarios`

[The earlier report](area-live.md) documents a walk-past on `0eb2e80`. Both soldiers kept the right native target while facing away, lost sight and resumed walking. Both arrived before the first observed ammunition decrease at 24.4 m. On `082dbd8`, the detector flagged a second walk-past. Both teams also fired at close range in separate tests. The timing change remains a partial result.

## Trial method

For the late-contact trials at Meadow, two K17 Security soldiers started as neutral on opposite teams, 26.2 m apart. The eastern soldier received Attack Move first, followed by the western soldier. The teams became enemies while moving. Mirrored trials swapped the teams between starting points. A firing flag or a decrease in the same weapon's ammunition before incapacitation counted as firing evidence. Health was tracked independently. Arrival is measured from the order controller, including post-contact movement. Cleanup follows a stop and verified field reset.

## First timing change

[`9a97977`](https://github.com/diskondire/GTA-VI-RTS/commit/9a9797729dec75cdcf5f9a85bcaa41739eada7ea) tested a bounded delay before returning to the route. A confirmed close contact with sight lost, negative facing, matching native combat and a drawn weapon could keep the original task. The old 1.5 s sight grace still applied. An optional `turnaway` alert used the existing private recorder.

* **Red first.** One soldier had a visible sample at 4.09 m but no close assignment. The other waited at 6.6 m. Both reached their destinations before ammunition loss at 24.3 m. The timer alone failed. A truce prevented further assigned attacks. The wounded soldier correctly refused Stop during transition and subsequently fell.
* **Blue first.** Both acquired. The alert detected Red facing away. Blue fired at 3.1 m, 3.16 s after acquisition. Red lost health. A later decrease of 17 rounds after incapacitation is insufficient evidence of Red firing.
* **Red first again.** Both acquired. Blue waited and Red fired after 2.94 s at 4.6 m. Red resumed and arrived.

## Revised timing on [`d767f55`](https://github.com/diskondire/GTA-VI-RTS/commit/d767f5534e5f030ad62af6197a09a6122f624012)

A neutral Attack Move had been updating its next contact time even when fighting was off. On a new automatic battle, participating walking Attack Moves now become eligible to check for enemies on the next normal soldier observation. The observation budget, eligibility and line-of-sight requirements still apply. The change does not compel an assignment.

When a visible contact opens within 10 m and is then lost, the controller checks for a visible replacement first. Once the normal grace expires, it can keep a close combat task after verifying the same live opponent, native combat, drawn weapon and a valid forward vector pointing away. The body may turn back before the sight reading changes. A verified turn can continue to wait through this gap, with a **3.5 s ceiling from initial acquisition** on that extra wait. A retry or replacement order ends eligibility for the original wait. Ordinary sight recovery, shots, ammunition use, reload or knockdown still have their own existing rules. There is no new native task, aim adjustment or damage change.

The alert checks for a second of continuous negative facing and lost sight during a matching close native engagement, after earlier forward sight. A brief disagreement between facing and sight before this second does not discard the earlier observation. Missing readings, a different target, intentional silence and weapon activity suppress the alert. It describes that interval only. A flagged soldier can still turn, fire or be hit later.

### Measured results

Nighttime follow-up trials used the same starting and destination points with both orders issued before hostility. Daylight, background traffic, actor IDs, animation timing and time between orders can vary. These trials cannot estimate the frequency of walk-pasts during normal gameplay.

| Trial | Close acquisition, Blue / Red | First measured firing evidence | Outcome |
| --- | --- | --- | --- |
| Red first | 4.8 / 4.5 m | Red shooting flag after 3.20 s at 4.6 m | Blue turnaway alert. Blue HP fell to 49. Red resumed and arrived. |
| Blue first | 4.3 / 4.6 m | Blue ammunition decrease after 3.08 s at 4.2 m | Red HP fell to 49. Blue resumed and arrived. |
| Red first repeat | None / 3.5 m | Red ammunition decrease 9.32 s after first acquisition, at 24.3 m | **Walk-past.** Blue already faced away with sight false at the first hostile sample. Red activated the wait at 7.9 m. The alert identified Red before separation exceeded 10 m. Both arrived before firing. Truce and both stops were verified. |
| Blue first repeat | 4.8 / 4.6 m | Blue ammunition decrease after 3.19 s at 4.2 m and a firing flag | Red HP fell. Blue resumed and arrived. |

The wider 49.6 m control on `d767f55` had Red and Blue acquire at 18.3 and 17.7 m respectively. Both spent ammunition at 12.9 m, after 1.82 and 2.05 s, before resumption. Red reached its destination. On the four close tests, three produced firing evidence before walking resumed. In the failure, by the time the turning soldier reported forward facing again, the runner was already over 10 m away. A truce or completed battle preceded each reset.

## Keeping a verified turn across the boundary on [`082dbd8`](https://github.com/diskondire/GTA-VI-RTS/commit/082dbd8938e31053e403b3b4471a42c65b3b8a4c)

A regression simulated the contact opening at 3.5 m, the defender waiting at 7.9 m and the runner reaching 12.5 m while the defender turned. The original task broke off prematurely on `d767f55`. On `082dbd8` only an already verified turn can keep its original wait out to 20 m. Acquisition and first qualification stay inside 10 m for this exception. The 3.5 s ceiling is unchanged. This range change adds no new type of native call or retargeting command. The test also covers expiry, excess distance, target mismatch and Stop.

### Latest field comparison

The timing column gives the requested delay between the second Attack Move click and opening the Teams panel. Changing diplomacy still takes several more inputs. These delays exclude input processing and the remaining time to contact.

| First order and delay | Close acquisition, Blue / Red | First measured firing evidence | Outcome |
| --- | --- | --- | --- |
| Red, 310 ms | 3.9 / 3.8 m | No sampled shot or ammunition loss | Both triggered `turnaway`. Blue resumed and fell at 5.1 m, 3.98 s after Red acquired. Blue HP fell from 150 to 0. Damage alone cannot establish a shot. Red arrived. |
| Blue, 450 ms | 2.9 m / none | Red spent ammunition 10.01 s after Blue acquired, at 24.4 m. Blue followed 0.15 s later. | **Walk-past.** Both arrived before firing. Both later lost health. Truce and a measured Blue stop preceded Red falling. |
| Red, 450 ms | 4.3 / 4.4 m | Red spent ammunition after 3.54 s at 3.0 m | Blue triggered `turnaway` and fell before resuming. Red resumed and arrived. |
| Blue, 130 ms | 4.9 / 4.7 m | Blue spent ammunition after 3.08 s at 3.8 m | Red triggered `turnaway` and lost 101 HP. Blue resumed and arrived. |
| Red, 130 ms | 4.2 / 4.3 m | Red had a shooting flag after 3.07 s at 4.6 m | Blue triggered `turnaway` and lost 102 HP. Red resumed and arrived. |

Three of the five close trials showed firing before movement resumed. One recorded damage without direct firing evidence. One was a confirmed walk-past. Across 512 close samples, the recorder reported six `turnaway` incidents and one skipped sample in the 450 ms Red-first trial. The alert occurred in both early exchanges and the failure. It indicates a temporary loss of facing and sight, so the timing of the first shot, movement and arrival still has to be checked.

The separate 49.6 m control used Red first and the usual 130 ms delay. Blue and Red acquired at 18.2 m and 17.5 m. Both spent ammunition at 12.1 m, after 1.89 s and 1.81 s respectively. Red lost health and fell. Blue resumed and arrived.

**The runner case was reproduced.** With Blue first and the longer delay, Red already faced away without sight at the first hostile sample. Blue entered the extra wait at 8.4 m. The detector reported the turn at 9.99 m. Blue still had the correct native target at 10.87 m, faced back toward Red at 12.36 m and retained combat through the 16.25 m sample. Sight remained false. By 18.11 m the order was moving again, with all 100 rounds. Extending retention across 10 m worked mechanically but failed to restore sight or produce an early exchange. A false sight reading does not identify an obstruction or a navigation fault.

### Starting the orders with the teams already hostile

At the same Meadow positions, both units first received Stop under neutral diplomacy. Each had 0.00 m maximum displacement. Switching to Enemy before issuing either order left both stopped about 26.2 m apart. This isolates the order timing from the earlier diplomacy change during travel. The unit starting on the east side still received the first order. The soldiers did not receive their commands simultaneously.

* **Blue first.** Blue ran toward Red with a forward dot of 0.75–0.87 in seven samples spanning 25.51 to 12.52 m. Speed reached 5.78 m/s. Each reported sight false and no target. Red acquired at 16.5 m. Blue acquired at 11.1 m, 0.75 s later. Red spent ammunition 1.70 s after acquiring at a separation of 8.4 m. Blue fell and Red completed the route.
* **Red first.** On the same east-to-west path Red acquired at 25.7 m and spent ammunition at 23.0 m, 2.36 s after acquisition. Blue reported sight false on the western approach through the 20.47 m sample, acquired at 20.3 m and spent ammunition 2.48 s later at 19.3 m. Blue's health fell from 150 to 48. Red resumed and arrived.

Both times the waiting soldier stayed at speed zero with all 100 rounds until ordered. Neither trial produced a walk-past. A delayed first sight reading can coincide with running directly toward another soldier, even when the body faces the opponent. This differs from losing sight mid-turn after combat begins. The two trials cannot establish a team effect, a defect in the terrain or how often either case occurs.

### Frame counters

These are readings from the game window about every two seconds during the first ten seconds after hostility in the 26.2 m trials with hostility switched during travel. The p95 is over sampled readings. Time of day, scene contents and timing varied, so these figures do not isolate the cost of the change.

| Build | Trials | Readings | Median FPS | Median ms | p95 ms | Median draws |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `0eb2e80` | 3 | 15 | 52 | 19.3 | 19.9 | 1,711 |
| `9a97977` | 3 | 15 | 52 | 19.1 | 19.5 | 1,471 |
| `d767f55` | 4 | 20 | 52 | 19.1 | 19.2 | 1,426 |
| `082dbd8` | 5 | 25 | 51 | 19.5 | 19.9 | 1,462 |

The [40v40 comparison](area-live.md#performance-and-regression) used `0eb2e80`. Its results do not establish 40v40 performance on the latest runtime.

## Offline results

The real controller failed a new coasting test at 10 Hz on `0eb2e80`. The first change passed that test at 10, 30 and 60 Hz. A separate regression then failed on `9a97977` when diplomacy changed just after a neutral travel check. With `d767f55` both tests passed, including the queued second destination and the bounded wait when facing returns before sight.

| Build | Luau groups | Python tests | Strict VISE | Verified install |
| --- | ---: | ---: | ---: | ---: |
| `9a97977` | 338 | 8 | 29 clean | 454 files, 26 scripts clean |
| `d767f55` | 340 | 8 | 29 clean | 454 files, 26 scripts clean |
| `082dbd8` | 341 | 8 | 29 clean | 454 files, 26 scripts clean |

The final strict check used the 26 byte-matched installed scripts alongside the three experimental modules. The installed VISE library provides `ui_kit_draw`, which is absent from a bare checkout. The offline sprite peak was 335 of 360 pieces.

Negative cases covered wrong or unreadable targets, stale tasks, deliberate silence, lost engagement, changed or cancelled orders, loss of an eligible opponent, movement, replacement contacts, a previous shot, distant peers, different elevation and invalid facing. The dense offline 40v40 replay compared writes and assignments with tracing off and on. It cannot establish live performance on this revision.

Replaying the detector on derived Attack Move observations from ten private 1v1 captures flagged seven actors across six captures, including both participants in the original mirrored failure. It stayed silent on the earlier P2B run, the two wider controls and an intermediate start. This retrospective check used selected data and cannot estimate precision or recall. Neither raw captures nor screenshots are included.

## Disposition

**Partial.** Keep the close-contact defect open on this isolated branch. The new alert locates a suspect interval. Retaining the existing task gave some soldiers time to turn, but this series does not show a reliable reduction in walk-pasts. Separate loss of sight before a first assignment from loss after a confirmed native engagement. Keep the deadline, diplomacy, visibility, identity and cleanup checks intact.

The wider control had 34 samples. The two hostile-start controls had 44 and 142 samples. None of these three traces reported incidents or skipped samples. In the final trial, Red's Stop after arrival recorded 0.00 m maximum displacement over 19 samples. Backspace reached Field clear, Home released streaming focus and End reported OFF after two cleanup attempts. The normal player camera returned, initially pointing upward. The view was levelled without moving the player. The game remained responsive. Saved squad data matched the pre-session backup. The private frame sampler was stopped after the wider control and the two later unit traces ended at reset.
