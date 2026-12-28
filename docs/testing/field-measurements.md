# Field measurements · 28 December 2026

The [integrated results on `b6deb32`](integrated-milestone.md) include the mixed session, a matched Meadow 40v40 and the failed borrowed-car route with successful dismount. The measurements below belong to earlier builds.

## Group placement

Local build `c004209` at the city waypoint. Times in seconds from the accepted world click in the RTS simulation clock. Visibility requires the entity to be visible and on screen at a sample. These are observations by the script. Rendering latency and human perception were not measured.

| Deployment | Visible | First | Last | Equipment complete |
| --- | ---: | ---: | ---: | ---: |
| Patrol detail | 3/3 | 0.243 | 0.284 | 0.830 |
| Street crew | 5/5 | 0.234 | 0.450 | 0.836 |
| Raid team | 5/5 | 0.234 | 0.405 | 1.509 |
| Security | 5/5 | 0.243 | 0.331 | 0.636 |
| Street crew after camera flight | 5/5 | 0.304 | 0.422 | 0.804 |
| Five fresh Mafia after interrupted deployment and reset | 5/5 | 0.240 | 0.327 | 0.548 |

Formation slots are projected once. Terrain checks are sequential. Up to five tracked requests can overlap while equipment is queued separately. In a gas station Patrol detail on `ae72e31`, the first, third and then second actors became ready. All three became visible by 0.282 s and all kits were ready by 0.788 s. No claim of simultaneous creation.

## Firing at 54.5 m

`c004209`, Meadow, Security vs Security in ordinary automatic mode. One pair per weapon and condition. The same two ground points were used with and without an empty tracked shuttle placed broadside at the midpoint. The shuttle could be flanked. The first native sight sample was false for both conditions. This sample alone cannot identify cover. The reported maximum shooting distance was 120 m for these models.

Each cell shows Blue / Red. Seconds are relative to each actor's own acquisition. **A** is an ammunition decrease and **S** a positive shooting sample. Closure is the change in separation of both actors when fire was first observed. HP is the first observed loss on the target. This is a hit indicator and does not attribute damage to a specific shooter. A dash means no observed loss before reset. Durations after first fire varied, so avoid comparing hit rates. Retries show counts before first fire and through the end of observation.

| Situation | Weapon | First fire (s) | Closed (m) | First target HP loss (s) | Retries before fire | Total retries |
| --- | --- | --- | --- | --- | --- | --- |
| Open | K17 | 4.45 A / 4.43 A | 0 / 0 | 9.08 / 23.85 | 0 / 0 | 1 / 2 |
| Open | PD-90 | 5.19 A / 5.21 A | 0 / 0 | — / — | 0 / 0 | 1 / 1 |
| Open | FRA | 5.17 A / 5.21 A | 0 / 0 | 8.59 / — | 0 / 0 | 1 / 1 |
| Open | Duke 556 | 5.00 A / 4.99 S | 0 / 0 | — / 10.48 | 0 / 0 | 1 / 1 |
| Open | M350 | 4.87 A / 5.03 A | 0 / 0 | 9.03 / 37.53 | 0 / 0 | 2 / 2 |
| Open | Goodwin | 5.13 A / 5.17 S | 0 / 0 | — / — | 0 / 0 | 2 / 1 |
| Shuttle | K17 | 8.51 A / 7.16 S | 21.2 / 17.9 | — / — | 1 / 1 | 3 / 3 |
| Shuttle | PD-90 | 7.74 S / 6.98 S | 14.8 / 14.8 | — / — | 1 / 1 | 2 / 2 |
| Shuttle | FRA | 8.81 A / 7.87 A | 20.4 / 19.1 | — / 13.84 | 1 / 1 | 2 / 2 |
| Shuttle | Duke 556 | 7.06 A / 7.14 A | 14.1 / 14.1 | — / 14.69 | 1 / 1 | 1 / 1 |
| Shuttle | M350 | 7.03 A / 7.15 A | 14.1 / 14.1 | — / 20.71 | 1 / 1 | 2 / 2 |
| Shuttle | Goodwin | 8.11 A / 7.83 A | 15.2 / 15.2 | — / — | 1 / 1 | 2 / 2 |

All 12 actors in the open trials fired at their initial separation within sampling precision. With the shuttle present all 12 also fired, after closing 14.1–21.2 m.

## Longer engagement

