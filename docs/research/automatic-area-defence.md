# Automatic area defence and securing

**Research baseline · 28 December 2026**

**Subsequent decision.** The owner authorized Stages A–C offline. See the [implementation and test record](../testing/area-orders.md) for current behaviour, measured costs and remaining limitations. This document retains the original design considerations. The owner subsequently authorized Stage D offline. The [Stage D record](../testing/area-posts.md) documents the typed heading setter, optional stationary movement, automatic Garrison gates and current limitations. Live verification remains on hold.

Reviewed [Phase 4 at 4851b61](https://github.com/diskondire/GTA-VI-RTS/tree/4851b61d9dc7600fafc05f7c246515b98950af50), based on P2B `d0af7ad`. No implementation, installed changes or live trials. All new thresholds below are proposed experiment settings.

**Recommendation.** Test outdoor **Establish Defence** first. Assign each soldier a checked post and a sector, defend against visible eligible contacts and return to the same post when safe. Add **Secure Area** as a finite search that hands surviving members to that same defence order. Give players a useful command even where there is no cover. Keep automatic building entry, deliberate facing and native guard tasks behind separate evidence gates.

The [Zeus field manual](https://community.bistudio.com/wiki/Arma_3_Field_Manual_-_Zeus) is an interaction reference for selecting troops and issuing map orders. The behaviours below are proposals for GTA-RTS.

## What is feasible

| Capability | Assessment | Limit |
| --- | --- | --- |
| Enter, spread out, hold and return | Strong candidate using existing movement and combat paths | Hold alone records no home position. Arrival and return require fresh observations. |
| Divide frontage and respond to casualties | Feasible in the script with stable reservations | An assigned sector does not make a ped look or aim that way. |
| Address approach routes | Bias sectors toward visible gaps, roads and verified thresholds, with radial sectors for the rest | A road heading is not evidence of an enemy route. Do not use unseen opponents to choose positions. |
| Use existing cover | Plausible as a ranking heuristic | A blocked ray may be glass, foliage or a wall with no firing lane. Native cover state is unreliable on this build. |
| Search and settle | Feasible for a bounded outdoor sweep | A quiet search cannot certify that all enemies or rooms have been found. |
| Garrison | Conditional on a verified entrance, confirmed interior and safe exit | No general building enumeration, room clearing, floor selection or guaranteed window fire. |

**Separate authority.** The [Phase 4 objective observer](../../experiments/area_objective.luau#L41) scores presence independently of squad orders. It can count a hostile hidden from the squad. It excludes indoor troops and uses a 3 m elevation band. The tactical controller must never read its hostile count, progress or outcome to locate enemies or declare search success. A squad can finish searching while Capture remains contested. Sending everyone indoors can lose outdoor quorum. Keep orders usable without a scenario. Share circle geometry and validation utilities only. No objective-triggered orders, reinforcement enrolment, victory writes, draft schema changes or tactical state in saved squads.

## Evidence and native limits

The [VISE modding guide](https://github.com/letilav0/VISE/blob/main/docs/modding-guide.md) describes the bridge. Build-specific evidence here comes from the VISE Developer SDK 1.0.0 archive for GTA VI 1.0.2.1. The native profile matched the Runner Bundle 0.9.10 profile line for line. The table uses those archives, without reading live game state.

**Already called by RTS.** These call paths establish integration precedent. Each new use still needs gameplay evidence.

| Function | Existing evidence | Reuse boundary |
| --- | --- | --- |
| Ground and navigation | [Infantry](../../scripts/lib/rts_infantry.luau#L120) checks ground normal, water, collision and `PATH::GET_SAFE_COORD_FOR_PED`. [Walking](../../scripts/lib/rts_infantry.luau#L357) uses `TASK::TASK_FOLLOW_NAV_MESH_TO_COORD` with the existing task buffer. | Destination can fall back to ground. A valid surface gives no connected path guarantee. Retain the no-warp timeout, [route result and actual displacement checks](../../scripts/lib/rts_battle.luau#L707). |
| Watch and engage | [Hold and Stop](../../scripts/lib/rts_battle.luau#L145), `TASK::TASK_STAND_STILL`, `PED::SET_PED_COMBAT_MOVEMENT`, `TASK::TASK_COMBAT_PED` and [visible contact ranking](../../scripts/lib/rts_battle.luau#L791) | Hold allows stationary combat. Stop suppresses autonomous dispatch. Calling [Infantry.hold](../../scripts/lib/rts_infantry.luau#L257) clears tasks immediately, so never repeat it to maintain facing. |
| Sight and orientation | `ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY`, [forward-vector telemetry](../../scripts/lib/rts_telemetry.luau#L103), `ENTITY::GET_ENTITY_HEADING` and [asynchronous terrain rays](../../scripts/lib/rts_terrain.luau#L124) | Heading reads are radians per SDK `include/vise_game.hpp` lines 532–539. Body direction, muzzle direction and hits are different observations. A terrain ray is not a tested cover classifier. |
| Garrison | [Entry checks](../../scripts/lib/rts_entry.luau#L451) use `INTERIOR::GET_INTERIOR_FROM_ENTITY`, `GET_ROOM_KEY_FROM_ENTITY`, door identity, crossing depth and alignment. [Historical tests](../testing/earlier-experiments.md#L39) recorded five gas-station entries and exits. | Other doors timed out or vanished with streaming. The historical result covers a particular entrance. Automatic selection of defensible interiors is untested. |

**Other candidates.** In the next table, paired numbers give lines in `profiles/natives.1.0.2.1.json` and `include/vise_natives.hpp`. A matching name and hash alone establish neither a safe call nor behaviour.

| Native or family | Evidence and decision |
| --- | --- |
| `PATH::_FIND_CLOSEST_NAVMESH_POINT` (16129/3349), `IS_NAVMESH_LOADED_IN_AREA` (16044/3332) | SDK `vise_game.hpp` lines 4951–4969 provide typed C++ wrappers. Optional later prefilters. Verify Luau results against reachable, disconnected and unloaded ground. |
| `PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING` (15974/3318) | Possible road hint only. Keep radial fallback. No dependency on guessed parameters or new path requests. |
| `TASK::TASK_ACHIEVE_HEADING` (27287/5620), `TASK_TURN_PED_TO_FACE_COORD` (27767/5716) | Candidates for a single idle turn. Confirm argument units, duration, interplay with standing and cancellation before use. Do not force transforms every tick. |
| `PED::SET_PED_SPHERE_DEFENSIVE_AREA` (17639/3654), `SET_PED_DEFENSIVE_AREA_DIRECTION` (17464/3619), `IS_PED_DEFENSIVE_AREA_ACTIVE` (16844/3495), `REMOVE_PED_DEFENSIVE_AREA` (17184/3563) | Unknown effects on pursuit, fire policy and persistent state. Require verified readback and restoration before any setter trial. |
| `TASK::TASK_GUARD_ASSIGNED_DEFENSIVE_AREA` (27557/5674), `TASK_GUARD_CURRENT_POSITION` (27562/5675) | No established control over target choice, interruption or territory. Prefer the existing RTS combat loop. |
| `TASK::GET_SCRIPTED_COVER_POINT_COORDS` (27052/5573), `AICOVERPOINT::TASK_ENTER_COVER` (9/19) | No verified ambient cover finder here. The latter needs a structured input whose fields remain unverified. Do not manufacture cover points. |

**Two misleading cover signals.** The Runner Bundle audit `tools/ragetools-pr-patches.json` identifies `PED::IS_PED_AIMING_FROM_COVER` (line 7414) and `PED::IS_PED_GOING_INTO_COVER` (7456) as constant-zero stubs. Neither can support acceptance. The same audit reports a 128-byte structure for `TASK_ENTER_COVER` (1305) and ignored argument slots in the two direct-cover tasks (8582 and 9093). Do not guess call layouts. No barricades, spawned props, scripted cover creation, navmesh edits or changes to doors, collision or streaming focus are proposed.

## Proposed command architecture

### One order per soldier

1. **Aim and validate.** Require automatic field control and ready, owned infantry. Use the existing point-order input, [selection snapshots](../../scripts/lib/rts_orders.luau#L15) and terrain resolver. Capture the exact field, active command team, selection, identities, rides, groups and current order references. Reject the whole initial request on stale input, mixed ownership, cleanup, staging, equipment changes, boarding, doorway transitions, responders, indoor units or missing live ownership. A failed proposal leaves previous orders intact.
2. **Plan once.** Store an immutable centre, radius, elevation band, orientation and command ID on a field-local plan. Keep reservations per soldier, with a post, sector, search cursor, phase, deadline and retry count bound to the exact order. No edits to physical squads, control groups, faction filters or diplomacy. Recheck membership, group, [live identity](../../scripts/lib/rts_infantry.luau#L174), order and generation immediately before each write.
3. **Use one dispatcher.** Add area intent to the existing [order lifecycle](../../scripts/lib/rts_orders.luau#L64) only if approved. Keep the plan across [movement](../../scripts/lib/rts_infantry.luau#L372) and [combat](../../scripts/lib/rts_infantry.luau#L441), which clear temporary state. Handle area arrival before ordinary route completion clears the order. Exclude area members from the [global pursuit fallback](../../scripts/lib/rts_battle.luau#L1262), street pursuit and mobile combat recovery. No second task loop.
4. **Replace safely.** Right-click or Escape during aim cancels the proposal. After dispatch, changing selection alone leaves orders running. Stop revokes the selected members' reservations, pending probes and combat intent. An accepted replacement invalidates prior work for those members only. Refuse Shift-append into an indefinite area order with a clear reason. Preserve existing Shift queues everywhere else. Never resume a replaced command after a late callback.
5. **Release.** Invalidate on field change, reset, loss of ownership or incompatible transition. Discard late results by command and member identity. Defer to the existing entry, vehicle and cleanup owners during transitions. Never send a final Stop to an unverified actor. On confirmed failure with a still-owned eligible soldier, end in local Stop and show the reason. Drain outstanding reads and retain the roster cleanup ledger.

### Establish Defence

* **Approach → occupy → watch.** Start with 1–5 soldiers and a 10–25 m radius. Use [formation spacing and bearing](../../scripts/lib/rts_battle.luau#L420) for the approach. Divide the circle into sectors. Seed one candidate per member at about 60% of the radius, plus an inward and a lateral alternative. A lone soldier can use the centre. Match nearby soldiers to posts with stable serial tie-breaks. Keep a shared same-team reservation list for overlapping squads. Never use another team's reservations as intelligence.
* **Validate before ranking.** Apply the existing [generated-leg checks](../../scripts/lib/rts_battle.luau#L561) including ground, slope, water, loaded collision, nav adjustment, vehicles and final bounds. Recheck spacing against actual nearby pedestrians and reservations, allowing for the moving soldier itself. Reject different floors, roofs, thresholds and traffic obstructions. Do not clamp a bad point through a wall. Refuse an incomplete initial layout. If a post fails later, try one validated spare, then report partial coverage.
* **Use existing obstacles cautiously.** Prefer separation, short walks, sector coverage and clear outward lanes. In a later trial use bounded low and eye-height rays toward a sector plus a side peek. Low obstruction with an open upper or side lane can rank above open ground. Reject a blind recess, transient vehicle, ambiguous hit or missing result as cover evidence. Use checked open posts when probes are unavailable. Score actual protection separately from clear fire. Do not infer ballistic protection from geometry.
* **Face and watch.** Assign different outward bearings, favouring distinct open approaches where verified. Treat facing as advisory until an idle-turn trial survives Hold and contact. Never turn during a shot, reload, fall or crossing. Verify actual forward vectors after settling. Without a proven turn, report post occupancy only.
* **Interrupt and return.** Keep the post reserved during contact. Revalidate hostility, sight, range, height and bounds on acquisition, retention, retarget and recovery. Break invalid contact promptly. Never let a grace period authorize firing. After combat, allow active animation to settle and recheck the original post. Use arrival evidence from Battle.progress. Start a return only after sustained drift beyond a wider tolerance, for example 3 m for one second. Bound retries and travel time. Avoid repeated walking and standing at the boundary.
* **Redistribute sparingly.** On confirmed loss release that member's slot. Temporary incapacitation or stale observations do not confirm death. After a quiet cooldown widen adjacent sectors first, then move at most one idle survivor to fill the largest gap. Preserve other posts and never recruit replacements automatically.

### Secure Area

Use **approach → sweep → observe → defend**. Borrow [Seek's checked legs](../../scripts/lib/rts_tactics.luau#L87), Patrol's arrival and dwell pattern, and [Attack Move interruption](../../scripts/lib/rts_battle.luau#L1199). Calling Seek directly would replace the order, run a fixed flank pattern and finish at Stop. Its 32 m contact circle and 12 m ambush exception can exceed a smaller marker.

Divide reachable arcs among members. Send alternating pairs through short, offset near and far checkpoints while adjacent members watch. A lone member uses sequential legs. Advance from observed arrival, with a bounded wait for a delayed partner. Resume the same unvisited leg after contact. Reassign an unfinished sector once after confirmed loss. Keep generated destinations and detours inside the circle after ingress. Limit ingress to a checked corridor. Reject overlong approaches. A native path can still leave the circle between observations.

A proposed success rule requires every required sector visited, fresh observations of all remaining members, a completed observation pass across all assigned sectors and five quiet field seconds without a visible hostile. Any new sighting restarts quiet time. A refused hostile contact still blocks an all-clear. Missing observations, blocked legs and expired search time yield **Search incomplete**, never success. Try a 45-second sweep budget after ingress. Never reset that deadline on a detour or contact. On expiry, stop eligible members locally and report unfinished sectors. On success, retain the same command and switch to assigned posts. Display **Sweep complete · Defending**. Hidden enemies may remain. Subsequent contacts trigger defence without restarting the whole sweep.

### Engagement policy and buildings

Apply area bounds **in addition to** [Fire Cycle](../testing/p2b-orders.md), declared hostility, live ownership, valid team groups, weapon range, elevation, line of sight and the [Police/SWAT conflict guard](../../scripts/lib/rts_battle.luau#L313). Require both shooter and target inside the marked radius and an initial ±3 m outdoor band before automatic engagement. During ingress a soldier outside the radius continues moving without initiating a pursuit. This conservative rule needs an exposed-approach trial. Filter before ranking. Recheck before task dispatch. Suppress mobile approaches outside the area even if a target is close to the soldier. The engine can act independently between observations.

* Defence accepts Fire at will, Hold fire and Return fire. Hold fire suppresses RTS attacks. Return fire still requires an observed shot matched to this soldier and the current five-second permission. [T.allowed](../../scripts/lib/rts_tactics.luau#L72) handles discipline before Seek, so enforce the area filter on both branches. Cancel stale permission on policy, team, diplomacy or encounter changes.
* Secure requires Fire at will. A restrictive change during search ends the aggressive order in Stop, following Seek. Never silently change stance. Exclude Rampage and the separate [free-fire diplomacy override](../../scripts/lib/rts_factions.luau#L54) from the initial pilot. No targeting ambient people, responders or riders.
* Keep Garrison explicit initially. [Entry.order](../../scripts/lib/rts_entry.luau#L346) replaces the soldier's order and deferred scans depend on selection. Later, an opt-in building policy could reserve a verified in-zone entrance and an outdoor fallback, then hand one member to Entry with an exact continuation token. Check locks, room, floor, capacity, exit and visible lane. Preserve one narrow retry and the original deadline. A changed door or refusal leaves soldiers outside when safe. A confirmed occupant uses normal Garrison combat and verified Exit before any outdoor move. Never order through an uncertain crossing or infer a clear room from entry.

## Multiple squads and terrain

Open fields may offer no protection. Prioritize separation and overlapping observation. In cities, use short legs, check both sides of obstructions, and reject collision gaps, elevated roads and wrong-level snaps. Restrict interiors to the established crossing path. Do not promise automatic stairs, windows or building clearance.

[Battle.tick](../../scripts/lib/rts_battle.luau#L1304) budgets up to six routine actor refreshes per tick, with exceptions for missing positions. [Contact](../../scripts/lib/rts_battle.luau#L791) ranks cached candidates and checks sight on at most three. Reuse those reads. Do not scan every enemy for every proposed post. The [P2B 40v40 fixture](../testing/p2b-orders.md#L41) averaged 57.87 mocked calls/tick in paired Return fire with tracing off and peaked at 366 calls. No new timing was measured.

For eight five-person squads, three candidates each give 120 locations. Three rays per location would mean 360 probes. Even at 60 starts per second the lower bound is six seconds before result latency. Use geometry and spacing first. Test cover on finalists only, incrementally, with one global pending probe and user clicks taking priority. Do not overwrite the terrain picker or block recovery. Cache only briefly, invalidate on movement or streaming changes, stagger squads fairly and drop optional probes first under load. Include validation calls, not just rays, in the measured budget.

## Carbon Compact Orders

Keep the [4 × 3 dock](../../scripts/lib/rts_hud.luau#L744), existing artwork, colours and normal Hold and Seek clicks. Consider one contextual **Area** text action in the existing Squad Info action row opening a compact popup. Show **Establish Defence** in green and **Secure Area** in red with disabled reasons. Keep both out of Modules. Require layout review before allocating space.

Choose a command, left-click the centre, then preview radius from cursor distance and left-click again to confirm. Show metres, one sparse ring, a centre marker and a short status in the existing notice area. Use the same hit map and input capture as other point orders. No wheel override, extra hotkey, permanent per-unit cones or new control-group semantics. Suppress optional ticks before the 360-piece limit. The historical [316-piece peak](../testing/p2b-orders.md#L39) does not reserve 44 pieces in every scene.

## Decision gates

Stages 1–3 correspond to A–C. No live step is authorized by this note.

1. **Outdoor defence prototype.** Start offline with deterministic slots, ownership checks, post return, Stop and replacement. Compare against ordinary Move plus Hold before adding cover or deliberate turns.
2. **Bounded securing.** Add sector visits, interruption, incomplete outcomes and defence handoff. Test quiet, blocked and hidden-contact fixtures independently of scenario scoring.
3. **Resilience and scale.** Add casualty reassignment, overlapping friendly squads, optional geometry ranking and measured budgets. Keep a no-probe fallback.
4. **Optional native pilots.** Isolate facing, Garrison continuations and any native guard experiment from each other. Require typed inputs, observed benefit, cancellation and restoration. Retain ordinary orders if any pilot fails.

### Required native acceptance after separate authorization

Record exact revisions and matched scenes against the same runtime with the feature off. Confirm rollback, idle field and safe cleanup before any installation. Repeat positive and negative cases. Keep raw traces and captures private.

| Trial | Required evidence |
| --- | --- |
| Open field, one and five soldiers | Compare Move plus Hold with defence. Record assigned and observed coordinates, arrival time, separation, drift and post return after contact. Verify that maintaining a post causes no repeated task resets. |
| Facing and protection | Compare a clear field, solid corner, low wall, opaque recess, glass and moving vehicle. Measure forward-vector error and duration after settling. Confirm shots, matching targets, ammo use and exposure separately. Record damage over repeated matched trials before claiming protection. |
| Search and interruption | Test an empty circle, partially blocked sector, hidden opponent, late reinforcement, boundary crossing and casualty during a leg. Confirm observed visits, resumed cursor, quiet timer reset, incomplete timeout and a single defence handoff. No hidden-target pursuit. |
| Policy and ownership | Try all three stances, unrelated fire, matched retaliation and expiry, truce mid-burst, allied teams, Police/SWAT conflict and changed identities. No unauthorized task, cross-team reservation or stale target. Distinguish spontaneous engine fire from script orders. |
| Urban and interior | Compare street, bridge, steep slope, water, missing collision, verified shop, locked entrance and disappearing prop. Check room and exit readbacks. Demonstrate an indoor defender does not count toward outdoor quorum. |
| Cancellation and recovery | Cancel during aim, probe, ingress, contact, return and doorway handoff. Replace a subset with Move, Patrol, Stop or boarding. Verify no stale writes, no resumed superseded route and no loss of unrelated orders, groups or templates. |
| Scaling and cleanup | Match camera and traffic for one squad, four squads, then 40v40 with simultaneous commands and casualties. Compare median, p95 and p99 frame time, task churn, input latency, probes, stale reads, reservation leaks and HUD peak at compact and ultrawide sizes. Require responsive orders, no starvation and ≤360 pieces. Agree a frame-time tolerance before testing. Confirm Field clear, RTS off, camera restored and focus released. Never reload during an encounter or pending cleanup. |

The scenario experiment and published P2B remain independent. The Stage D offline pilots cover a conditional entrance, deliberate facing and stationary combat movement. Dedicated native guard and cover tasks remain deferred.
