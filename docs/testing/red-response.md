# Returning fire after a long approach

28 December 2026 · Single player · `develop/phase-4-scenarios`

## What the player saw

Two Red survivors, SWAT #98 and Police #101, had PD-90s and a manual assignment against Cartel #130 after earlier fighting. First-fire flags from older targets could hide a later failure. That encounter lacks continuous individual sight and ammunition samples. Its precise cause is unknown.

In a separate owner-played encounter on `52b7de9`, Blue Police #11 and Red Mafia #12 both fired at about 8.3 m. Both later reached 17 retries at 12.1 m. Several checks reported no sight. After Move and arrival, #12 acquired SWAT #27. Blue #26, Blue #24 and Red #12 registered ammo decreases at field times 589.19, 590.40 and 590.61. Those observations span 1.42 s. Blue won. This supports the reported pattern of activity after moving. First events per contact cannot establish continuous silence, a particular shooter's hit or what either soldier saw throughout the pause. The continuous recorder had reset before that fight.

## Controlled comparisons

Start with a neutral field, a five-person Street Crew and two separate Red infantry with PD-90s at the same road. Verify Stop on all seven. Arm the trace and enable hostilities. For explicit focus, move Red a short distance, assign both to the lead Mafia member approximately 200 m away and send Blue toward Red using Attack Move. For reciprocal travel, order both sides through the other side's position using Attack Move. Initial distances are sampled to a peer. Approaches began far apart even when the first shot came at point-blank range. The original encounter involved actual survivors and a different target. The controlled trials start with two healthy officers, without earlier casualties or orders.

Use observed shooting or an ammunition decrease on an unchanged weapon. A native combat flag, a turn, a retry, a task and a target taking damage cannot individually establish a shot. Facing measures body orientation. A single engine sight check is neither sustained vision nor proof of an unobstructed muzzle. Times use the field clock.

| Runtime and capture | Red pair in deployment order | First observed fire or ammo loss, metres | Result |
|---|---|---|---|
| `082dbd8` · 39 | SWAT, Police | 45.8, none | Blue won. SWAT spent 29 rounds and later lost native combat for 5.39 s in clear sight. Police passed at 6.09 m without expending a round. |
| `52b7de9` · 40 | SWAT A, Police F | 49.7, 48.1 | Both fired. The officer then spent 162.93 s without further ammo loss through reset, including after manual intervention. |
| `a608591` · 42 | SWAT A, Police F | 42.8, 2.2 | Blue won. The officer fired only after a visible fallback. All four proposed steps were unavailable. |
| `54f89e5` · 43 | SWAT A, Police F | 28.2, 22.6 | Blue won. Both shot. The officer’s reserve fell from 250 to 220, then returned to 250. His final 21.9 s of samples showed no further use. |
| `54f89e5` · 44 | Police M, SWAT L | none, 20.7 | Blue won. Police took a 150 to 49 HP hit 0.12 s after the first sampled clear sight reading. SWAT spent five rounds. |
| `54f89e5` · 45 | Security, Security | 23.4, none | Blue won. #20 switched from #15 to visible #17. #21 had no sampled clear sight on #15, no valid lateral nav point and fell from 150 HP to zero. |
| `633b97f` · 46 | SWAT A, Police F | 37.2, 35.8 | Reciprocal Attack Move. Both spent ammunition before falling. Blue won. Two early dry alerts included SWAT, who subsequently fired. |

SWAT #144 in capture 39 spent an earlier burst, then had 34 consecutive forward, clear-sight samples spanning 6.94 seconds under manual Attack while HP fell from 150 to 78 and ammo stayed at 232. Native combat was false and the native target explicitly empty for the first 5.39 seconds. The assignment survived. Police #145 never spent ammunition. Blue used Attack Move but neither Red soldier needed it to exhibit silence.

Police #7 in capture 40 had 177 consecutive false sight samples against the original focus over 75.54 s after his last observed ammunition change. At the end, both directions reported no sight for 24.28 s even as separation fell to 4.2 m. Changing position alone did not guarantee a shot.

Capture 42 also shows a distinct **clear-sight stall**. From 128.91 to 133.01 field seconds, #7 faced Mafia #1 at 24.6–25.5 m, with 20/20 positive sight checks, drawn PD-90, 250 rounds unchanged, no observed reload or ragdoll, and native combat false. #1 and #3 each spent four rounds over that interval. The officer's native target was unknown or unmatched throughout. That reading alone cannot explain the missed recovery. After another sight loss, #7 switched to visible #5 at 164.55 and spent one round at 167.19. This is evidence of a late response, not reliable sustained fire.

In capture 43 the first recovery veto for #7 at 105.56 was the injury gate despite 150 HP. A firing flag followed at 107.23. The combined gate requires three known negative injury reads. Its label cannot distinguish a temporary state from an unreadable value or prove incapacitation. Keep the guard. In particular, a single HP check is insufficient to justify overriding it. Capture 42 predates the gate diagnostics so that earlier stall cannot be attributed to the same check.