At 90.4 m on open grass, both FRA operators on `c004209` acquired a target but neither fired. By the third retry at 39.38 and 42.18 seconds their separation had increased to 98.3 and 99.5 m. Sight was false and their native combat task had dropped. No HP change was observed.

The same open setup was used for later trials. These were separate native encounters. NPC tactics, time of day and the exact paths varied.

| Build | Observations for Blue / Red |
| --- | --- |
| `eb60f95` | The actors approached to about 62 m. Still no confirmed fire by 56 s. |
| `24c8ad8` | First approach at 27.22 s. Ammunition fell at 35.90 / 36.01 s at 54.1 / 53.7 m, closing 36.3 / 36.7 m with 2 / 3 retries. Target HP fell at 51.73 / 38.53 s. |
| `45a620f` | First approach at 13.16 / 13.33 s. No fire at 53.1 / 53.8 m. Both spent their third approach on a 1.6 m walk and drifted apart. Neither fired in the first 96 s. |

On `45a620f` a right-click manual attack on the enemy badge was accepted at about 66 m. Replacing it with an explicit Move produced an arrival, then Blue reacquired with line of sight at 44.7 m. Blue fired after another 8.60 s at 37.0 m, with two retries, and the target lost HP after 18.02 s. Red also fired at 26.8 m. This required intervention. The next change lets one rifleman try a final approach to about 44 m after an earlier approach reached contact, sight stayed blocked and the combat task dropped again. There are still at most three attempts per contact.

**`8fa2b70`, night at Meadow.** Both actors started their first approach 13.26 s after acquisition, then combat dropped again after reaching 52.2 / 51.7 m. At 34.72 s Blue made the 13.6 m final approach alone. Contact returned at 44.1 m. Red's ammunition fell at 40.69 s, 43.5 m apart, after closing 46.9 m and three retries. Red then produced a positive shooting sample. Blue HP fell from 150 to 49 at 58.66 s, with Red on retry four. Blue had five retries and no observed shot or ammunition decrease before reset. This run demonstrated automatic recovery to confirmed fire and damage on one side. Firing by both actors and firing from 90 m are not guaranteed.

**`8fa2b70`, 3v3 at the city junction.** The opening FRA targets were 77.3–86.3 m apart with no positive sight sample. Traffic and cover were present. Both groups fired automatically. Blue's first ammunition drop was 54.56 s after battle start at 17.0 m after changing targets. Red's was at 55.32 s at 14.1 m, also after changing targets. First observed HP loss came at 58.95 s. Other soldiers fired at 36–37 m. An initial 81.8 m pairing showed an ammo decrease at 36.0 m after 61.84 s, 45.8 m closure and four retries. Its target lost HP at 67.22 s. The last three soldiers stalled near a building around 25 m apart, with one reaching 12 retries. A player-issued Attack Move for Red regained sight and both remaining rifles consumed ammo after 1.50 s of their new contacts. Both resumed and arrived. This was an assisted finish.

## Transport · local build `ae72e31`

The car checks used dynamic traffic and existing parked vehicles near the motel and gas station. Borrowed cars remained unowned. Distances below are native trip samples.

| Case | Observation |
| --- | --- |
| Parked Car safeguards | The protected mission car, a lock-3 car and a lock-7 car were refused. The previously driven, now unlocked car was also rejected as in use. |
| Empty locked car | Explicit Hijack on the same lock-7 car confirmed driver and two passengers before dispatch. The vehicle recovered from a 5.51 s wait for script control and travelled 19.9 m, stopping 3.9 m from the goal. U unloaded all three. All arrived on a new foot order. |
| Stopped driver and blocked passenger | A four-seat vehicle already had a driver. Patrol detail took the wheel and one passenger boarded. The last passenger stalled 2.4 m away, retried seat 1 to 2, then split onto foot once. The queued drive dispatched once, travelled 13.7 m and arrived 3.6 m from the goal. |
| Split selection | The roster showed two of two aboard, with the separated SWAT member listed individually. That individual arrived following a separate 1/1 Move. After U, the whole side accepted 3/3 and arrived. |
| Cancelled takeover | On another occupied vehicle, U cancelled the takeover before the driver boarded. Unload completed. A fresh Move accepted all three with three arrivals. |
| Obstructed route | Another parked work vehicle admitted three via Hijack. Seat changes were reconciled. After a 37.6 m detour left 18.7 m remaining, the route failed and all three unloaded automatically. This was a failed drive with successful recovery. |

