# City firefight follow-up · 28 December 2026

Test evidence for [issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1). Leave the issue open for owner verification. No gameplay logs or captures are included.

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

## Third city check

On `8fa2b70`, the same city junction hosted two three-person rifle groups overnight. Initial target distances were 77.3–86.3 m. Both sides fired automatically, then three remaining soldiers stalled near a building. Attack Move accepted both Red soldiers. Both regained line of sight, expended ammunition, resumed the route and arrived. After Red won, both survivors accepted a fresh Move and arrived again.

A new individual Security soldier deployed and equipped. A placement preview over traffic stayed armed. Moving the click to a clear part of the junction deployed a Patrol detail, visible from 0.242 to 0.285 s and equipped by 0.818 s. Reset confirmed Field clear. A second Patrol detail rejected two vehicle-obstructed positions, deployed all three using alternatives and completed its kits by 1.125 s. Reset again confirmed Field clear. No ownership or cleanup check was bypassed.

## Original route and a controlled failure

On `03a0c48`, two Red groups of five and the Blue Street crew were placed within 0.4 m of their original positions. Eight of nine Blue Moves accepted all five. One click hit an entity. Attack Move engaged and both sides fired. After Red won, the first fresh Move accepted eight, seven arrived and one stalled. All eight arrived on the next order. Security and a Patrol detail deployed, followed by a second Patrol detail after reset. At ordinary overhead height the sustained lockout did not recur.

Looking east at about 15° below the horizon from (1536, 126, 68) changed the result. The rendered street returned a valid ground hit and all four sampled formation offsets around (1801, 129) lacked collision. A Patrol detail click near (1818, 122) expired after 2.4 s, within a metre of the first original failed deployment. Flying closer restored all four readings and allowed deployment. Pulling back to (1548, 126, 68) produced another expiry on a Move at (1817, 121). A different ray hit a roof at 10.49 m. The Move was accepted but all three stalled.

The old recovery limit used a 160 m radius around the virtual camera anchor. The game could still return a valid hit beyond this radius, so the order could wait without ever requesting the missing street. Separately, the code could cache a corrected surface height without sending that height to the game. Even when a centre click succeeded, a formation offset or a navigation adjustment could hit a different unloaded cell. The offset case reproduced an exact 0/4 Move in simulation.

## Distant city orders on `783bdbd`

The editor now requests collision at the affected point, checks the confirmed floor against the focus it actually sent and rechecks only missing slots within a shared deadline. It retains the original actor and formation assignments. A recovered distant destination gets up to 15 s of streaming focus on a stationary camera. Travel, panning and reset take priority. A remote field anchor no longer receives the local player's collision exemption.

* With the camera 0.14 m from the earlier pose, the same screen click hit (1817.67, 121.72). Collision returned after 0.16 s. The three Patrol members were visible between 0.678 s and 0.878 s and equipped by 1.432 s. All three reached (1800, 143). After the original point lost collision again, a Move back recovered in 0.16 s and all three arrived.
* Another 5v10 encounter at the original city sites produced ammunition drops on both sides and nine Red survivors. With the camera pulled back to (1548, 126, 68), the four sampled offsets again lacked collision. A Move near (1819.56, 120.39) recovered in 0.16 s. All four selected survivors arrived within 13 s. Other distant clicks hit a unit or returned no surface. Moving the camera closer allowed all five other survivors to reach their new destinations.
* A new Blue Security soldier fired before falling. Red then added a Security soldier and a Patrol detail. All three Patrol kits were confirmed by 0.786 s. After Field clear, three more deployed near (1816, 120) and equipped by 0.851 s. Interrupting the next Raid deployment after four slot rays ended in Field clear. Home released focus and End confirmed RTS off.
* A temporary read-only survey compared consecutive observations of the same human actor, model and relationship group on advancing frames. After victory all nine surviving RTS soldiers had entity collision. One of two comparable ambient pedestrians and four of 15 comparable vehicle occupants moved at least 0.5 m. After reinforcements the counts were three of four and eight of 15. A moving occupant may be carried by the vehicle. These snapshots exclude a total freeze in those samples only. The survey was removed with the field clear and RTS off.

