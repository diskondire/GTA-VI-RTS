# Automatic passenger fire from cars

**Research decision · 28 December 2026 · Offline only**

An RTS passenger might be able to fire a personal weapon from a car. The local GTA VI profile lists drive-by, vehicle aim and vehicle shooting tasks. **We have no verified call signature, passenger weapon behaviour or safe cancellation method for those tasks.** Keep Auto disabled. The first useful experiment is passive observation of one passenger in a stationary, script-owned Shuttle.

Here, **Auto** means a passenger independently engages an eligible hostile while the driver keeps the transport order. The driver, vehicle-mounted guns, borrowed cars and shooting at occupants of other vehicles are separate questions. This review made no game calls and added no control or passenger task.

## What the offline evidence establishes

The VISE 1.0.0 bundle manifest specifies GTA VI 1.0.2.1 and ABI 1.1. The table compares the installed `profiles/natives.1.0.2.1.json` with `include/vise_natives.hpp` in the matching 1.0.0 developer SDK. The two columns give local source line numbers.

| Name | Profile | SDK | What to establish |
| --- | ---: | ---: | --- |
| `TASK::TASK_DRIVE_BY` | 27382 | 5639 | Does it work on a passenger with a handheld gun, preserve the seat and leave the driver alone? |
| `TASK::TASK_VEHICLE_AIM_AT_PED` | 27807 | 5724 | Can the seated actor aim at one verified opponent? |
| `TASK::TASK_VEHICLE_SHOOT_AT_PED` | 27882 | 5739 | Does it use a passenger's weapon or require a vehicle weapon? How does the task end? |
| `PED::IS_PED_DOING_DRIVEBY` | 16854 | 3497 | Possible activity signal. A positive flag cannot prove a shot. |
| `TASK::SET_MOUNTED_WEAPON_TARGET` | 27237 | 5610 | Exclude from the personal-weapon trial. |
| `VEHICLE::SET_VEHICLE_SHOOT_AT_TARGET` | 30842 | 6349 | Exclude vehicle-level weapon control from this trial. |

The map supplies names, hashes and handler addresses. The header supplies constants. Neither specifies the required argument types, order, structures, duration, seat restrictions or cancellation semantics. No typed passenger example or matching correction was found in the inspected SDK or `tools/ragetools-pr-patches.json`. The local validator checks registered names and bridge signature syntax and argument count (`tools/validate-luau-scripts.py`, lines 7–12 and 1455). A clean validation result cannot establish an undocumented game function's contract. Do not infer it from another GTA title.

## How the current code affects the result

Source references use the P2B runtime `c99695a`.

* [Battle eligibility](../../scripts/lib/rts_battle.luau#L20) excludes riders on both ends. [Fire discipline](../../scripts/lib/rts_tactics.luau#L10) and [the Orders dock](../../scripts/lib/rts_hud.luau#L333) also require eligible infantry on foot. Removing the riding check alone would send passengers through ordinary [infantry combat](../../scripts/lib/rts_infantry.luau#L441). The [infantry hold routine](../../scripts/lib/rts_infantry.luau#L257) immediately clears tasks and orders standing. Neither is an appropriate way to control a passenger.
* [The recorder](../../scripts/lib/rts_telemetry.luau#L45) skips riders. Existing infantry traces cannot answer whether the engine already permits spontaneous passenger fire. A silent trace supplies no negative evidence.
* [Crew verification](../../scripts/lib/rts_transport.luau#L653) explicitly allows borrowed vehicles. A pilot needs an additional tracked, claimed Shuttle check. Require the exact driver in seat −1, a distinct passenger in a confirmed nonnegative seat and an unchanged [full manifest](../../scripts/lib/rts_transport.luau#L64). A seat reservation or proposed crew cannot authorize fire.
* The [driver owns the route](../../scripts/lib/rts_transport.luau#L755). Keep passenger intent separate, with immediate loss of permission on Stop, unload, seat disagreement, suspension, ownership change, death, target loss or cleanup. An expired Lua flag alone cannot stop an ongoing engine task. Preserve [Stop](../../scripts/lib/rts_transport.luau#L801), [slow exits](../../scripts/lib/rts_transport.luau#L1052), [unloading](../../scripts/lib/rts_transport.luau#L1161) and [empty-vehicle cleanup](../../scripts/lib/rts_transport.luau#L1351).

## Smallest useful comparison

1. **Offline first.** Test a separate passenger observer against seat swaps, a changed driver, a foreign rear occupant, unconfirmed boarding, policy changes, Stop and reset. Prove zero observer writes and zero tasks for a refused case. Keep the existing six foot incidents separate.
2. **Passive control after live authorization.** Use one owned stationary Shuttle, one driver, one confirmed passenger with a K17 and one eligible Security opponent on foot. Keep everyone else out of the firing lane. Sample seat, speed, weapon, [actual shooting, reserve and native target](../../scripts/lib/rts_telemetry.luau#L100), visibility and time. Compare a clear passenger-side view, the opposite side and an obstruction. Match only already verified handles. Failure to identify the target stays unknown.
3. **Active trial only after verified types and cancellation.** First demonstrate a bounded passenger-only action that can be stopped without clearing the driver's task. Match the control scene. Limit the pilot to Fire at will, declared hostile infantry, the [Police/SWAT guard](../../scripts/lib/rts_battle.luau#L318) and a clear cabin exit path. Exclude Hold fire, Return fire, Rampage, responders and ambient actors. Entity-centre sight alone cannot show that a muzzle clears the window, bodywork or friendly occupants. Leave glass, collision, relationships and cover settings alone.
4. **Moving trial only after stationary success.** Repeat on one straight low-speed drive. Compare time to first observed shot, matching target reads, same-weapon ammo use, visible shots leaving the cabin, driver progress, seat continuity, frame time, Stop, unload, post-exit movement and Field clear. Keep logs private.

**Pass criteria** require repeated passenger-specific firing evidence with the intended target, visible fire out of the vehicle and uninterrupted driver and seat state. Aim, a task assignment, a drive-by flag or an opponent's HP change alone cannot establish that result. Report hits separately unless attributable. Stop the trial on an unexpected exit, driver disruption, unsafe shot, failed cancellation or pending cleanup. No implementation or live trial is implied by this report.