## Both squads on the same order path

The 5v5 used the stock Raid team and Street Crew, with initial peer separations of 205–208 m. Both squads walked or ran into contact. The Red PD-90 slots in capture 47 were #14 (armoured SWAT) and #17 (male Police). The group has different equipment from the two-soldier recreation above.

| Trial | First clear or acquired ranges | Blue median, s | Red median, s | What happened |
|---|---:|---:|---:|---|
| `633b97f` · 47 · both Attack Move | 39–43 m | 21.30 | 19.46 | All ten showed shooting or ammo loss. The last active SWAT and Cartel separated to 110 m, closed again and exchanged fire. Blue won. |
| `9dc9131` · 48 · both Attack Move, experimental earlier retry | 40–45 m | 44.38 | 37.58 | Nine active combat tasks were retried around 6.3 s into visible contact. First ammo change in the battle log came over 35 s after opening. All ten eventually fired or spent ammo. Red won. Reverted. |
| `5328fd1` · Move, then hostility with automatic acquisition | 18.7–25.6 m | 1.93 | 1.68 | Nine had shooting or ammo evidence by 2.66 s. The remaining officer spent a round at 5.27 s after a target change. No explicit Attack command in the opening. |

For the first two rows, calculate each soldier's interval from first sampled positive sight to first sampled shooting or ammo decrease, including gaps and changed targets. No assumption of uninterrupted sight. In 47, Blue had moved 83–86 m and Red 91–93 m by their first sight or target samples. The early retry experiment failed its practical comparison. Camera zoom changed during the long pause in 48. Do not infer that one code change caused the whole difference.

The third row uses per-contact game events from simultaneous positive-sight acquisition, not a continuous capture. `5328fd1` restores exactly the 454 runtime files from `633b97f`. Both groups covered the distance under neutral diplomacy. Five Red soldiers arrived. Three Blue soldiers reached the first road order, two stalled. The owner moved Blue again, all five reached the new position and the owner enabled hostilities. The camera was much closer. The observation ends at the first exchange, before further owner-directed deployments. The distances, target assignments, readiness at arrival, camera and sampling differ. It is a useful player comparison but cannot isolate the effect of a button.

In a separate owner-controlled reinforcement wave, five Mafia completed queued ordinary moves and received explicit Attack on SWAT #6. Retry samples reported lost sight. The opposing group later used Move and Attack Move. The first Mafia ammo decrease after the assignment was at about 20.2 s, and all five had spent ammo by 32.1 s from that command. The original acquisition was earlier for some soldiers, so use field timestamps from the explicit order. This is a mixed-order observation with no continuous sight record. It shows why the fast, closer encounter should not be generalized to every Move command.

## Did Attack Move introduce the problem?

