# Phase 4 · Offline scenarios

**Branch** `develop/phase-4-scenarios` starts at the published P2B checkpoint `d0af7ad304f4d30f184da348c48f9fcae5e0c2c1`. These [experimental modules](../../experiments/) are loaded solely by [the offline harness](../../tests/check.mjs). The scenario experiments at `4851b61` do not change runtime scripts, Carbon controls or saved squads. No scenario menu, game-side storage access or native trial is active. See the [field record](area-live.md) for the separate player-order tests.

## Separate tactical commands

[Establish Defence and Secure Area](area-orders.md) were tested separately in game on this branch. The [Stage D options](area-posts.md) remain part of player orders only. This prototype issues neither command. Capture Area and Defend Area continue scoring independently of a squad's observations. A completed sweep could still leave an unseen hostile in the circle, and indoor Garrison members do not count toward the outdoor quorum. Keep these commands outside the scenario file, triggers and result calculation.

## Working rules

1. [Scenario.start](../../experiments/scenario.luau) accepts a staged field with automatic controls, an idle roster, matching team count and no other active scenario or placement. The definition is validated and copied. Observe after the existing roster and battle steps, on the same simulation clock and field.
2. All objectives run concurrently for one command team. Victory requires all to complete. A loss or timeout ends the scenario immediately. Completion, loss, cancellation and reset take priority over additional reinforcement requests. The result is separate from the normal battle winner.
3. [Capture Area and Defend Area](../../experiments/area_objective.luau) count eligible tracked infantry within the horizontal radius and 3 m of the marked elevation. Team diplomacy decides who contests. Allies and neutrals earn no points. Mounted, incapacitated, indoor and responder units are excluded. The optional `required` quorum defaults to one and can be 1–40. Below quorum a friendly presence can contest but cannot score.
4. Capture requires continuous uncontested control. Defend accumulates uncontested time and loses after three consecutive seconds of sole hostile control. An observation gap over one second, a stale position, an invalid order binding, duplicate identity, staging or an unknown roster snapshot earns no time and breaks continuous control. This uses cached battle observations. A live pilot still needs to measure their freshness.
5. An optional wave fires once on elapsed seconds, objective progress in seconds, contested occupancy, sole hostile occupancy or a prerequisite objective's completion. The condition latches while an existing placement finishes. Waves run one at a time, in definition order among those queued. If an objective ends the scenario, a simultaneous wave cannot start.

## Deployment and cleanup

A deployment circle specifies the receiving team independently of the objective owner and appearance. Each wave contains one to five infantry with named roles and weapons. The prototype rejects a wave that would exceed 40 roster members per team or 80 overall, including existing casualty records. These are conservative prototype limits.

The runner uses the existing formation offsets, [group placement and tracked requests](../../scripts/lib/rts_roster.luau), [battle dispatch](../../scripts/lib/rts_battle.luau) and roster cleanup. It reserves 1.5 m inside each zone for navigation adjustment and checks horizontal and vertical bounds on every candidate. Missing collision, unsuitable ground, water and occupancy can produce a partial or blocked wave. Each slot gets at most seven proposals. Ready counts use the exact surviving slots. They do not certify full equipment readback, visibility or movement. Existing orders and selections stay in force. Reinforcements receive normal team AI, with no forced rally order.

Call `Scenario.cancel` before teardown. Continue the existing roster tick until all tracked results settle. The controller releases only its own placement. Cancellation prevents additional dispatch and allows the existing roster to drain pending results. Already completed members remain in the field until normal reset. A changed session, clock reversal, competing layout or roster reset cancels the run. Never reload while any creation or cleanup remains pending.

## Version 1 scenario save format

[The codec](../../experiments/scenario_file.luau) handles one JSON-compatible draft under `scenarioDraft` through an injected test API. A scenario includes one to eight objectives and optionally up to eight zones and eight waves. References are one-based. Lengths are metres, yaw is radians and timers use field-clock seconds. The example activates two Security reinforcements for Blue after five seconds of progress.

```json
{
  "version": 1,
  "name": "West checkpoint",
  "sides": 2,
  "objectives": [
    {"side": 1, "mode": "Capture", "center": {"x": 0, "y": 20, "z": 5}, "radius": 6, "goal": 12, "limit": 30, "required": 1}
  ],
  "zones": [
    {"side": 1, "center": {"x": 27, "y": 27, "z": 5}, "radius": 10, "yaw": 0}
  ],
  "waves": [
    {"zone": 1, "objective": 1, "trigger": "progress", "seconds": 5, "count": 2, "role": "Security", "gun": "K17"}
  ]
}
```

These are synthetic positions. The draft excludes entities, handles, objectives in progress, runtime state, teams' existing deployments and diplomacy overrides. Unknown versions, fields, types, nonfinite coordinates, sparse lists, missing equipment and invalid references are rejected. Opening keeps an independent snapshot. Saving compares that snapshot with the current record and verifies immediate readback. A conflict, rejected write or failed readback locks further writes until reopening. The mocked API verifies object round trips only. Actual JSON serialization, migration, disk durability and restart recovery require separate validation.

## Verification

Run `node tests/check.mjs` from this branch with luau-web 1.5.1 or pass its existing module entry path. **294 groups passed at the original scenario checkpoint**, including the 281 P2B groups and 13 scenario groups. [Area checks](../../tests/area_objective.luau) cover all four teams, exact deadlines at 10, 30 and 60 Hz, control changes, timeout and loss. [Integration checks](../../tests/scenario.luau) cover persistence guards, all five trigger types, concurrent objectives, unsafe placement, partial waves, capacity, stale input, simultaneous victory and late tracked-result cleanup. Strict VISE validation passed on 24 runtime and three experimental Luau files with zero errors and warnings. All eight Python combat trace tests passed. All observations were synthetic.

**Pending native work after explicit authorization** includes wiring one controller into the editor lifecycle, verifying real staging and placement ownership, testing actual position freshness, checking streamed and obstructed zones, verifying team and equipment readbacks, measuring frame time, and confirming scenario cancellation, normal Field clear and storage recovery across a restart. No installed testing or P2B live verification is authorized by this branch.
