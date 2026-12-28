# Phase 1 checkpoint · 28 December 2026

**Stability baseline [04e53fd](https://github.com/diskondire/GTA-VI-RTS/commit/04e53fd3e5f4599f7c2d9888d172d6bdac6c2d8a)** on `develop/experiment-03`. Phase 2 was excluded from these tests. The revised essential checks passed. This table records the baseline decision. See the [integrated results on `b6deb32`](integrated-milestone.md) for the subsequent 31-minute run, transport failures and 40v40 comparison. The single-player session used 1.0.2.1 and VISE 1.0.0.

## Previous baseline

`112e73c` matched the installation at intake, passed 174 regression groups and strict checks of 17 scripts. The city replay had six post-fight arrivals and successful reinforcements. The matched rifle pair fired at 54.8 m. In a separate 40v40 Meadow fight, 14 survivors arrived on a new order. Combat had a median title reading of 40 fps and 25.0 ms, with 31.1 ms at the 95th percentile of 21 readings. The HUD peaked at 274 pieces with zero reported drops. These are baseline results only.

## Evidence by requirement

| Requirement | Status | Evidence and remaining action |
|---|---|---|
| Recover remote terrain, placement and fresh orders | Passed | `783bdbd` recovered actual missing collision and nine survivors arrived. `e1d0dea` retried a missing surface in 0.23 s. Both overhead and shallow encounters had 2/2 arrivals and individual and group reinforcements. Both views were subsequently exercised on `b6deb32`. |
| Exact incident and ambient NPC behaviour | Pending | `03a0c48` revisited the encounter sites and reproduced distant expiry. `e1d0dea` showed movement overhead but insufficient comparable distant samples. The original camera path and first rejected Move cause are unknown. Keep [#1](https://github.com/diskondire/GTA-VI-RTS/issues/1) open. Reconstructing the original path is deferred. |
| Police/SWAT conflict handling and eligible opponents | Passed | `04e53fd` deferred conflicting contacts, retained movement and engaged Security. Keep the case in focused regression. |
| Police versus Police firing | Blocked | On `e1d0dea` the engine treated opponents as friendly despite hostile groups. `04e53fd` reports the conflict. Use a mixed lineup. A law-only battle can remain undecided. |
| Dropped tasks and observed rifle recovery | Passed | `03a0c48` confirmed both rifles at 56.4 m. `e1d0dea` confirmed two ammunition decreases after two retries and a last approach. The matched long-range pair is deferred. Live mixed combat is recorded separately. |
| Consistent long-range fire without excessive closure | Failed | From 90.7 m on `e1d0dea` the open pair fired at 43.5 m. With a shuttle between them only Red confirmed fire at 36.7 m. Further tuning and matched pairs deferred by the owner. |
| Positive Parked Car | Failed | On `e1d0dea` an eligible unlocked, empty, parked, unclaimed, engine-off service coach produced 0/3 and 0/1 seats after about 26 s each. Neither queued drive ran. All four arrived on foot. The broader road-car investigation is deferred. Retain all eligibility checks. |
| Shuttle boarding, queue, travel, stop and unload | Passed | On `04e53fd` at North Field the drive waited for all four seat confirmations. The shuttle travelled 14.8 m, stopped 2.8 m from its goal at 0.04 m/s and all four returned to foot with U. Fresh foot orders reached 3/3 after cancellation and 4/4 and 5/5 after travel. |
| Blocked passenger and cancellation | Passed | `04e53fd` retried one seat, separated the stalled passenger, dispatched once and both soldiers reached individual orders. U prevented dispatch of a separate queued drive. |
| Wider transport regressions | Pending | Driver-only overflow was observed on `04e53fd`. On `b6deb32`, multi-rider overflow passed. A borrowed car failed to depart successfully and unloaded. Native retry remains pending. The exhaustive matrix is deferred. |
| Ownership and cleanup | Passed | `04e53fd` cleared both Patrol fields. The unloaded shuttle needed one automatic cleanup retry. Field clear followed 0.26 s later. The integrated mixed run also ended clear. |
| Continuous 30 minutes and matched 40v40 comparison | Passed on `b6deb32` | `04e53fd` ran separate 5 min 13 s and 11 min 28 s checks. Only the integrated build ran the full 31 min 18 s session and separate matched Meadow comparison with `112e73c`. |
| Offline and strict validation | Passed | `04e53fd` passed 201 groups and 17 strict scripts, with 65/65 installed files matched. Repeat after code changes. |

## Focused verification on 04e53fd

At Meadow the Police-only period lasted over 41 s. One conflict notice appeared with zero logged acquisitions or combat retries. Each confirmed conflicting pair is skipped for eight seconds. Manual targets are checked immediately. The first Red click hit an entity. Red moved to clear ground at (−1931.09, 1503.46) and all three arrived within 5.81 s. Blue also reached 3/3. A three-person Security reinforcement on each side produced confirmed shooting or ammo loss from all 12, plus health loss on both sides. The city replay also showed one notice and zero logged retries. After a casualty, 3/3 Red and 2/2 Blue arrived. Neither field needed a second reset.

Across the focused session, 23 HUD summaries peaked at 244 pieces with no reported drops or missed ticks. The 157 game-window readings had median 44 fps, median 22.7 ms and p95 24.3 ms. Activation logged a 56 ms hitch. For a narrower comparison, the opening 40 seconds of the same open rifle setup had median / p95 title readings of 20.0 / 20.3 ms on `112e73c` and 19.3 / 19.5 ms on `e1d0dea` (20 samples each). Draw counts and time of day varied. These are approximately two-second samples, not a distribution of individual frames. A general speedup has not been established.

At 09:27 SGT the field was clear, focus released and RTS off after two camera cleanup checks. The original game remained responsive. The session-only Alpha recipe was restored and checked in the builder. All temporary observers and player movement code were removed from the installation. The private rollback `rollback-112e73c` passed all 66 manifest checks including the unchanged pointer.

### Essential retest on `04e53fd` · 09:41 SGT

The unchanged 65-file installation was compared with the tested index again. Phase 2 and the Phase 5 redesign were absent. The private `rollback-04e53fd` manifest covers those files and the pointer. The original `rollback-112e73c` remains separate.

* **Cancellation and movement passed.** At North Field, U cancelled a queued shuttle drive before the first seat confirmation. Three boarding animations finished, nobody departed and all three disembarked. All three reached a fresh Move. On a second trip the driver waited for the fourth rider, who confirmed after 26.26 s. The shuttle travelled 15.1 m and stopped 2.5 m short at 0.04 m/s. U and a new Move yielded 4/4 arrivals.
* **Road collision and retry passed.** While the camera was away, the five-seat trip waited for road collision and expired after 2.64 s without dispatch. Returning to the road and issuing a fresh command produced 22.2 m of travel and a stop 2.5 m short at 0.06 m/s. All five disembarked and arrived on foot. One automatic cleanup retry preceded Field clear.
* **Blocked reservation passed.** At the city junction the stopped-driver order confirmed the new driver. A passenger remained 302.8 m away despite an approach request. Seat 0 was reserved, one alternate seat was attempted at 6.17 s, then the passenger split off on foot at 26.14 s. The queued drive dispatched once with the confirmed driver, travelled 35.9 m and stopped 2.5 m short at 0.03 m/s. After U the driver reached an individual Move. The separated soldier was selected on the beach and also arrived. This exercised a stalled approach. The cause of the stall is unknown.
* **Seat shortage was separate.** An earlier car exposed only the driver's seat for walk-in entry. The other soldier split once the driver was confirmed. This was an explicit Hijack, with no evidence for the deferred Parked Car case.
* **Shallow-angle placement and Move passed.** At the city waypoint, destination collision was absent at (1835.59, 143.30) and recovered in 0.15 s. All three Security soldiers appeared within 0.719 s with all kits confirmed by 1.290 s. The next Move required a surface retry. The ray resolved at (1822.00, 156.28) after 0.25 s and all three arrived within 5.16 s.
* **Ownership, responsiveness and cleanup passed within this scope.** Both split units obeyed individual orders. Cleanup reached Field clear at each site. The previous side isolation and conflict checks still apply to this unchanged build. The 201-group suite covers fault injection for lost ownership, changed occupants and unsafe exits. The retest saw 17 arrivals, no logged stall or error and no dropped HUD pieces. The initial HUD report spans idle time before the trial. At 09:53:09 SGT focus was released, the field was clear and RTS exited after two camera checks with the game still open.

Across 343 title readings the median was 42 fps and 24.0 ms, p95 25.2 ms. This transport and city sample is separate from the 40v40 comparison. The [integrated build](integrated-milestone.md) subsequently exercised multi-rider overflow, blocked departure, mixed play and 40v40. The stationary drive retry remains verified only offline. Keep the current streaming architecture.

[City evidence](city-recovery.md) · [Combat and transport evidence](field-measurements.md) · [Isolated player comparison](../research/player-streaming.md)