The blocked passenger and immediate overflow are different cases. The former had a reserved seat and a spare-door retry. The latter has no seat to reserve.

### Capacity and queue checks

* **North Field, `eb60f95`.** Four soldiers boarded a tracked shuttle and arrived. Three more attempted to board with two usable seats left. The extra soldier split off once, all six occupied seats were confirmed, and the next drive travelled 23.9 m to within 3.7 m. The remaining soldier completed an individual Move. All six riders unloaded, then all seven arrived on foot. Reset needed a retry and confirmed Field clear.
* **City, `45a620f`.** A parked civilian truck reported six model seats but only one passenger slot. The walkable manifest was driver −1 and passenger 0. An explicit Hijack opened lock 7. A drive queued during boarding. After driver confirmation the third squadmate split off once. The passenger approached from 12.7 m and boarded. The two riders dispatched once, travelled 16.8 m and arrived 3.7 m from the goal. The split soldier completed a separate roster-selected Move. Both riders unloaded and the whole team arrived after a fresh 3/3 Move.
* **Gas station, `45a620f`.** Cancelled another break-in after the lock changed from 7 to 1. The car remained unlocked. Parked Car refused it as in use. The stricter order still needs a confirmed successful run with an empty, unclaimed, parked and unlocked car with its engine off.
* **City, `24c8ad8`.** One three-person Hijack dispatched and then lost script control for 7.01 s. The crew disembarked without a confirmed arrival. Road geometry and temporary changes of script control can still prevent a trip from finishing.

**Final transport check, `8fa2b70`.** A tracked shuttle at North Field drove four soldiers to within 3.9 m of the goal. A second Patrol detail found two slots. One soldier split off once. Six seats were confirmed before the next drive dispatched, covering 23.9 m with 3.7 m left. U unloaded all six. All seven soldiers accepted and completed a new Move. Selecting the first patrol through the squad shortcut put three back aboard. Reset with those three seated needed one cleanup retry, then confirmed Field clear.

A final read-only sample of stationary vehicles at the city junction, gas station and motel found no vehicle satisfying all five criteria for Parked Car (parked, unclaimed, unlocked, empty and engine off). Several unlocked candidates failed the unclaimed check. No vehicle state was changed to meet the criteria. Both temporary seat and parking probes were removed after their checks.

Transient uncertain footing, a foreign passenger appearing mid-trip, a moving vehicle with an unrelated occupant, and exhausting all three exit attempts were covered with simulated native results. An explicit End after a stalled cleanup can allow a single extra normal exit for each qualifying rider. A seated casualty or an unresolved identity can still block cleanup. An overflow soldier can remain grouped if the additional observation remains uncertain.

## Interface, orders and interiors

* **`c004209`.** The active game renderer was VISE game sprites. Police and K17 search filtered the catalogue. The destination changed independently of command selection. The city trials exercised Hold, Move, Attack Move, arrival feedback and route resumption. Q and E changed elevation. Middle drag changed heading from north to about 030°. K initially also moved the fallback cursor.
* **`ae72e31`.** Typed 5V5, SWAT and K without a placement, battle or stick drift. Applying a Mafia edit with keys held left the Blue destination intact. Backspace used in the editor did not reset the field. Z and X did not turn the camera. A gas station Raid team entered as five, C toggled Room View and returned overhead, but only four confirmed the first exit. Follow and a fresh Move worked with five arrivals.
* **`eb60f95`.** At the same door a new Raid team entered the same confirmed interior (525825) and room (932425510). Room View returned to the overview. After staggering exit lanes, all five reported repeated exterior checks, 2.2–3.3 m beyond the threshold.
* **`24c8ad8`.** T opened the tactical chart. M opened the native map. R returned to the chart. O reached the existing waypoint again. MAFIA search worked. On an earlier build an overlapping M binding had sent a test click to GTA's map and changed the waypoint. With the field clear and RTS off, a temporary coordinate-guarded restore returned the waypoint to the original measured (1796.16, 146.60, 2.12). Native readback and later travel agreed. The temporary script was removed.
* **`45a620f`.** Wheel scrolling over Personnel exposed Cartel without changing the camera altitude. Period cycled all four teams. With Blue and Green allied, Red and Violet neutral and all other pairs hostile, the 3v3v3v3 Meadow preset deployed 12. All eight logged retargets were between hostile teams. The HUD showed Truce with three Red and two Violet survivors. The editor returned to two teams. During this test four labels still called teams factions. The next atlas corrects them.

