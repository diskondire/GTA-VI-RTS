# Area orders · Stages A–C

See [live verification](area-live.md) for search, interruption, uneven ground and return to defence on later builds.

**Original offline candidate, 28 December 2026.** Tested [`d6eb6995328efa048e16a5a80169f3c702e28cd9`](https://github.com/diskondire/GTA-VI-RTS/commit/d6eb6995328efa048e16a5a80169f3c702e28cd9) on `develop/phase-4-scenarios`. The pre-change checkpoint is [`f8fc69a`](https://github.com/diskondire/GTA-VI-RTS/commit/f8fc69a46983861f0b43a72cbe2abc3d48642fd1). No installation, game input, VISE reload, live observation or changes to saved data. The last verified installation remains `e25def5`.

The [Stage D follow-up](area-posts.md) adds three optional controls. The results below refer to the original A–C checkpoint with manual Garrison.

## Using the candidate

Select one to five ready, armed outdoor infantry on one command team. Open **Area** beside **Edit** in Squad Info. Choose an order, click the centre on dry ground, then click a second point 10–25 m away. The dotted ring estimates radius on a level plane. The second terrain hit determines the actual horizontal radius. Right-click or Escape cancels aiming. The two-click operation retains the original selection and order references. Stale input or failure to find an initial layout leaves the previous orders in place.

* **Establish Defence** accepts all three Fire Cycle modes. Soldiers approach separate posts, watch for eligible enemies and return after contact. Use **X** or Stop to stand down. Small movement around a post is tolerated.
* **Secure Area** requires Fire at will. Members alternate moving and watching. Only observed arrival consumes a search leg. The same order changes to defence after the sweep and quiet period. Switching to restrictive fire discipline ends the aggressive sweep.
* Accepted direct orders replace the affected members' intent. Shift cannot append a leg to an indefinite area order. Changing selection after confirmation leaves the order active. Stopping one defender leaves fellow defenders in place. Interrupting a coordinated search makes it incomplete and stops the remaining searchers without overwriting the replacement. Independent squads continue.
* Free fire, Rampage, vehicle occupants, responders, interior and doorway transitions are excluded. Garrison stays explicit. The catalogue filter, team ownership, control groups, template storage and [scenario rules](phase-4-scenarios.md) remain independent.

## Implementation boundaries

[Area orders](../../scripts/lib/rts_area.luau) run on the ordinary [battle observation loop](../../scripts/lib/rts_battle.luau). The controller stores reservations and search progress for the current field only. It uses existing movement, arrival, task, ownership and roster cleanup paths. It never creates props or actors, changes streaming focus or reads scenario progress.

**A · Posts and return.** Assign nearby volunteers in a stable order around the marked centre using camera bearing and serial tie-breaking. A lone soldier prefers the centre. Check ground, collision, slope, water, occupancy, spacing and a maximum 80 m approach. Revalidate on dispatch. Keep confirmed same-side reservations apart. A blocked approach can try one spare. Sustained displacement over 3 m for one field second can initiate return. Excessive drift or exhausted recovery ends in Stop. The marker constrains the controller's decisions between sampled positions. Native paths can cross its boundary.

**B · Search and handoff.** After ingress, alternate two sets of movers through near and far checkpoints. A visible eligible contact interrupts a leg without consuming it. Require fresh observations, completion of assigned checkpoints, a watch pass and five quiet field seconds. Ingress is limited to 90 seconds and the sweep and watch share a 45-second deadline. A visible distant hostile can delay completion without extending gun range. Deferred Police/SWAT conflicts also delay the all-clear. Stale reads interrupt quiet time. Blockage, cancellation or timeout cannot award success.

Both shooter and target must be within the horizontal circle and ±3 m of its elevation. The existing contact shortlist, live identity checks, diplomacy, visibility and individual Return fire evidence still apply. A soldier outside the marker does not initiate area combat during ingress. A completed search describes observed contacts only. A hidden hostile still contested Capture Area in the independent scoring fixture.

**C · Cover and casualties.** After settling, opportunistically compare the current post and spare for up to eight field seconds. The [terrain picker](../../scripts/lib/rts_terrain.luau) owns the single outstanding shape test. A new user click supersedes background work. Each candidate uses a low ray and two higher sightlines. A low nearby obstruction with a clear outward or angled upper lane can favour the alternate. Uncertain or entity-bound hits provide no positive cover evidence. Revalidate before movement. This heuristic can misclassify glass, foliage or penetrable surfaces. It gives no ballistic guarantee and does not force a cover animation.

A confirmed casualty widens sector assignments and allows one idle survivor to shift toward a large gap after a quiet cooldown. Unfinished search legs can pass to another member once. Temporary injury retains the reservation. Reset discards reservations, late probe authority and progress. No native heading, guard-task, automatic building-entry or fortification implementation is included.

## Reproducible offline results

Two complete executions of `node tests/check.mjs [luau-web-entry]` with luau-web 1.5.1 produced identical output. **315 groups passed** in each run, including the 294 existing groups, 19 [area controller groups](../../tests/area_orders.luau) and two [Carbon interaction groups](../../tests/editor.luau). Tests supplied actor positions, line of sight, ground, weapon and obstruction observations. Patrol and combat tasks alone cannot prove actual movement or shooting.

* Sweep timing covered one to five soldiers at 10, 30 and 60 Hz. Other cases covered ownership refusal, mixed selections, changed orders, movement drift, alternate posts, combat interruption, hidden contacts, truce, matched retaliation, stale snapshots, scenario independence, delayed callbacks and cleanup.
* The popup used **293** HUD pieces and the preview **311** in a dense 40v40 fixture. The overall peak was **316/360**. Native rendering and readability still need inspection.
* All eight Python trace reader tests passed with `python -B -m unittest discover -s tests -p 'test_combat_trace.py'`. Strict VISE 1.0.0 validation passed in a scratch tree on 25 runtime and three experimental Luau files with zero errors and warnings. The older 0.9.10 validator lacked four pre-existing tracked creation names. No runtime checks were removed to accommodate it.

### Matched 40v40 workload

Eight five-member Blue squads faced 40 opponents. The Hold control replayed the same per-soldier post coordinates. The harness separated initial setup from 600 ticks at 60 Hz. Counts measure mocked actor bridge calls and writes. They exclude native AI, rendering, frame time and asynchronous ray cost.

| Order | Total setup calls | Highest calls per order | Mean calls/tick | Peak calls/tick | Writes over 600 ticks |
| --- | ---: | ---: | ---: | ---: | ---: |
| Hold | 520 | 65 | 51.57 | 240 | 520 |
| Establish Defence | 1,564 | 197 | 66.89 | 282 | 520 |

Area defence cost about **30% more actor calls per tick** and about three times the initial setup work. Continued sight checks run at contact cadence. Order and diplomacy checks still run on each actor observation. The quiet eight-squad test scheduled 240 synthetic probe starts over 300 ticks, served all squads in the first eight starts and added no task writes. These measurements leave a possible frame-time spike on large deployments open for live testing.

## Original native acceptance checklist

Only after authorization, verify the actual installed files, rollback and Field clear. Preserve the separate P2B acceptance plan. Use the [research acceptance matrix](../research/automatic-area-defence.md) with matched Hold controls. Prioritize observed arrivals and post return, exposure during ingress, interruption and Stop, urban obstructions, actual shots and cover use, casualty shifts, HUD scaling and frame-time percentiles during simultaneous orders. Confirm cleanup, camera recovery and released focus. Keep traces private and never reload during an encounter or pending cleanup. Stage D live acceptance still requires separate approval.