The city-only checkpoint passed 194 offline groups and strict validation of 17 Luau files. See the [test record on issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1#issuecomment-8133734488).

## Missing ray on `e1d0dea`

If a distant deliberate ground order hits no surface and the estimated street lacks collision, the editor can use the estimate to request streaming and recast the same ray up to twice. Only a valid native hit can issue an order. The estimate never becomes a command. A temporarily missing street below a roof gets a short grace period and the camera checks for nearby garage decks before searching overhead.

From (1493, 156, 68), a missed ray triggered a retry near (1801, 143). The new hit was (1800.53, 142.83), ready in 0.23 s. The selected soldier reached it. A separate retry refused a placement blocked by an entity. Another click recovered in 0.25 s at (1812.43, 158.69). All three Patrol members were visible by 0.874 s and all kits verified by 1.427 s. The field cleared and RTS shut down normally. The read-only collision survey was removed. The patch passed 197 groups and strict validation of all 17 scripts.

## Combined verification on `e1d0dea`

Two Security FRA teams of three fought at the same junction in each view. After victory both remaining soldiers reached the overhead Move. In the distant test, one Red soldier fell after the result. The two remaining soldiers reached a new street destination in 6.65 s after the initial ray hit a steep surface. A Security soldier and a further group of three equipped in each trial. After each reset the field cleared. See [matched placements, collision and ambient movement](../research/player-streaming.md).

The same build had a separate quiet Patrol detail trial at these positions. The two Police/SWAT groups deployed, but no shot or ammunition drop was confirmed during the roughly 75 s observation. Some units registered as fleeing. Each side had one vehicle check pending at Move time. The four other troops all arrived. One unit remained in the ledger after reset. An End retry released focus and Field clear followed 2.2 s later. This is a distinct combat and cleanup observation. It does not establish the original incident's cause.

## Integrated city checks on b6deb32

During the [continuous mixed run](integrated-milestone.md), the player stayed at home. Both checks revisited the waypoint junction around (1796, 147) in the existing game. Earlier visits may have warmed the area. These were different encounters, with no controlled ambient population comparison.

* **Overhead.** A 3v3 Security encounter added two Blue soldiers and one Red. All nine fired or spent ammunition and lost health. Both sides received Attack Move orders. A fresh Red Move arrived before Blue won. One Blue soldier resumed its interrupted leg, stalled, was unavailable on two subsequent orders and then fell. Each of those orders moved 2/3 to completion. The reason for the unavailability and later death is unknown. The two remaining soldiers completed a fresh 2/2 Move. A single reinforcement and a three-person group joined them and all six reached their positions around (1806.95, 162.94).
* **Distant shallow view, looking east.** Missing deployment collision recovered in 0.15 s near (1800.90, 143.23). The three Security soldiers appeared by 0.607 s and equipped by 1.131 s. All reached the first street Move. A steep surface was refused. Red deployed on a separate elevated surface. The four original soldiers and four reinforcements spent ammunition. Six Blue soldiers survived.
* **After the shallow fight.** An invalid target click and a later obstructed pick were refused. All six reached two separately accepted Moves after recovery. On the next route the first pick needed a surface retry. The native hit resolved at (1808.67, 161.48) after 0.23 s. All six reached that leg and then their assigned positions around (1791.01, 152.22) within 10.93 s of the first accepted order. A single soldier deployed after another 0.23 s retry. The next group rejected a slot for spawn drift, retried and verified all three kits by 0.632 s. Both city fields reached Field clear.

## Issue status

Keep #1 open. The mixed run is complete. Reconstructing the original route is deferred and ambient NPC responsiveness remains unconfirmed. A real collision rejection now has a controlled reproduction and recovery. The original recording lacks the precise camera pose and per-slot Move reasons. The earlier vehicle error occurred in another session. Rooftops, vehicles and unavailable terrain can still block individual orders.
