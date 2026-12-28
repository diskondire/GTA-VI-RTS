# Phase 1 checkpoint · 28 December 2026

**Installed runtime [04e53fd](https://github.com/diskondire/GTA-VI-RTS/commit/04e53fd3e5f4599f7c2d9888d172d6bdac6c2d8a)** on `develop/experiment-03`. This is a focused stability checkpoint. Phase 2 is paused and excluded. The single-player session used 1.0.2.1 and VISE 1.0.0.

## Previous baseline

`112e73c` matched the installation at intake, passed 174 regression groups and strict checks of 17 scripts. The city replay had six post-fight arrivals and successful reinforcements. The matched rifle pair fired at 54.8 m. In a separate 40v40 Meadow fight, 14 survivors arrived on a new order. Combat had a median title reading of 40 fps and 25.0 ms, with 31.1 ms at the 95th percentile of 21 readings. The HUD peaked at 274 pieces with zero reported drops. These are baseline results only.

## Development builds

| Requirement | Status | Evidence and remaining action |
|---|---|---|
| Recover remote terrain, placement and fresh orders | Passed | `783bdbd` recovered actual missing collision and nine survivors arrived. `e1d0dea` retried a missing surface in 0.23 s. Both overhead and shallow encounters had 2/2 arrivals and individual and group reinforcements. Repeat in the mixed run. |
| Exact incident and ambient NPC behaviour | Pending | `03a0c48` revisited the encounter sites and reproduced distant expiry. `e1d0dea` showed movement overhead but insufficient comparable distant samples. The original camera path and first rejected Move cause are unknown. Keep [#1](https://github.com/diskondire/GTA-VI-RTS/issues/1) open. |
| Police/SWAT conflict handling and eligible opponents | Passed | `04e53fd` deferred conflicting contacts, retained movement and engaged Security. Keep the case in focused regression. |
| Police versus Police firing | Blocked | On `e1d0dea` the engine treated opponents as friendly despite hostile groups. `04e53fd` reports the conflict. Use a mixed lineup. A law-only battle can remain undecided. |
| Dropped tasks and observed rifle recovery | Passed | `03a0c48` confirmed both rifles at 56.4 m. `e1d0dea` confirmed two ammunition decreases after two retries and a last approach. Recheck the final integrated build. |
| Consistent long-range fire without excessive closure | Failed | From 90.7 m on `e1d0dea` the open pair fired at 43.5 m. With a shuttle between them only Red confirmed fire at 36.7 m. Repeat matched pairs and check delay, approach and damage. |
| Positive Parked Car | Failed | On `e1d0dea` an eligible unlocked, empty, parked, unclaimed, engine-off service coach produced 0/3 and 0/1 seats after about 26 s each. Neither queued drive ran. All four arrived on foot. Retry on a suitable ordinary road car with the existing checks. |
| Shuttle boarding, queue, travel, stop and unload | Passed | On `04e53fd` at North Field the drive waited for all four seat confirmations. The shuttle travelled 14.8 m, stopped 2.8 m from its goal at 0.04 m/s and all four returned to foot with U. Add a fresh post-unload Move in the next trial. |
| Blocked passenger recovery and overflow | Pending | Earlier tests on `ae72e31` and `8fa2b70` cover separate cases. Repeat on `04e53fd` or its successor, including a split soldier, one queued dispatch, a stalled departure and post-unload arrivals. |
| Ownership and cleanup | Passed | `04e53fd` cleared both Patrol fields. The unloaded shuttle needed one automatic cleanup retry. Field clear followed 0.26 s later. Repeat under mixed load. |
| Continuous 30 minutes and matched 40v40 comparison | Pending | `04e53fd` ran for 5 min 13 s in this check. Run the full uninterrupted session on the final build and compare the same Meadow setup with `112e73c`. |
| Offline and strict validation | Passed | `04e53fd` passed 201 groups and 17 strict scripts, with 65/65 installed files matched. Repeat after code changes. |

## Focused verification on 04e53fd

At Meadow the Police-only period lasted over 41 s. One conflict notice appeared with zero logged acquisitions or combat retries. Each confirmed conflicting pair is skipped for eight seconds. Manual targets are checked immediately. The first Red click hit an entity. Red moved to clear ground at (−1931.09, 1503.46) and all three arrived within 5.81 s. Blue also reached 3/3. A three-person Security reinforcement on each side produced confirmed shooting or ammo loss from all 12, plus health loss on both sides. The city replay also showed one notice and zero logged retries. After a casualty, 3/3 Red and 2/2 Blue arrived. Neither field needed a second reset.

Across the focused session, 23 HUD summaries peaked at 244 pieces with no reported drops or missed ticks. The 157 game-window readings had median 44 fps, median 22.7 ms and p95 24.3 ms. Activation logged a 56 ms hitch. For a narrower comparison, the opening 40 seconds of the same open rifle setup had median / p95 title readings of 20.0 / 20.3 ms on `112e73c` and 19.3 / 19.5 ms on `e1d0dea` (20 samples each). Draw counts and time of day varied. These are approximately two-second samples, not a distribution of individual frames. A general speedup has not been established.

At 09:27 SGT the field was clear, focus released and RTS off after two camera cleanup checks. The original game remained responsive. The session-only Alpha recipe was restored and checked in the builder. All temporary observers and player movement code were removed from the installation. The private rollback `rollback-112e73c` passed all 66 manifest checks including the unchanged pointer.

[City evidence](city-recovery.md) · [Combat and transport evidence](field-measurements.md) · [Isolated player comparison](../research/player-streaming.md)
