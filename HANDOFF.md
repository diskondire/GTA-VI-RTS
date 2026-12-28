# GTA VI RTS · Experiment 03 handoff

## Phase 4 · Focused single-player checkpoint · 28 December 2026

**Runtime installed and published** [`0eb2e80`](https://github.com/diskondire/GTA-VI-RTS/commit/0eb2e80d030cf778014d828515caa6b80da6e046) (`0eb2e80d030cf778014d828515caa6b80da6e046`) on `develop/phase-4-scenarios`. This documentation checkpoint follows the runtime without changing the installed files. No merge. Primary development stays at `d0af7ad304f4d30f184da348c48f9fcae5e0c2c1` and Phase 3 at `b29c548d0b7c13a89553264e4ca90ea53b61949d`. Earlier installation and hold statements below are historical. Scenario modules remain test-only.

* [Field report](docs/testing/area-live.md) separates the Carbon baseline, P2B and each Phase 4 trial. On P2B the observed checks included Hold fire, actual retaliation, Seek interruption and completion, transport cancellation, on-foot arrival and cleanup. A Return fire window also expired without a response.
* Under `0eb2e80` a mirrored close Attack Move had both soldiers acquire within 4.1 m and pass with full ammunition. Both arrived before the first ammunition decrease at 24.4 m. The incident detector missed the pass. A wider comparison had both spend ammunition before moving again. Preserve this distinction when evaluating the close-contact timing.
* `8b3a2eb` added opt-in Area trace reasons. `ca3fa41` corrected the search elevation and post footing checks. Three previously incomplete slopes finished. `0eb2e80` rechecks a marked physical entrance within the existing probe budget. Both the gas station and motel office failed the automatic interior navigation gate. Both allowed a verified manual entry and exit. Preserve the veto. Heading corrections and stationary movement mode were observed. A benefit for drift was not established.
* **Results.** 335 Luau groups, eight Python tests and 29 strict VISE files passed. The 454 installed RTS files and 26 strict runtime scripts were verified. In 40v40 all 80 were verified, 49 had observed firing or ammunition evidence and 16 of 16 survivors arrived and stopped. Median combat time was 24.3 ms per title sample versus 24.1 previously. No fresh endurance claim. Owner acceptance remains pending. City issue #1 remains open.
* **Last field.** After the office exit and repeat probe both soldiers recorded 0.00 m displacement on Stop. Backspace reached Field clear. Home released focus and End reached OFF in two cleanup attempts. Normal camera visible. Game left running. Saved squads matched the pre-test backup.
* **Rollback.** Preserve the private `rollback-e25def5` directory with its 439-file `SHA256SUMS.txt`, the staged manifests and the saved-library backup. Never reload with an encounter or cleanup pending. Stop and clear the field, wait for Field clear, release focus with Home and verify End, OFF and the normal camera. With the game closed, validate both manifests and the currently installed files. Restore only the backed-up RTS paths. Move the 15 newer manifest-only files aside only if each still matches the deployed digest. Stop on any unexpected change. Preserve the current squad library, VISE UI kit, atlas, other mods, saves and settings. Verify the restored hashes and strict validation before starting another session.

## Phase 4 · Stage D · Earlier offline checkpoint

The tested scripts and tests are [`38d2068ee6023761de67fc859a7ad1fc48ca3e79`](https://github.com/diskondire/GTA-VI-RTS/commit/38d2068ee6023761de67fc859a7ad1fc48ca3e79) on `develop/phase-4-scenarios`. This handoff accompanies the documentation checkpoint above it. The [Stage D record](docs/testing/area-posts.md) includes controls, SDK findings, costs and the native acceptance checklist. The candidate adds `rts_posts.luau` for a total of 26 runtime scripts. It changes no assets or file formats.

* **Implemented offline.** Area offers Face Outward, Fixed Post and Auto Garrison independently. All reset to off on opening. Auto Garrison attempts one verified entrance for one member of a settled group of two to five. Select the occupant alone for manual Exit through the original door. Stop cancels an automatic approach. Inspect any uncertain crossing.
* **Tested offline.** 330 Luau groups and eight Python tests passed. Strict VISE checked 29 files with zero errors or warnings. Peak mocked HUD use was 335/360. The quiet 40-soldier comparison rose from 29.98 to 32.62 mocked actor calls/tick with all options enabled. No native performance or behaviour acceptance.
* **Deferred.** Native guard tasks and persistent defensive areas lack verified task, target and restoration contracts. The pilot uses existing stationary movement. Actual orientation, path success, combat from rooms, interruption, frame times and cleanup remain pending owner authorization.
* **Hold and rollback.** The last verified installation `e25def53a70fe42a0ac7eb6b295418726ebe9382` was neither inspected nor changed. Leave RydeME testing undisturbed. No live work, merge or release. For an offline rollback use a separate worktree at `630d4944db5c9cacc5a2dc38a56ad71726bb0383`. No installed rollback is needed. P2B `d0af7ad`, Phase 3 `b29c548` and the separate scenario prototype remain independent.

## Phase 4 · Area orders A–C · Earlier offline checkpoint

On `develop/phase-4-scenarios` the owner authorized Stages A–C offline. The tested script and regression commit is [`d6eb6995328efa048e16a5a80169f3c702e28cd9`](https://github.com/diskondire/GTA-VI-RTS/commit/d6eb6995328efa048e16a5a80169f3c702e28cd9). Its parent `f8fc69a46983861f0b43a72cbe2abc3d48642fd1` is the research checkpoint before runtime changes. The [area test record](docs/testing/area-orders.md) covers controls, limitations, observed offline cost and native acceptance. The 25-script candidate adds `rts_area.luau` to this branch only. No asset or save format changes.

* **Implemented offline.** Squad Info → Area issues Establish Defence or Secure Area for one to five eligible soldiers. Two ground clicks set the centre and 10–25 m radius. Search uses alternating checkpoints and observed arrivals. It transitions to defence after a quiet watch. Cover ranking is a geometry heuristic. Garrison remains explicit.
* **Tested.** 315 Luau groups, eight Python tests, strict VISE on 25 runtime scripts and three experimental modules with zero errors or warnings. In the matched 40v40 fixture, area defence averaged 66.89 mocked actor calls/tick versus 51.57 for Hold. The popup and preview used 293 and 311 HUD pieces. These figures do not measure in-game performance.
* **Still isolated.** The [scenario prototype](docs/testing/phase-4-scenarios.md) at `4851b61d9dc7600fafc05f7c246515b98950af50` remains test-only. No objective control over tactical orders. No Phase 3 integration. P2B stays at `d0af7ad304f4d30f184da348c48f9fcae5e0c2c1`.
* **Hold.** Last verified installation `e25def53a70fe42a0ac7eb6b295418726ebe9382` was left untouched and uninspected. At the A–C checkpoint, live acceptance, installation, merging and Stage D were pending. Preserve RydeME priority. No installed rollback is needed. For an offline comparison use a separate worktree at `f8fc69a`. Before any future authorized install verify the actual installation, backups, idle state and Field clear. Never reload during an encounter or pending cleanup.

The following P2B handoff records the original baseline.

## P2B offline publication and development hold · 28 December 2026

**Development is paused for RydeME testing. Resume P2B live verification only with explicit owner authorization.** The published branch is `develop/experiment-03`. No game launch, input, reload, installation or live state check accompanied publication.

| Checkpoint | Exact revision |
| --- | --- |
| Last verified installed Carbon runtime, unchanged | `e25def53a70fe42a0ac7eb6b295418726ebe9382` |
| Previous published hold | `04ef1d726f846b0aee75e02e70bf172cc125a906` |
| Private capture and incident detection code | `cfb8b7be3ddf0a33da547f18f52277160f73c4be` |
| Combat recovery | `38770275e416777f417671322621c7eee8392fc3` |
| P2B implementation, tests and Carbon assets | `c99695ae6f78f1c17f6551d263651af3cc04058c` |
| Published P2B results and research | `a0939e32132dee612dc662ff9c3a591021572208` |

The handoff follows the research checkpoint without runtime changes. Phase 3 and 4 remain on the local-only branch `local/isolated-p3-p4` at `463d37b8e889d3eca51f9fb4dd7dbd6dd5e1748f`. Their source, tests and commits are excluded from this publication.

**Offline evidence.** The [P2B-only export](docs/testing/p2b-orders.md) passed 281 Luau groups, eight Python reader tests and strict VISE validation of 24 scripts with zero errors or warnings. Both atlases, 1,507 cells and 425 overlay files passed. Peak HUD usage was 316/360. The paired 40v40 replay produced 40 correct retaliation tasks and identical gameplay writes with tracing off and on. Mean mocked actor calls per tick were 57.87 and 68.20 respectively. These figures cannot establish game frame time, native fire, damage or pathfinding.

**Known limits.** Hold fire controls RTS tasks. The engine may act independently. Return fire can miss short bursts or unmatched targets. Seek boundaries take effect on staggered observations. The original walk-past incident remains unconfirmed. The Police/SWAT guard handles conflicts without establishing police-only firing. Issue #1, long-range consistency and Parked Car remain open. [Automatic passenger fire](docs/research/automatic-passenger-fire.md) remains research only because argument types, seat behaviour and cancellation are unverified.

### Focused live acceptance after authorization only

1. Confirm the actual installed revision, rollback checksums, saved squads, RTS off and Field clear before any change. A later owner exit lacked Field clear evidence. Never reload during an encounter or pending cleanup. Preserve the installed reference and all unrelated files.
2. Compare the same clear and obstructed scene against `e25def5`. Check opposing Attack Move crossings, first observed shots, same-weapon ammo changes, matching targets, post-contact movement and order recovery. Verify deliberate silence, unrelated gunfire, valid retaliation, five-second expiry, mixed selections and team isolation with the [private recorder](docs/testing/combat-telemetry.md).
3. Observe actual Seek movement through the slot and flanks, visible engagement, blocked ground, corridor and time limits, final Stop, cancellation and replacement. Check Patrol and queues, boarding, unloading and post-exit movement.
4. Confirm Carbon controls and owner acceptance. Compare frame time with tracing off and on. Confirm Field clear, restored gameplay camera, released streaming focus and RTS off. Record failures against the exact build. Keep raw captures private.

No rollback is needed for this publication. The older rollback procedure below is historical and targets the pre-Carbon build. Preserve `e25def5` as the live baseline.

## Earlier offline combat work · 28 December 2026

**This earlier pass covered local combat telemetry, incident detection and offline firefight improvements.** Keep game changes, live testing and publication on hold. Leave RydeME Partner, saves, settings, squads, unrelated mods and rollback packages untouched.

* The last installed runtime remains `e25def53a70fe42a0ac7eb6b295418726ebe9382`. The previous published hold checkpoint was [`04ef1d7`](https://github.com/diskondire/GTA-VI-RTS/commit/04ef1d726f846b0aee75e02e70bf172cc125a906). There was no installation, live state check, reload, push or game input in this pass.
* Local recorder checkpoint `cfb8b7b` and [offline combat results](docs/testing/combat-telemetry.md) cover the optional Ctrl+Shift+B capture and the local reader. Candidate **`38770275e416777f417671322621c7eee8392fc3`** includes the combat changes and refined sampling. The exact offline export passed 263 Luau groups, seven reader tests and strict VISE checks of 23 scripts.
* The candidate searches beyond blocked contacts, keeps firing and reload activity through brief occlusion, preserves attacking routes during an active fight and checks for dropped close-range tasks. The simulated crossing improved. Live firing, damage, pathing, frame time and owner acceptance remain unverified. Fire Cycle and Seek & Destroy were still disabled at that checkpoint.
* A later log review showed focus released and RTS off for a subsequent owner session. That exit had no corresponding Field clear entry. Entity cleanup for that later exit is unconfirmed. Verify it separately before any future authorized reload. No live rollback is needed for local-only work.

## Original development hold · 28 December 2026

**The owner paused development for RydeME Partner testing.** The original closeout is recorded below. The limited offline authorization above leaves the live hold in effect.

* **Installed runtime** is `e25def53a70fe42a0ac7eb6b295418726ebe9382`. All 439 installed files matched its verified export at closeout.
* **Published Phase 5 checkpoint** is [`d85a0b35d5ffcb621f15b047d8bbef05d35c920c`](https://github.com/diskondire/GTA-VI-RTS/commit/d85a0b35d5ffcb621f15b047d8bbef05d35c920c). The hold adds only this handoff. No uncommitted development work or temporary RTS diagnostic scripts remained.
* **Exit at the original hold checkpoint** confirmed Field clear, gameplay camera restored after two cleanup checks, streaming focus released and RTS off. The game was responsive at closeout.
* **Open items** include owner acceptance, native coverage beyond the 2560 × 1440 sprite path, the 92.5 ms opening hitch and damage attribution for directed Attack. Issue #1, Police/SWAT friendliness, long-range consistency and vehicle limitations remain open as documented below.
* **Rollback after authorization only.** With Field clear, RTS off and the game closed, verify the private `rollback-b6deb32` checksums and restore its 68 runtime files. Remove only the 371 matching additions listed in `phase5-e25def5-additions.sha256`. Preserve the pointer, saved squads, settings, saves, backup sets and all other mods.

The owner's next-session order supersedes earlier sequencing in the roadmap.

1. Owner acceptance of Carbon Compact Orders.
2. P2B — Fire Cycle and Seek & Destroy.
3. P3 — Vehicle Expansion.
4. P4 — Scenario Editor.

## Installed development build · Phase 5 · 28 December 2026, Singapore

**[Carbon Compact Orders `e25def5`](https://github.com/diskondire/GTA-VI-RTS/commit/e25def53a70fe42a0ac7eb6b295418726ebe9382)** is installed from `develop/experiment-03` over the verified Phase 2 runtime `b6deb32`. The [approved HTML](docs/ui-preview/phase-5-bottom-left/GTA_RTS_Carbon_Compact_Orders.html) was published unchanged at `b3813ac` and verified on GitHub before integration. See the [design handoff](docs/ui-preview/phase-5-bottom-left/CODEX_PHASE5_HANDOFF.md), [controls](README.md#command-selected-troops) and [focused test record](docs/testing/phase-5-carbon.md).

* **Runtime.** Keep the entry script, Luau modules, two packed textures, chart and standalone overlay images together. All 439 installed files matched the tested export. RTS Pointer 0.4.0 and the saved squad library were unchanged. The final build passed 240 regression groups and strict VISE validation of 22 scripts. The asset check covered 1,493 cells and 414 overlay images.
* **Interface.** Use Menu / Units / Map / Teams. Units opens the catalogue, Modules contains Quick Battle and Custom Battle, and Teams contains the roster and diplomacy. The upper-right team selects whose units to command. The placement chip and faction sidebar remain independent.
* **Orders.** Right-click terrain to Move or an eligible enemy to Attack. Shift-click open terrain to queue. Ctrl+1–9 assigns, Shift+1–9 recalls and Ctrl+Shift+1–9 clears a shortcut for the active team. Plain digits keep their field functions. Group and Split edit shortcuts. G and Shift+G manage physical squads. Hold is Hold Position. Fire Cycle and Seek & Destroy stay disabled.
* **Verification.** The first live pass on `1000242` covered team isolation, Patrol, formation and a four-side Custom Battle. On `e25def5`, the original Alpha Wedge reloaded and deployed, boarded, unloaded and reached both queued points with all three members. Quick Battle, contextual attacks, all nine shortcuts and cleanup were exercised. The game HUD peaked at 203/360 in sampled reports, with zero drops. At 12:16:39 SGT the field was clear, streaming focus released and RTS off after two camera checks. The game stayed open.
* **Remaining.** Other sizes and the overlay were checked offline. See the development hold above for the current priorities.

**Return to Phase 2.** The private `rollback-b6deb32` passed 69 SHA-256 checks including the unchanged pointer. Follow the [rollback procedure](docs/testing/phase-5-carbon.md#rollback) with the matching `phase5-e25def5-additions.sha256` beside it. Never reload during combat or pending cleanup. Preserve `scripts/.data/rts_mouse.json`, saves, settings, the UI kit and unrelated mods.

## Previous Phase 2 baseline · 28 December 2026, Singapore

**[`b6deb32`](https://github.com/diskondire/GTA-VI-RTS/commit/b6deb327afb1b2a60b88ccb3cfcd36f39fe3fe6b) on `develop/experiment-03`** integrates the Phase 2 controls with stability baseline `04e53fd`. The [integrated test record](docs/testing/integrated-milestone.md) separates live results, offline coverage and failed checks. All 68 installed files matched the tested Git index. The final export passed 233 regression groups and strict validation of 20 scripts.

* **Controls.** X stops. Z starts Patrol. Shift-click ground to append up to eight destinations including the active one. Ctrl+1–9 assigns a selection for the command team, Shift+1–9 recalls it and Ctrl+Shift+1–9 clears it. See [controls and order behaviour](README.md#command-selected-troops). Keep the placement team, catalogue filter and field selection separate.
* **Persistence.** The builder supports nine named slots. Alpha's original Wedge and three individual kits were saved, read from disk after a VISE script restart and deployed twice. Keep `scripts/.data/rts_mouse.json` through upgrades and rollback. The game process stayed open.
* **Live results.** One uninterrupted 31 min 18 s run included four battles, reinforcements, transport and eight field cleanups. The separate Meadow 40v40 finished with 15/15 fresh arrivals. Median sampled frame time in combat was 24.1 ms versus 25.0 ms on `112e73c`. Sampled p95 was 32.1 versus 31.1 ms. Neither run reported dropped HUD pieces.
* **Open results.** [Issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1) remains open. One overhead soldier stalled, was unavailable for two orders and then fell. Both remaining troops reached a fresh Move. In the shallow view all six survivors reached both queued points. The [borrowed-car drive](docs/testing/integrated-milestone.md#transport) failed after a safe passenger split. Both soldiers recovered on foot. There was no observed stationary retry.
* **Exit.** At 10:48:34 SGT the field was clear, streaming focus released and RTS off after two camera checks. The original game remained running. The private observer was stopped. No diagnostic scripts remain installed.

**Earlier Phase 1 rollback from Phase 2 only.** The private `rollback-04e53fd` and original `rollback-112e73c` each passed all 66 SHA-256 checks including the unchanged pointer. Wait for Field clear and RTS off. With the game closed, restore the matching 65 files and remove only the three added libraries `rts_groups.luau`, `rts_orders.luau` and `rts_templates.luau` from `scripts/lib` after verifying their identities. Keep the squad data, pointer, UI kit, unrelated mods, settings and saves intact.

**Scope at the Phase 2 checkpoint.** The [roadmap](docs/roadmap/rts-core-and-stability.md) defers wider transport cases, positive Parked Car, native law-only combat, long-range tuning and the original camera path. Keep the existing player and streaming architecture.

## Earlier stability baseline · 28 December 2026, Singapore

**[Phase 1 checkpoint](docs/testing/phase-1.md) · runtime `04e53fd`** installed on 28 December. The tested Git index matched all 65 installed files. All 201 regression groups and strict validation of 17 scripts passed. At 09:27 SGT the original game remained open and responsive, with Field clear, player at home, focus released and RTS off. The original session-only Alpha recipe was restored and checked. No temporary probes remain installed.

**Handling the Police/SWAT combat conflict.** The game can classify two opposing officers as friendly despite hostile RTS relationships. The editor flags this case and checks other contacts. At Meadow Red and Blue each reached 3/3 fresh Move destinations. Adding Security produced confirmed fire or ammunition use from all 12 soldiers. A pure Police/SWAT matchup can still remain undecided. [Field evidence](docs/testing/field-measurements.md) covers both the failed trials and the handling change.

**Keep the actual player at home.** [The focused comparison](docs/research/player-streaming.md) found no extra successful placements from moving the player. Both variants failed player safety checks with the distant camera. The local experimental branch `experiment/issue-1-player-streaming` ends at `d45f25b` (202 groups, 18 strict). Its module and the independent observer were removed. Any integration requires owner approval.

[Issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1) remains open. The original camera path is unknown. On `e1d0dea` the two overhead and two distant survivors all reached fresh street orders. Individuals and groups deployed after both battles. See [city recovery](docs/testing/city-recovery.md).

**Revised priorities and essential retest.** At 09:53 SGT the [essential checks on `04e53fd`](docs/testing/phase-1.md) passed. U cancelled a queued drive. After a stuck passenger retried a spare seat and split off, the confirmed driver departed once. Both arrived on individual orders. Shallow city placement recovered in 0.15 s and a Move in 0.25 s with 3/3 arrivals. Field clear, focus released, RTS off, game running.

## Earlier development checkpoint · 28 December 2026, Singapore

The preceding runtime was [112e73c](https://github.com/diskondire/GTA-VI-RTS/commit/112e73c75f156ce8d938e69a1a375c0cc8744ef3) on the [development branch](https://github.com/diskondire/GTA-VI-RTS/tree/develop/experiment-03). It included the expanded catalogue, squad builder and battle selectors. All 65 installed files matched at intake. See the [controls and installation guide](README.md), [catalogue reference](docs/ui-preview/compact-catalogue/README.md) and [earlier experiments](docs/testing/earlier-experiments.md).

The following sections describe the earlier installation. The current controls, on-disk squad library and rollback are recorded at the top.

### Changes on the earlier build

* The [compact catalogue](docs/ui-preview/compact-catalogue/README.md) implements Units, Groups, Modules, roster filters, search, kit details, a separate destination and an explicit placement button. Choosing Police or Mafia filters available roles. Blue, Red, Green and Violet determine ownership and diplomacy. The lower-left dock combines selection, status and supported orders in this earlier runtime. The alternative minimap and older large command grid remain cancelled; the later compact bottom-right Phase 5 dock is separately selected above.
* Seven faction collections plus All factions cover 12 roles and 15 built-in groups. Build edits a copy with two to five members, individual kits and four formations. Saving or replacing Alpha, Bravo or Charlie leaves deployed actors unchanged. Ordinary deployment reports the verified kit count when it falls short. Modules can fill Blue and Red with independent repeating preset or saved rosters. The number keys and Battles menu still use team loadouts.
* Team selection uses comma and period. Alt and Tab already have runner bindings. Use T for the RTS chart, M for GTA's native map and O to fly to a mark or GPS waypoint. R returns from the native map on the tested layout. Keyboard search, menus, held keys, pointer wheel and cancelled picks have separate checks. Restore the panels or release follow before attempting a reset in score-only view.
* Move and deployment can request collision at the original remote destination for up to 2.4 seconds. Home, a replacement order or reset cancels the wait. Ground and identity checks remain mandatory. Manual groups keep fixed slots, sequential ground checks and up to five overlapping tracked requests with separate kit work. Presets still stage sequentially on a clear field.
* Combat favours visible contacts. Hold defends without following the target. Attack Move keeps the original slot through contact. Automatic mobile fighters can make up to three short attempts to recover a dropped, quiet pursuit on validated ground. That fallback excludes manual targets, Hold, Garrison, ordered movement, passengers and street combat. Riflemen can try a closer final approach when the first contact failed. GTA decides sight, firing and damage.
* Garrison spreads exits across the doorway and checks exterior clearance. Transport waits for the actual driver and exact passenger reads. Verified grouped overflow and a timed-out passenger safely on foot can split once, letting the verified crew use its queued drive. A contradictory vehicle reading suspends the affected unit. Unknown vehicles are never adopted.
* Every outstanding tracked request retains its own ledger entry. A pending cleanup can outlive camera shutdown. Wait for Field clear. Never hot-reload, switch saves or remove scripts with an encounter or cleanup pending. After a stall, each new End press allows one more normal exit attempt for a verified live rider in a stopped vehicle. The automatic cleanup budget stays bounded. Unverified occupants and identity conflicts stay protected even if cleanup cannot finish.

### Verification on earlier builds

* **Offline.** 174 groups passed with the repository runner and the existing luau-web 1.5.1 installation. The local VISE strict validator checked all 17 Luau files in staging and in the game, with no warnings or errors. The final atlas had 555 non-overlapping cells and 46 matching overlay icons. Cases include collision loss, order cancellation, model reuse, out-of-order and late results, partial failure, repeated exit failure, foreign occupants, route replacement, dropped combat tasks and HUD input. The mock does not establish native AI or graphics behaviour.
* **Live on `112e73c`.** Meadow 5v5 used a saved Alpha against River crew. Red won. At **40v40**, Trail patrol and River crew filled all 80 slots in the expected order. Blue won. Seven survivors and three new reinforcements completed two new moves. The peak reported in the 40v40 trial was 280 HUD pieces with zero drops. A deliberately unsupported armor request showed two verified kits for three deployed soldiers.
* **Catalogue trials on `0a81111` and `18d430e`.** All ten new presets deployed and verified 31 kits in total. Saved Wedge, Column and Line deployments, replacement confirmation, search and F2 reuse were exercised. Two of five armor and equipment combinations failed the first Wedge readback. The same weapons with stock armor for those two models verified five of five.
* **Live on `8fa2b70`.** Meadow 5v5 and **40v40** both ended in Red wins. All 12 survivors of the larger battle completed a new Move and five more Security deployed. The peak reported during that trial was 295 pieces and zero drops. A North Field shuttle carried four and then six. One extra soldier split off. Six unloaded, all seven arrived on foot, and a later reset with three seated cleared after a retry. A 90.4 m night duel produced confirmed fire and damage from one side after the new approach. No shot was confirmed from the other. In a third city trial both teams fired, an Attack Move broke a standoff and both Red survivors completed new orders. An individual and a fresh group deployed, then another full group placed after reset.
* **Live on earlier builds in this session.** Two post-fight recovery runs at the city waypoint, Attack Move resumption, Hold, ordinary Move and all six primary weapons with and without a shuttle screen on `c004209`. Occupied takeover, a blocked passenger, cancellation, queued drive and fresh foot orders on `ae72e31`. Five confirmed entries and exits and Room View on `eb60f95`. Chart, native map and restored GPS on `24c8ad8`. A truck with two usable seats, manual attack and a four-team truce on `45a620f`. The [measurement record](docs/testing/field-measurements.md) separates these trials.
* **Limits.** The original streaming fault did not recur. Its trigger, the reason for the earlier Move failures and any impact on ambient NPCs remain unknown. Native fire depends on sight and AI. Some vehicle routes failed and unloaded. The strict Parked Car command rejected the tested candidates. A final read-only survey at three sites found no eligible car. A successful Hijack of a parked car is a distinct case. Foreign occupant changes mid-trip, recovery after three failed exit attempts and transient overflow uncertainty have offline coverage. A persistent ambiguous read can leave a soldier grouped or keep cleanup pending.

### Historical installation and rollback

The single-player session used GTA VI 1.0.2.1, VISE 1.0.0 with 6,829 verified handlers and the existing RTS Pointer 0.4.0. The game was already running. The pointer and bundled UI kit were kept in place. A private backup of the incoming installation matches `a28f97e` allowing line endings. Restore its complete set of 16 Luau files and two PNGs only with the field clear and RTS off, preferably with the game closed. Keep unrelated files intact. The 46 newer overlay icons were absent in that initial build. The preceding installed runtime was `18d430e` with the builder. For the last build before the roster expansion, use `8fa2b70`. Both have 65 files. Restore a complete matching atlas, metadata, scripts and icons together.

### Earlier end state · 03:23 SGT

Input stopped with controls released. Backspace confirmed Field clear. Home cleared streaming focus. End restored the camera and reported RTS OFF on the second cleanup check. The previously running game remained open. No active diagnostic helpers or pending owned entities were reported. All local runtime files were compared with the installed set after testing. The last test left one example squad in Alpha in the running script. It uses Trail ranger with Duke 556, SWAT with PD-90 and 25% armor, and Police with K17. It can be replaced or cleared by the next script reload. No squad was written to disk.

During earlier testing, overlapping map bindings let a click change the existing GPS waypoint. A conditional restore and a subsequent native readback confirmed the original coordinates (1796.16, 146.60, 2.12). The temporary restore script and both read-only transport probes were removed. No manual save or settings changes were made. The existing Ober mod logged automatic statistics saves during gameplay.
