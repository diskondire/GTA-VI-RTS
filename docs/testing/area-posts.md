# Stage D · Optional defensive posts

[Live verification and open limitations](area-live.md) cover the later runtime checks. The following offline results describe the original candidate.

**Offline checkpoint.** Tested [`38d2068ee6023761de67fc859a7ad1fc48ca3e79`](https://github.com/diskondire/GTA-VI-RTS/commit/38d2068ee6023761de67fc859a7ad1fc48ca3e79) on `develop/phase-4-scenarios`. The comparison and rollback point is [`630d494`](https://github.com/diskondire/GTA-VI-RTS/commit/630d4944db5c9cacc5a2dc38a56ad71726bb0383), containing the [A–C implementation](area-orders.md). No game access, installation, VISE reload, live telemetry or changes to RydeME, saved squads, settings or mods. The installation at that checkpoint was `e25def5`.

## Controls and limits

Open **Squad Info → Area** with one to five eligible soldiers on one team. Enable individual options before choosing Establish Defence or Secure Area. All three start off each time. Secure applies them only after its sweep and quiet handoff. This is a player order. It cannot score a [scenario](phase-4-scenarios.md), change diplomacy or save options to a template.

| Option | What the candidate does | Evidence still needed |
| --- | --- | --- |
| Face Outward | At a quiet outdoor post, sample the forward vector after 0.7 s. If error exceeds 15°, request the sector heading once. Sample again at least 0.4 s later, discarding late or unsafe observations. | Turning may snap, be ignored or be undone by animation. Body facing says nothing about weapon aim or shots. |
| Fixed Post | Request stationary combat movement at a settled outdoor post and check the movement setting. Ordinary walking or mobile combat restores the existing mobile mode. A verified return allows the stationary setting again. | Compare actual drift, target engagement and restoration with ordinary Hold. No forced location or continuous task clearing. |
| Auto Garrison | With at least two soldiers, try one member at one physical entrance. The remaining soldiers stay outdoors. Select the occupant alone and use normal Garrison at the same door to exit. | An open ray cannot establish a navigable route, a usable firing position, ballistic protection or a future exit. |

**Field safeguards.** The [post checks](../../scripts/lib/rts_posts.luau) require a valid script-owned soldier, verified footing, low speed, upright posture, street readings and no detected target, shot, reload, injury or ragdoll before the initial adjustment. No facing corrections run during a crossing, inside, or while fighting. Stop cancels an automatic crossing. Inspect an uncertain doorway before another command. A confirmed occupant retains the manual Exit requirement even after Stop. Use the normal verified exit before a new outdoor move.

## Entrance and combat checks

1. After the defence probe window starts, allow eight seconds for outdoor ranking, then up to eight more to obtain a quiet opportunity. Manual picks and door searches take priority. In `0eb2e80` independently reread one marked physical door within the smaller of 16 m and the radius. A stale or invalid marked candidate ends this attempt. If there is no qualifying marker, check one batch of at most eight objects and release its item set even on failure. Neither path accepts a walking hint or an alias. No pins, synthetic entrances, unlocking, prop writes or new streaming requests.
2. Require a ready one-sided street entrance, native door identity, interior navmesh snap, clear slot and exterior landing, loaded collision, compatible heights, in-zone geometry and available reservations. Keep the original outdoor post. Require an open eye-height lane through the entrance using the existing shared shape test. A blocked, discarded, missing or expired result cannot authorize entry.
3. On a fresh observation within one second of the request, recheck membership, orders, field, quiet state, ownership, occupancy, door, lock and destinations. The [entry path](../../scripts/lib/rts_entry.luau) uses ordinary navigation, at most one same-route retry and the original 24 s limit. A route request never proves arrival. Require the matching interior, nonzero room, depth and lateral alignment. A failed walk may resume the outdoor post only on a confirmed street-side reading. An uncertain threshold or lost room stops the order.
4. The [area guard](../../scripts/lib/rts_area.luau) suppresses attacks during entry. A confirmed occupant keeps the area bounds and normal Garrison range of 45 m, visibility, Fire Cycle, team and Police/SWAT checks. No automatic pursuit, exit, room clearing, floor selection, replacement occupant or guarantee of window fire. An explicit replacement attack follows ordinary player targeting rules.

## Native evidence

The offline VISE 1.0.0 SDK for 1.0.2.1 supplies `include/vise_game.hpp` lines 532–546 for heading in radians and `scripts/lib/vise_helpers.luau` line 377 for `ENTITY::SET_ENTITY_HEADING` with `h,f32->`. Convert an outward unit vector with `atan2(-x,y)`. Read `GET_ENTITY_FORWARD_VECTOR` independently. Existing infantry calls already use `TASK_STAND_STILL`, `SET_PED_COMBAT_MOVEMENT` and `GET_PED_COMBAT_MOVEMENT`.

The [native inventory](../research/automatic-area-defence.md) identifies guard tasks, sphere and directional defensive areas, turn tasks and cover candidates. The available offline bindings do not establish safe territory restoration, target control, cancellation or complete typed task inputs for those alternatives. No new guard task, persistent defensive volume, cover task or fortification is enabled. Keep the three pilots opt-in pending separate, observed benefits.

## Reproduction and results

* `node tests/check.mjs` with the existing luau-web 1.5.1 entry supplied as the optional path passed **330 groups**, including [15 Stage D groups](../../tests/area_posts.luau). The full runner includes the shared editor setup. An abbreviated editor-only run skipped earlier fixtures and stopped on a ground-height mismatch before AREA. The complete runs passed that deployment and the new controls.
* `python -B -m unittest discover -s tests -p 'test_combat_trace.py'` passed **8 tests**. VISE 1.0.0 `validate-luau-scripts.py --strict --check` in a scratch copy passed **26 runtime scripts and 3 experimental modules**, zero errors and zero warnings.
* Independent mock inputs drove positions, room changes, forward vectors and sight. Cases include 16 entrance vetoes, 17 delayed or invalid lane outcomes, native faults, stop and replacement, ownership loss, casualty, timeout, street recovery, manual exit, drift, Secure handoff, combat, truce, reset and picker priority.
* The dense 40v40 Carbon fixture with nine groups measured 334 pieces in the enabled popup, 311 during radius preview and 335 peak across the fixture. Budget 360. The existing fighting 40v40 control remained at 66.89 mocked actor calls/tick for ordinary Area and 51.57 for Hold.

The separate quiet trial used eight simultaneous five-person orders, 720 ticks at simulated 60 Hz and no matching door. Both runs produced 240 cover rays and zero extra task writes during a further 90 ticks. Actor calls exclude shape-test and rendering costs. These counts cannot establish game frame time.

| Options | Mean mocked actor calls/tick | Peak | Door scans | Heading requests |
| --- | ---: | ---: | ---: | ---: |
| Off | 29.98 | 202 | 0 | 0 |
| All on | 32.62 | 202 | 8 | 32 |

## Original native acceptance checklist

See [field results](area-live.md) for the checks completed and remaining limits.

* Verify installed hashes, rollback and Field clear first. Compare one option at a time with matched ordinary orders. Record heading error before, after and during first contact, visible rotation, drift, shot and ammo evidence, and movement after replacement. Check disabled options and the original manual Garrison.
* Use one known accessible doorway, then a locked, crowded, obstructed and disappearing entrance. Observe actual paths, interior and room, street return, manual Exit and Stop mid-crossing. Verify mixed selections, restrictions, missed shots through glass and loss of sight. Check outdoor objective counts independently.
* Compare one squad and simultaneous squads for input latency, HUD clipping and frame-time percentiles. Confirm cleanup, Field clear, RTS off, camera restoration and released focus. Keep traces private. Never reload during an encounter or pending cleanup.
