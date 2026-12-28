# Phase 3 · Ground vehicles and crew trials

**Offline checkpoint, 28 December 2026.** Branch `develop/phase-3-vehicles` starts from P2B `d0af7ad304f4d30f184da348c48f9fcae5e0c2c1`. Only [transport](../../scripts/lib/rts_transport.luau) changes in the script tree. The three modules in [experiments](../../experiments/) run through the offline harness. There is no new HUD, hotkey, auto-fire task, scenario code or installation. The last verified installed build remains `e25def53a70fe42a0ac7eb6b295418726ebe9382`. P2B live acceptance remains on hold.

## Crew assignment

[Plan, dispatch, observe and cancel](../../experiments/crew_plan.luau) use distinct steps. Pass an ordered list of empty, claimed Shuttles and idle selected infantry on one command side. Every car gets a driver before passenger allocation. The planner fills one place per vehicle each round, preferring the driver's squad, then proximity and serial. The ceiling is six per vehicle including the driver. Excess members stay on foot. The planner preserves physical squads and command ownership.

Dispatch recomputes the proposal, checks all vehicles and crews before the first task, repeats each check at boarding, and uses the existing transport controller. A proposal can be refused if actual usable doors fall short. A changed second vehicle can interrupt dispatch after the first has started. Cancellation requests an unload for matching reservations only. Continue normal transport and roster ticks through exit and cleanup. A successful request cannot certify disembarkation. Ready requires confirmed seats and complete manifests on every vehicle. There is no convoy routing.

[Mock trials](../../tests/transport.luau) assigned 12 of 13 selected soldiers to two Shuttles and kept one on foot. They refused an invalid second vehicle without entry writes, drained the first after a mid-dispatch refusal, and rejected stale ride records. No mock teleports or synthetic paths are used to establish driving success. The harness supplies seat observations explicitly.

## Faction catalogue and provenance

[Ground catalogue](../../experiments/ground_catalogue.luau) contains 15 unique model IDs. The faction choices are proposals for browsing and convey no team permissions. The shared Shuttle remains the only allowed vehicle. Police browsing includes SWAT. Dealer and Mafia share the Primo.

| Filter | Candidate model keys | Separate factory preset where present |
| --- | --- | --- |
| Shared | shuttle | Existing RTS vehicle |
| Police | stanierg2, buffalo6, granger | 8BDE041C, 845C4327, F6263CCA |
| SWAT | riot | 0948AC66 |
| Security | stockade, speedo | 526BC3A0 for stockade |
| Mafia | primo, cavalcade3 | — |
| Dealer | primo | — |
| Cartel | sandking_4dr, kamacho | — |
| Rangers | rancher, mesa | — |
| Kingfishers | bison, bobcatxl | — |

Static VISE menu data for GTA VI 1.0.2.1 supplied the names and presets. The VISE 1.0.0 menu plugin SHA-256 was `0b196663945be302ce13a781e5d919f105905594cbacabf45a82742fc3a532c5`. All 15 string u64 values matched the VISE 1.0.0 SDK helper `vise_helpers.luau` function `model_hash64`. Four preset pairs also matched `vehicle_helpers.luau` entries in `STANDOUT_VARIANTS`. Police Granger relies on the menu data alone for its u32 preset. Never fold a preset into a model ID. Treat Stockade chassis preservation as a separate validation item before any preset work.

To repeat the SDK checks, run `node tests/check_vehicle_data.mjs <trusted-sdk-scripts/lib> [luau-web-entry]` with the two SDK helpers. No SDK files are bundled. Identifier agreement establishes neither safe model creation nor a working preset, door, driver, capacity or crew. Keep all candidates disabled until tracked creation, ownership, footprint and collision, model and preset readback, real seats, passenger entry, exit and empty cleanup are verified per model.

## Borrowed vehicles

The [previous occupied-car trial](integrated-milestone.md) recorded 0.3 m final displacement after 24.14 s with 29.5 m left. The driver was on foot 2.11 s later. The passenger had already split onto foot. No retry was observed. Those endpoints cannot distinguish continuous standstill from a turn, nudge or return. Neither Hijack case tested strict Parked Car. The cause of the failed departure remains open.

* Boarding now rejects a busy driver seat before passenger reservation, checks the existing driver and skips warp-only passenger doors. The controller rechecks a delayed takeover seat at entry. An unissued passenger reservation expires after 65 seconds or at the queued route deadline, whichever comes first. Expiry cancels the pending route before entry and requests guarded unloading.
* Dispatch records initial speed and the remaining requested temporary brake interval. An overlapping 2.5-second brake request is a hypothesis only. There is no new engine override. Route samples retain peak horizontal displacement, peak speed, invalid speed and protected sample counts, including movement during temporary protection. These are sampled maxima. Short movement between polls can be missed.
* One attempt is possible after ten seconds with at least 4.5 m remaining. A sampled speed of 0.1 m/s or more, displacement over 0.8 m, or invalid speed disqualifies a retry. Dispatch repeats the crew, identity, ground and destination checks. Stop cancels the trip. The retry preserves the original progress clock and 24-second no-progress limit. A retry log proves task dispatch only.
* Mock cases include small displacement with and without speed, out-and-back motion, temporary control, an unknown speed, a blocked destination, Stop, timeout and delayed passengers with and without a queued drive. No new authority over ambient vehicles was introduced.

## Stationary passenger feasibility

The [research note](../research/automatic-passenger-fire.md) identifies missing typed signatures and safe cancellation. [The passive prototype](../../experiments/passenger_auto.luau) tests only a claimed stationary Shuttle, confirmed driver and one Fire at will passenger with a drawn K17 against a designated hostile Security soldier on foot within 25 m. Call `Trial.arm(r, vehicle, passenger, target)` once after confirmed boarding. Poll `Trial.sample(r, trial)` during the normal field tick, discard the trial on cancellation or teardown. It takes at most one sample per 0.2 field seconds for five seconds, including the first at arm time. The data stay in memory.

[Mock checks](../../tests/passenger_auto.luau) separate sight, shooting, target match and reserve change. Unknown target handles are never followed. A candidate is a clear entity sightline with ammunition under the trial guard. It establishes no clear muzzle path or hit. Motion, changed seats, ownership or policy loss, Stop, unload and failed reads end observation. The observer issued zero task or entity writes. **Auto remains disabled.**

## Verification and next decision

The offline run of `node tests/check.mjs [luau-web-entry]` with luau-web 1.5.1 passed **290 groups** including the 281 P2B groups and nine Phase 3 groups. All eight Python combat trace tests passed. Strict VISE validation of the 24 runtime and three experimental Luau files passed with zero errors and warnings in a scratch tree. The optional SDK comparison passed for all 15 IDs and the four listed SDK presets. No live performance or behaviour was measured.

Only after live authorization and a separate integration decision, use these focused checks.

1. Confirm two stationary Shuttles, actual drivers and seats, excess infantry, Stop during entry, a changed second car, slow unload, individual Move and Field clear. Check saved control groups and team isolation.
2. Compare an eligible parked car and a distinct takeover. Measure brake overlap, displacement, speed, one possible retry, real departure and remaining distance. Verify cancellation during approach and protected states, no borrowed-car writes, post-exit Move and cleanup.
3. For the passive trial compare clear passenger side, opposite side and obstruction. Confirm visual shots leaving the cabin independently of the sampled signals, timing, driver state, frame cost and clean exit. Require a typed, cancellable passenger-only action before considering any active test.
4. Keep the published P2B branch and installed runtime unchanged. No rollback is needed for this offline work. Never reload with a live field or pending cleanup.