## Battle scale and HUD · `8fa2b70`

At Meadow with FRA-equipped Security, the Modules tab staged 5v5. The HUD showed the matching roster and entered Live. Follow, score-only view and restoring the panels and camera worked. Red won. Reset confirmed Field clear.

The largest battle was **40v40** at the same location. All 80 became ready. Selecting Blue exposed 40 troops in the dock. The paged roster, markers and casualty counts continued updating during combat. There were 94 retargets and 68 confirmed deaths. Red won with 12 survivors. A fresh Move accepted all 12 and all arrived. Five additional Red Security then deployed with the field occupied. First and last visibility were 0.174 and 0.521 s, with all five kits complete after 1.336 s. Backspace cleared the field before travel.

The installed UI kit enforces a per-frame ceiling of 360 pieces against a shared 400-sprite game list. Its 600-tick summaries from staging through the 40v40 result peaked at 295 pieces with zero reported drops and zero game frames without a tick in those windows. Window title samples were 43 fps at first contact and 41 fps during later combat. These are isolated observations. The offline damaged 40v40 UI test peaked at 317 pieces. VISE logged a 48 ms hitch around the reload and 54 ms at initial activation. The tests do not guarantee a stable frame rate or capacity with other HUDs active.

## Roster expansion and squad builder

At Meadow on `0a81111`, all ten additional group presets deployed using the compact catalogue. The game reported 31 visible soldiers and verified 31 assigned kits across two batches. The first batch accepted a Move for 15 of 15 troops. The second followed a confirmed field reset. The six new roles appeared in these deployments. The 20 model identifiers across all 12 roles were cross-checked against the local VISE catalogues. Individual appearance variants were not exhaustively tested in the game.

| Group | Soldiers | First visible (s) | Last visible (s) | Kits ready (s) |
|---|---:|---:|---:|---:|
| Trail patrol | 4 | 0.270 | 0.312 | 1.250 |
| River crew | 4 | 0.236 | 0.318 | 1.088 |
| Bank detail | 4 | 0.233 | 0.316 | 0.873 |
| VIP escort | 3 | 0.228 | 0.286 | 0.816 |
| SWAT pair | 2 | 0.227 | 0.268 | 1.017 |
| Mafia escort | 3 | 0.229 | 0.309 | 0.820 |
| Cartel squad | 4 | 0.270 | 0.288 | 1.065 |
| Lookouts | 2 | 0.245 | 0.264 | 0.689 |
| Ranger pair | 2 | 0.230 | 0.270 | 0.684 |
| River patrol | 3 | 0.229 | 0.270 | 0.848 |

On `18d430e`, **Alpha** copied Patrol detail into a five-person Wedge with a Trail ranger, SWAT, Kingfisher, Bank guard and Bodyguard. The preview matched the selected shape. All five appeared within 0.390 s and carried the intended guns. Only three kits fully matched. The Trail ranger and Bodyguard reported zero armor for requested 50% and 100%. The SWAT and Bank guard confirmed 25% and 75%. All five accepted a new Move and arrived.

**Bravo** used the same guns in a Column with stock armor for the two unsupported requests. First and last visibility were 0.144 and 0.347 s. All five kits were verified by 1.118 s. **Charlie** exercised explicit replacement and a two-person Line. Both kits were ready in 0.808 s. After Backspace, Home, End and a new F2 session all three saved squads were present. Searching for Goodwin returned Alpha and Bravo only. The next script reload cleared the slots as designed.

## Custom matchups · `112e73c`

The game loaded the 555-cell atlas. A three-person custom Wedge appeared between 0.239 and 0.320 s. The Trail ranger again could not equip 50% armor. The dock reported **Deployed 3 - kits verified 2/3**. Saving again with stock armor required the second confirmation. The field cleared before staging.

At Meadow the **5v5** module used the saved Alpha against River crew. The actual Blue sequence was Trail ranger, SWAT, Police, Trail ranger, SWAT. Red deployed Kingfisher, Kingfisher, Crew guard, Crew guard, Kingfisher. Both sides consumed ammunition. The catalogue disabled staging while the field was occupied. Red won with five survivors. Reset reported Field clear.