[The preceding build](https://github.com/diskondire/GTA-VI-RTS/blob/d72c76eb8fa033e4eb30a52fb21e4e6cd6cabfb0/HANDOFF.md#L47-L58) already had successful manual and automatic firefights. Its controller retried dropped native combat and sampled first fire, without the later per-contact detail. [Attack Move arrived in fc88939](https://github.com/diskondire/GTA-VI-RTS/commit/fc88939e77c97f6226e3b1c5b5327896a6f6013a). The earliest explicit report located of quiet weapons in clear sight was [on a28f97e](https://github.com/diskondire/GTA-VI-RTS/blob/4950ccc5bf10e6138482b1efa2c4a89630ce9be9/HANDOFF.md#L7-L9), with no order identified for that moment. That chronology cannot establish when the symptom began.

Plain Move clears the current assignment and normally runs to the destination. Auto can acquire when movement ends. Right-clicking an enemy explicitly switches to Attack. Attack Move monitors for eligible contacts during travel and preserves a route to resume after sight loss. Both use the same underlying infantry combat task. Route resumption can contribute to a [walk-past](attack-move-live.md). It does not account for every silent gun. The [city 3v3 on 8fa2b70](field-measurements.md) even recorded Attack Move restoring sight after an automatic stall.

## Model comparison

The owner relayed Kerosene's SWAT and Guardia observations as a hypothesis. The controlled comparisons used gang opponents exclusively. Exclude any later owner-directed deployments from those comparisons. The controls use existing Security, since Guardia is outside the current catalogue. The native classification comes from the owned ped after setup, separately from the RTS side or relationship assignment.

| Label | Verified catalogue model | Personality readback | Cop |
|---|---|---:|---|
| SWAT A | `s_m_x_aa_armoredswat_00` | 2757075185 | yes |
| SWAT L | `s_m_x_aa_lightarmoredswat_00` | 2757075185 | yes |
| Police F | `s_f_x_vb_policeambient_00` | 180594622 | yes |
| Police M | `s_m_x_vb_policeambient_00` | 180594622 | yes |
| Security | `g_m_m_penthouse_security_01` | 617424559 | no |

The assigned sides did not erase those distinctions. The numbers are opaque IDs. They cannot tell us whether a personality caused a stall. In the two-person trials, Police had zero verified armour. SWAT and Security had 25. Placement order, role, cover, time of day, weather, target choice and casualty timing varied. A later trace can identify a variant directly, but an older role label cannot. Keep the same-law guard and the existing roster. The evidence does not justify a personality override or replacing Police.

## Controller and diagnostics

* `52b7de9` records first shots, ammo declines and health changes for each contact. The optional private capture adds role and model variant, personality ID and cop classification. The reader still handles earlier captures. A dropped visible engagement can receive one early retry after repeated observations. Another early retry needs actual firing or ammo activity. A sustained hidden manual assignment can yield to an eligible, visible alternative. Hurt soldiers get an earlier check. Normal retries retain their backoff.
* `a608591` uses live headcount to budget extra checks in late fights. A silent, stationary automatic engagement can get a bounded retry after prior fire. For prolonged lost sight at 8–35 m, a mobile soldier with a previous retry or observed activity can attempt one short lateral walk per contact. An available visible alternative takes priority. The controller verifies the native target or explicit emptiness twice, checks posture, ammunition, terrain, nearby pedestrians and vehicles, and limits the step to 4.5 m. The original opponent remains assigned during the step. Sight, arrival, a blocked path or three seconds ends the attempt on the next safe check. The walk uses the normal navigation task. It does not teleport or fire through cover.
* `54f89e5` compares the elevations of the two ground surfaces. The previous check compared the destination surface to the ped origin roughly a metre higher, enough to reject level pavement. The exact reason for each earlier rejection was unrecorded. Small-contact logs now distinguish surface, navigation, offset, occupancy and read failures. The private recorder flags a rejected response check once per contact.
* `633b97f` checks surface height, water and slope at the exact navigation-adjusted endpoint, rechecks the vehicle handle as well as the on-foot state before resuming, and preserves Return Fire observation during the step. Diagnostics separate the three injury checks and distinguish unknowns.
* Stop, Hold, fire restrictions, garrison, vehicles, navigation orders, protected responders, unsafe footing, ownership, injury and diplomacy keep their existing authority. This work leaves model selection, relationship groups, personalities, health, damage and accuracy unchanged. It never forces a shot.

## Offline verification

353 Luau groups and 13 Python tests passed on `5328fd1`. Strict VISE checked 29 source and experiment scripts and 26 installed scripts with zero errors or warnings. All 454 installed files matched. The saved squad library matched its original digest.

The 47 m post-burst replay sets the PD-90 contact band and delays the ordinary review so it cannot satisfy the test accidentally. The early controller issued its retry after 0.70, 0.83 and 1.22 s at 10, 30 and 60 Hz respectively. The 18-record replay kept 16 casualties on the roster with two active survivors. A separate 34-actor fixture reached all 17 hidden assignments. Other tests exercised cancellation, replacement, stale targets, death, truce, busy and missing reads, wrong floors, unavailable navigation, slope, water, collision and occupancy. The paired 40v40 simulation preserved dispatch and write counts with tracing on and off. These tests measure controller decisions, not native marksmanship.

## Frame times and remaining tests

The independent observer sampled the game-window frame readout about every two seconds during each battle. In the same high overhead view, the medians and sample p95 were 16.8 / 17.0 ms for capture 43 (34 readings), 16.8 / 17.0 for 44 (31), 16.8 / 16.9 for 45 (43), 16.7 / 16.9 for 46 (28) and 16.7 / 16.7 for 47 (86). The failed retry trial 48 included a zoom and measured 17.6 / 21.6 ms (50). Capture 40 measured 21.4 / 21.8 ms (108) in different conditions. No comparable frame series was collected for 39. These are sampled title readings, not a per-frame profiler or evidence of an FPS improvement. Camera changes, lighting and traffic limit comparisons. Startup hitches around 76–80 ms appeared on several F2 entries with asset loading.

**Partial.** Keep Attack Move available. Avoid using additional task resets as the primary fix. The same symptom was recorded with explicit Attack on Red, and the attempts to move sideways have yet to demonstrate a verified useful step in a live firefight. The earlier comparison did not make both sides explicitly attack after ordinary movement. For the next comparison, keep camera height, roster, neutral approach, contact distance and activation timing fixed. Compare both sides receiving explicit attacks against automatic acquisition and reciprocal Attack Move. Record initial spacing, first sight, matched target, first firing or ammo use, post-hit inactivity, route resumption, actual movement and cleanup. Include naturally depleted survivors. Keep profile and injury data as observations only.
