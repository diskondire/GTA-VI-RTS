# City firefight follow-up · 28 December 2026

Local evidence for [issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1). Leave the issue open for owner verification. No gameplay logs or captures are included.

## Incident

The installed scripts and images matched `a28f97e` at intake after normalizing line endings. The game and VISE were already running. The relevant RTS session lies between the previous transport cleanup and the final exit to menu at approximately 00:41 Singapore time. The owner filed the issue at 00:29. The individual VISE events are untimestamped, so their exact wall times are unknown.

* A previous unexpected vehicle read on a soldier had triggered an assertion. That field cleared and RTS restarted before this encounter. The city session had no corresponding transport, identity, Rampage or police-response error.
* Ten Red against five Blue near the city waypoint. Initial moves and Attack Move succeeded. After Red won, 17 fresh Move orders accepted zero of four selected survivors and four more accepted zero of one. This version did not log the rejected Move slot reasons.
* Two field clears were acknowledged. Four ordinary group orders across roughly 70 m then deployed zero of 3, 3, 5 and 3. All 80 rejected attempts reported terrain still loading. The ground ray had returned, but the destination failed collision residency before tracked creation. No accumulating request, equipment stall or pending cleanup was evident. Battle presets separately require an empty field.
* Returning Home cleared streaming focus. A group of five and fresh movement succeeded there. The logs establish the placement rejection and a possible common explanation for the Move failures. They do not establish the initial cause of lost residency, whether the moves failed at that same gate, or an effect on ambient NPCs.

## Change and verification

`8a7d970` keeps the original destination, briefly requests collision there and returns focus to the camera. The wait is bounded to 2.4 s. New orders, camera recovery and reset can cancel the outstanding work. Every slot still passes ground, actor identity and ownership checks. Rejected Move batches now expose the reason. Offline coverage includes persistent and transient collision loss, replacement orders, Home, reset, late creation results, partial batches and cleanup.

Live scene on `c004209`, VISE 1.0.0, game 1.0.2.1. Same GTA waypoint near (1796, 147), two distinct runs.

| Encounter | Result after victory | Reinforcements and cleanup |
| --- | --- | --- |
| Patrol detail 3 vs Street crew 5 | Both Red survivors accepted a fresh Move and arrived. | One Mafia and a group of three deployed. Field clear. Three more deployed after reset with an alternate position. Field clear. |
| Blue Street crew 5 vs Red Raid team 5 and Security 5, including a camera flight of about 220 m | All seven Red survivors accepted a new Move, six arrived and one fell en route. | One Mafia and a group of five deployed. Reset interrupted another deployment after its first actor. Field clear, another five deployed, field clear again and RTS exited. |

The first run also exercised Hold and ordinary Move with three arrivals. Both runs showed Attack Move contact and subsequent route resumption. This meets the observed post-fight acceptance actions on the new runtime. The original loading failure did not recur. A real failure followed by successful retry at that exact site remains unobserved.

## Final installed check

On `8fa2b70`, the same city junction hosted two three-person rifle groups overnight. Initial target distances were 77.3–86.3 m. Both sides fired automatically, then three remaining soldiers stalled near a building. Attack Move accepted both Red soldiers. Both regained line of sight, expended ammunition, resumed the route and arrived. After Red won, both survivors accepted a fresh Move and arrived again.

A new individual Security soldier deployed and equipped. A placement preview over traffic stayed armed. Moving the click to a clear part of the junction deployed a Patrol detail, visible from 0.242 to 0.285 s and equipped by 0.818 s. Reset confirmed Field clear. A second Patrol detail rejected two vehicle-obstructed positions, deployed all three using alternatives and completed its kits by 1.125 s. Reset again confirmed Field clear. No ownership or cleanup check was bypassed.

## Local draft for the owner

The affected build rejected all four ordinary reinforcement attempts at the collision residency check. The earlier vehicle error was in a separate session. A local development build adds bounded collision recovery and per-order diagnostics. Three city fights at the same waypoint ended with successful survivor orders, individual and group deployments, and confirmed resets. The underlying streaming trigger and any ambient NPC effect remain open. Please verify the original route and camera position before closing the issue.
