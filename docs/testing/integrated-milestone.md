# Integrated RTS Core & Stability checks

**28 December 2026, Singapore · [`b6deb32`](https://github.com/diskondire/GTA-VI-RTS/commit/b6deb327afb1b2a60b88ccb3cfcd36f39fe3fe6b) · single player 1.0.2.1 · VISE 1.0.0**

The [essential Phase 1 gate](phase-1.md) passed on `04e53fd` before integration. This run tests the added controls and transport changes on `b6deb32`. It keeps the original HUD, icons, player position and Police/SWAT conflict guard. Phase 5 design work is separate. These are development results. Owner playtesting remains open.

## Results against the revised priorities

| Check | Status | Evidence or remaining action |
|---|---|---|
| Continuous mixed play | Passed | 10:14:13.716–10:45:32.004, 31 min 18 s from RTS on to off. Four battles, live reinforcements, eight field cleanups, two city views, North Field transport, travel and a return to Meadow. No script reload or intervening exit. |
| Collision and surface recovery | Passed | A distant deployment needed real collision recovery. Six survivors subsequently reached both points of a queued route after a ray retry. See [city evidence](city-recovery.md#integrated-city-checks-on-b6deb32). |
| Post-combat movement | Passed for surviving soldiers | Overhead, both remaining soldiers reached a fresh Move. All six reached another after reinforcement. One earlier interrupted leg stalled and that soldier later died. See the [two partial orders](city-recovery.md#integrated-city-checks-on-b6deb32). |
| Cancellation, capacity and foot control | Passed | Boarding cancellation, braking, queues, overflow, split selection and independent post-unload arrivals were observed. |
| Blocked passenger recovery | Passed | The reservation retried once, split once and produced one dispatch. Both soldiers later reached individual Moves. |
| Borrowed-car route | Failed | The car ended 29.5 m from its goal. Automatic unload succeeded. Keep the failed departure visible for future transport work. |
| Stationary retry in the live game | Pending | No retry was logged. The existing regression verifies a single retry with the original deadline. A qualifying never-departed case is still needed for native confirmation. |
| Ownership, response and cleanup | Passed within tested scope | Control groups skipped casualties and refused a changed crew. All tested fields cleared. Identity loss and foreign occupants remain fault-injection coverage. |
| Stop, Patrol, waypoint queues and control groups | Passed | Observed repeat laps, replacement, combat interruption and resumption, the eight-point limit, shortcut isolation and ground and vehicle orders. |
| Persistent custom squads | Passed across script restart | The saved composition matched the on-disk record and deployed twice in a fresh VISE script instance. A full game restart was not performed. |
| 40v40 comparison | Passed | Both builds deployed 80 verified kits, reached a result and moved every survivor. See sampled timings below. |

## Commands and persistence

* **Orders.** Three soldiers reached each clicked Patrol point. All three interrupted Patrol to engage Security, fired or spent ammunition, resumed their interrupted legs after victory and reached them. A later Move with two additional points produced nine individual arrivals. A rejected click left the existing Patrol intact. Another trial accepted eight points, refused the ninth for all three soldiers and stopped all three. Each recorded 0.00 m maximum horizontal displacement over 21 samples.
* **Controls.** Both teams used slot 1 independently. Dead members were skipped. Clearing a slot left the existing order running. Field clear emptied the shortcuts. An unmodified 5 staged 5v5. Both survivors completed a circuit from the More menu, started another, switched to Hold and then completed Move followed by a queued Attack Move. Slots 5 and 9 were exercised without staging another battle.
* **Squads.** Esc cancelled a draft name containing command keys. Alpha was saved as Wedge with Trail ranger / Duke 556 / Stock, SWAT / PD-90 / 25% and Police / K17 / Stock. The version 2 `squads` value was verified on disk. Field clear and RTS off preceded the script restart. All three appeared by 0.358 s with kits confirmed by 1.034 s. At the end of the mixed session Alpha deployed again with all kits confirmed by 0.958 s. Both survivors and all three reinforcements reached a fresh Move. The file hash remained unchanged. Nine-slot handling, custom names, legacy import and refusal to overwrite unreadable or newer data also passed offline.

## Transport

At North Field, **X during boarding** cancelled a pending drive. Three boarding animations finished, all three disembarked without dispatch and all arrived on foot. A new trip waited for three confirmed riders. Its two legs covered 15.0 and 22.6 m, stopped 2.5 and 2.4 m from the targets and read 0.04 m/s at both stops. Stop during a further drive cancelled its tail and confirmed 0.03 m/s after 1.35 s with the crew aboard. U, recall and a fresh Move yielded 3/3 arrivals.

**Capacity.** Four rode the next shuttle. Two of three reinforcements found seats and the extra soldier split off once. With six confirmed, the shuttle travelled 23.9 m and stopped 2.4 m short at 0.07 m/s. The split soldier completed an independent Move. The original foot shortcut could not take control of the changed crew. After unloading, all seven reached a fresh destination. Reset with four aboard also reached Field clear. Two obstructed shuttle trips completed after detours. A later three-leg route reached all three stops.

**Occupied cars.** Both cases used explicit Hijack. An accelerating car cancelled the first takeover at 6.21 m/s. A late driver entry was reconciled and the driver returned to foot. On the next car, the driver confirmed while the passenger remained 290.8 m away. The passenger retried seat 0 to 1 after 6.10 s and split onto foot 25.84 s after reservation. The queued drive dispatched once.

**Failed trip, successful recovery.** After 24.14 s the second car ended 0.3 m from its start with 29.5 m remaining. The driver was back on foot 2.11 s later. The driver and beach passenger each reached an individual Move. The saved pair recalled 2/2. End displacement alone cannot establish peak displacement, speed at dispatch or continuous standstill. No stationary retry was observed. Neither occupied car supplies evidence for Parked Car.

## Performance

The same running game staged Security with FRA and stock armor at Meadow (−1948.6, 1493.6), standard overhead camera and catalogue open. All 80 kits were verified on each build. Blue was selected 6.14 s into baseline combat and 8.85 s into integrated combat. Staging ends at battle start, combat ends at the victory message. Values are nearest-rank statistics of game-window readings roughly every two seconds. The p95 column describes those readings, not individual frames.

| Build and interval | Duration | Samples | Median fps | Median ms | p95 ms | Median draws |
|---|---:|---:|---:|---:|---:|---:|
| `112e73c` staging | 45.63 s | 23 | 46 | 21.5 | 23.1 | 2,356 |
| `b6deb32` staging | 45.06 s | 23 | 49 | 20.5 | 22.3 | 2,047 |
| `112e73c` combat | 42.55 s | 21 | 40 | 25.0 | 31.1 | 4,203 |
| `b6deb32` combat | 39.16 s | 19 | 42 | 24.1 | 32.1 | 3,854 |
| `b6deb32` first 30 min of mixed play | 30 min | 900 | 42 | 23.8 | 25.7 | 3,205 |

Red won both 40v40 battles. The baseline had 14/14 fresh arrivals and the integrated build had 15/15 within 4.53 s. The six HUD summaries from staging through victory on each build peaked at 274 and 281 pieces respectively, with zero reported drops or missed ticks. Combat median time fell 0.9 ms while p95 rose 1.0 ms. With only 19 integrated readings, p95 is the highest reading. Lighting, draw counts, casualties and session age differed. This comparison cannot establish a general speedup or regression. No separate 40v40 was run on `04e53fd`.

Over the full 31 min 18 s, 940 readings had a maximum gap of 2.30 s. The 138 HUD summaries peaked at 252 pieces with no reported drops or missed ticks. VISE recorded a 54.442 ms hitch on activation. The run logged 141 arrivals across individual legs, one stalled leg and three automatic cleanup retries. Each retry was followed by Field clear about 0.26 s later. No unresolved cleanup or script error appeared.

## Verification and scope

The final clean index export passed **233 regression groups** and **20 strict VISE checks** with zero warnings or errors. The offline 40v40 HUD peak was 357 pieces with both nine-slot lists populated. All 68 installed files matched the export. The original pointer matched both 66-entry rollback manifests. At 10:48:34 SGT, the final field was clear, focus released and RTS off after two camera cleanup checks. The original game remained open. The private measurement process was stopped.

[Issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1) stays open. The original camera path and ambient NPC behaviour are unconfirmed. The independent evidence for [Police/SWAT conflict handling, long-range fire and Parked Car](phase-1.md) still applies. Those investigations and the exhaustive transport matrix are deferred. Keep the [existing streaming architecture](../research/player-streaming.md).