The **40v40** module at Meadow used Trail patrol against River crew. Every role matched its expected slot, with 20 each of Trail ranger, Park ranger, Kingfisher and Crew guard. The 60 non-default gun readbacks covered 20 Duke 556, 20 PD-90, 10 Goodwin and 10 FRA. The other 20 slots used K17. Both teams logged firing. The HUD showed the Blue selection and lineup menu during the fight. Blue won. Another Blue soldier fell after the result, leaving seven.

A fresh Alpha deployed on the occupied field. One position was obstructed and retried. The three soldiers appeared between 0.171 and 0.370 s, with kits verified by 0.759 s. Two earlier clicks had produced no accepted destination. Rechecking the right-click location showed **Entity in the way** in the dock. The first click's specific rejection was not captured. On clear ground all ten soldiers accepted and completed both a dock Move and a separate right-click Move.

During this run the HUD summaries reported a peak of 280 pieces, zero drops and zero game frames without a tick. The title bar sampled 35 fps during contact. Reload and first activation of this build logged hitches of approximately 31 and 51 ms. The offline mock at 40v40 used 208 pieces in the builder, 252 in the module picker and a maximum of 317 across the stress cases. No frame rate is guaranteed.

Backspace cleared all tracked units, Home cleared streaming focus and End confirmed RTS off on the second camera cleanup check at 03:23 Singapore time. The game remained open.

## RTS Core & Stability tests

### Matched Security FRA pair

Meadow, identical initial 90.7 m separation, one Blue and one Red, automatic engagement, first native sight false. These are separate encounters. Time is measured from each actor's acquisition. A shooting sample or ammunition loss establishes fire. The target's first recorded HP loss is a separate observation.

| Runtime | First approach Blue / Red (s) | First fire Blue / Red (s) | Separation at first fire (m) | First target HP loss Blue / Red (s) |
|---|---|---|---:|---|
| `112e73c` | 13.42 / 13.32 | 21.40 A / 20.85 S | 54.8 | 41.39 / 23.75 |
| `03a0c48` | 13.44 / 13.48 | 21.24 A / 21.70 S | 56.4 | 38.70 / none sampled |

Both actors in both trials retried once before first fire. Both closed the distance. These runs establish fire from about 55 m. They do not establish a statistically significant speedup or a shot from 90 m. The later build gave native aiming more time before reissuing a quiet combat task and reduced switching between similarly distant contacts. See the [city recovery tests](city-recovery.md) for a separate encounter and measurements of movement after victory.

### Combined rifle and cover checks · `e1d0dea`

At the same 90.7 m separation, first approach was 13.12 / 13.13 s. Both soldiers spent ammunition at 43.5 m after 36.23 / 36.27 s and two retries. Blue lost health after 38.83 s. The final one-sided recovery operated, but this pair closed 47.2 m and fired later than the baseline. With the empty tracked shuttle across the same line, both started walking at 13.25 / 13.26 s. Only Red confirmed fire, spending ammunition after 27.51 s at 36.7 m with one retry. Blue fell from 150 to 48 HP at 27.64 s. Red won both. The shuttle could be flanked. These tests do not show reliable fire from 90 m.

### Police and SWAT against each other

On `e1d0dea`, two Patrol details 22–31 m apart at Meadow made no confirmed shots or ammunition decreases in more than a minute, despite up to nine retries on one contact. The same positions with Patrol versus Security FRA produced fire from all six in 4.75 s. A read-only comparison found all six law actors fleeing in the Patrol mirror. Native relationships between sides were hostile (5) yet the separate friendliness query was true. The query was false across sides in the Security control. Relationship levels, task assignments and maximum range therefore cannot establish actual combat.

Five private tests of flee settings, registering the intended target, clearing a model faction and briefly changing the attack permission failed. Each started from the combined code and passed 197 offline groups and strict checks. None of those changes shipped. The new pair check only reads native state. It changes no police, faction or friendly-fire settings.

`04e53fd` defers confirmed conflicting pairs for eight seconds, allows other targets and rechecks a manual order immediately. It preserves an existing Move on refusal. A pure Police/SWAT mirror can stay alive without a winner. At Meadow all six reached new orders, including a replacement for an obstructed click. With a three-person Security team added to each side, all 12 soldiers fired or spent ammunition and both teams lost health. At the same city junction as the earlier quiet test, one Blue officer fell before orders. The cause was not established. Red reached 3/3 and Blue 2/2. Reset cleared each field without another request. All 65 installed files matched the tested index, 201 regression groups passed and all 17 scripts passed strict validation.
