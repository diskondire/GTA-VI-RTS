# P2B orders and offline results

28 December 2026 · `develop/experiment-03`

[Focused live checks on `d0af7ad` and follow-up crossings](area-live.md) supplement the original offline report. The late-contact failure reproduced on the isolated Phase 4 branch. The incident and a successful P2B engagement are distinct results. See the [follow-up comparisons](attack-move-live.md) for the timing change, detector and remaining failure on that branch.

**Original offline checkpoint.** The P2B runtime tree is `c99695ae6f78f1c17f6551d263651af3cc04058c`. It includes [combat recovery and private telemetry](combat-telemetry.md) from `3877027`. Later experiments leave that runtime tree unchanged. Reference `e25def5` has both buttons disabled. This original checkpoint included no live trial.

## Fire Cycle

Choose ready, owned infantry from one command team. The button shows the current stance. Each click advances to the next row, then wraps to the first. An amber **Mixed** selection returns everyone to Fire at will. Existing members already in that mode keep their active tasks.

| Button | RTS rule |
| --- | --- |
| Red **Fire** | Fire at will. Existing diplomacy, engagement policy, order, weapon and Police/SWAT checks still apply. |
| Green **Hold fire** | Interrupt the current combat task. Suppress automatic, manual, street and responder targeting by the selected soldiers. Ordinary movement and attacking routes continue. |
| Amber **Return fire** | Allow a visible hostile shooter individually after observing a shot and matching their native target to the assigned defender. Use stationary combat posture. A new confirmation renews permission for five field-clock seconds. |

Return fire checks the tracked attacker and recipient, their identities, groups and encounter. The shot must come through the ordinary combat loop. A command, health loss, ammunition decrease, nearby shot or unknown native target cannot grant permission. A continuing burst gets at most one full reconfirmation per second. Skipped reads never extend the deadline. The trace recorder has no authority over combat.

Return fire can miss short bursts, shots outside the current assignment or unavailable native target reads. Stopping, changing stance, changing diplomacy or ending the encounter invalidates earlier evidence. Both restrictive modes reject direct Attack. Hold Position remains a separate order. Fire Cycle leaves team relationships, saved templates and control groups intact. It has no persistent storage and does not arm vehicle occupants.

## Seek & Destroy

Select ready, outdoor, on-foot infantry in Fire at will, outside Rampage. Click **Seek**, then left-click clear ground. Right-click cancels aiming. These are initial offline tuning values.

* Each formation slot must be within 80 m. The route visits that slot, sweeps 8 m to each side relative to camera bearing and returns to the slot. It checks generated legs for ground, collision, water, slope and nearby vehicles before dispatch.
* Visible hostiles inside 32 m of the slot and visible ambushes within 12 m of the soldier can interrupt the route. Normal weapon ranges, elevation, ownership, diplomacy and conflict checks still apply. Hidden contacts cannot trigger a blind pursuit. The ordinary combat recovery protects observed firing and reload activity.
* The order ends at Stop after completion, a navigation failure, leaving the 16 m corridor or reaching 45 field-clock seconds. A blocked leg retains the existing bounded sidestep and resume. The limits apply on staggered script observations. They cannot physically constrain the engine between reads.
* Seek replaces a route. Appending to its generated route is refused. Stop, a new accepted order or cleanup cancels it. Changing away from Fire at will during a sweep stops that soldier. No air, naval, mounted or ambient search is enabled.

## Offline verification

[Actual Luau callbacks](../../tests/check.mjs) ran under luau-web 1.5.1. Mocks supplied position, visibility, weapon state, shots, targets and seat transitions independently. The tests never treat issuing a task as proof of movement, firing or damage.

| Local checkpoint | Result |
| --- | --- |
| `3877027` prior combat candidate | 263 Luau groups, seven Python tests, 23 strict runtime scripts |
| `c99695a` P2B | 281 Luau groups, eight Python tests, 24 strict runtime scripts |

A clean Git export of `c99695a` reproduced the suite results and passed the approved HTML digest, 1,507 cell bounds, two atlas and 425 overlay pixel checks. The 414 pre-existing overlay files are byte-identical. No native validation errors or warnings. The HUD peak was **316 of 360** pieces. Four viewport fixtures covered command geometry from 1024 × 768 through 3440 × 1440. The dense editor fixture exercised the new controls with nine shortcuts.

### Ten-second 40v40 comparisons

| Scenario | Trace off, calls/tick | Trace on, calls/tick | Observed controller result |
| --- | ---: | ---: | --- |
| Mixed firing and idle | 46.19 | — | Nine task changes, same as `3877027` |
| Close contact | 50.02 | 60.35 | 88 combat tasks in both runs, same as `3877027` |
| Paired Return fire | 57.87 | 68.20 | 40 matching responses in each run. All 40 let go after the supplied firing stopped. |

These are mocked actor bridge calls, not frame time. Traced paired runs took 200 samples each. Trace on and off preserved gameplay writes. The first defensive implementation averaged 76.86 calls per tick without tracing and 87.20 with tracing. Bounding reconfirmations reduced both means. The peak remained 366 calls in the defensive fixture, which needs actual frame-time measurement. No equivalent Return fire baseline exists on the installed runtime.

[Fire and search cases](../../tests/tactics.luau) include false and missing targets, law conflict, one-way Free fire, mixed modes, stale identities, arrival, orientation, cancellation, a blocked detour, unstreamed ground, drift and expiry. [Firefight regressions](../../tests/firefights.luau) retain the opposing Attack Move crossing at 10, 30 and 60 Hz. The recorder excludes deliberate silence from its six existing incident checks. A mock crossing cannot reconstruct the owner's incident.

## Original live checklist

After separate authorization and confirmed cleanup, compare the installed reference with the candidate on the same scene. Observe actual shot flags and ammunition use, the chosen shooter, target readback, contact distance, sweep movement, stopping and frame time. Include an unrelated shooter, cover, a mixed group, queued orders, a new command during combat, boarding and unloading. Verify no native autonomous firing defeats Hold fire. Confirm Field clear, camera restoration, focus release and RTS off. Keep raw logs and imagery private. The [handoff](../../HANDOFF.md) records current field results and rollback.
