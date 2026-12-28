# Carbon Compact Orders verification

**28 December 2026, Singapore · single player 1.0.2.1 · VISE 1.0.0 · RTS Pointer 0.4.0**

The installed revision is [`e25def5`](https://github.com/diskondire/GTA-VI-RTS/commit/e25def53a70fe42a0ac7eb6b295418726ebe9382) on `develop/experiment-03`. The owner-approved [design](../ui-preview/phase-5-bottom-left/GTA_RTS_Carbon_Compact_Orders.html) was published at [`b3813ac`](https://github.com/diskondire/GTA-VI-RTS/commit/b3813ac98ee5350c1376c05ab9c00792cde0ef08) and verified on GitHub before implementation. The attachment and Git blob both contain 544064 bytes with SHA-256 `f8ff901c2674956d39ef806f7091061cdb91993f53a9d4b7907ab693ca167e31`.

This was a focused UI pass. The [Phase 2 record](integrated-milestone.md) remains the evidence for the earlier continuous session, live 40v40 comparison, city and transport limitations. Those tests were not repeated here.

## Builds and checks

| Revision | Regression groups passed | Strict VISE | Installed files checked | Test role |
|---|---:|---|---:|---|
| [`b6deb32`](https://github.com/diskondire/GTA-VI-RTS/commit/b6deb327afb1b2a60b88ccb3cfcd36f39fe3fe6b) | 233 | 20 scripts clean | 68 | Phase 2 baseline. Captured rollback and matched idle view. |
| [`1000242`](https://github.com/diskondire/GTA-VI-RTS/commit/1000242bfe570d581a84b663d34fd8fdd2f86350) | 239 | 22 scripts clean | 439 | First Carbon pass, 1,473 atlas cells. |
| `e25def5` | 240 | 22 scripts clean | 439 | Corrected input, popups, map labels and marker budget. 1,493 cells. |

* **Contextual input before removing buttons.** Adding a parity case to the unchanged `b6deb32` runtime produced 234 passing groups. It verified right-click Move, Shift+left-click queue, right-click hostile Attack and the selected recipients. Physical squads and shortcut groups use different handlers. See the [player guide](../../README.md#command-selected-troops).
* **Repeatable checks.** Run `node tests/check.mjs` with luau-web 1.5.1 and `tests/carbon-assets.ps1` from the repository. Run the local VISE validator with `--strict --check` on the entry script and every RTS Luau module beside the existing UI kit. Both Carbon exports and their installed scripts passed with zero errors and warnings. Hash checks covered the corresponding installed files.
* **Artwork.** Rebuilding with `native/build-hud.ps1` reproduced 416 PNGs and the metadata byte for byte. The separate survey chart was unchanged. All 46 original icons match the Phase 2 files. All 414 standalone images matched decoded atlas pixels. A separate rectangle check found 1,224 symbol cells and 269 panel cells within their 2048 × 2048 textures, without overlaps. Inter came from the approved file. See the [licence](../../native/inter-OFL.txt).
* **Layout.** The Luau tests exercised both drawing paths at 1280 × 720, 1920 × 1080, 2560 × 1440 and 3440 × 1440. Actual sprite draw commands were also composed offline at 720p and 1080p to inspect label fit, including 12-character names and nine shields. Tests covered the 310px catalogue, 416px selection dock, command states, editor and chart hit targets, wheel capture, hidden panels, dead or invalid selections and shifted labels. A crowded test with 96 actors and six shuttles retained all 102 body hit records and gave selected markers priority within an 88-piece allowance.
* **Feature parity.** Offline checks exercised both complete lineup lists, loadouts, saved squads, migration and failure paths, modal input, pending picks, order interruption, team isolation, empty-field guards and cleanup. Quick Battle and two-team Custom Battle cover 3, 5, 10, 20, 30 and 40 per side. Three- and four-team setups cover 3, 5 and 10. These are simulated native responses.

## Live checks

The same game process stayed open. Native visual coverage used the fixed 2560 × 1440 window and VISE game sprites. The baseline was clear and off at 11:44:50. Each script change waited for Field clear and RTS off. The game refused activation during idle-camera transitions and allowed it once the player was available on foot.

### First pass on `1000242` · 11:51:54–12:07:18

| Check | Observed result |
|---|---|
| Catalogue and map | Police search captured POL. Vehicles and loadout cancellation worked. Cycling the placement chip to Red left Blue in command. Pin Here, wheel zoom from 1× to 1.5×, panning, chart navigation and T worked. North Field and Meadow acquired ground in 0.36 s and 0.35 s. Set Field worked. |
| Deployment and orders | Collapsing the catalogue preserved armed placement. Saved Alpha Wedge appeared in 0.218 s for the first member and 0.293 s for all three. All three kits were confirmed by 1.020 s. Right-click Move and Shift+right-click queue produced three arrivals at each point. Seek and Fire stayed inert. |
| Selection and ownership | Group assigned Blue 1. Deselect and shield recall worked. Ctrl+9 duplicated the assignment. Split removed one selected soldier from both shortcuts, leaving two per shortcut and all three in the physical squad. Shift+9 recalled two, Ctrl+Shift+9 cleared it. Red 1 started empty. Roster selection, neutral diplomacy and separate Red 1 and Blue 1 recalls worked. Ctrl+click replaced Blue 1 with the full squad. A double-click centred the camera. |
| Command state | The Red Security member reached Attack Move, visited both Patrol endpoints and began a second circuit. Stop and Hold Position left the unit holding. Three Blue members reached Line formation. Follow engaged and released. The field cleared at 11:58:29. |
| Modules | Menu consumed a preset key. After restoring Enemy, Custom Battle staged four sides of three at Meadow using Alpha, Street crew, VIP escort and River patrol. All 12 became ready. Firing and damage occurred. Violet won. The owner took controls for part of this session, so the interrupted targeting trial is excluded. Field clear and exit were verified after control returned. |

A separate held-key case reproduced an unintended battle when Controls closed with H while 5 remained down. The correction latches held presets until release. The same revision moved Vehicle above the heading, cleared the chart reticle, clarified squad shortcuts and bounded marker work.

### Installed build `e25def5` · 12:10:23–12:16:39

| Check | Observed result |
|---|---|
| Input and persistence | Closing Controls with H while holding 5 left the field empty. After the script restart, Alpha retained Wedge and the three original kits. The draft name GX5M was cancelled with Esc, then the builder was cancelled. The saved library's SHA-256 matched the pre-install copy. |
| Travel and deployment | T opened the combined chart. North Field acquired ground in 0.35 s. The reticle cleared Set Field. Plain 0 placed a shuttle. Alpha's first member appeared in 0.250 s, all three in 0.341 s and all kits were confirmed by 1.022 s. |
| Vehicle and selection | The Vehicle popup cleared its heading. Board on the van marker resulted in verified seats −1, 0 and 1. The marker showed three, the inspector showed 3/6 and the shield changed to transport. Unload returned all three to foot. After deselection, Shift+1 recalled all three. |
| Route and cleanup | Move followed by Shift+left-click produced 3/3 arrivals at each of two destinations. One identity/deletion retry completed before Field clear. Further staging waited for cleanup. |
| Battles and attack | Meadow acquired ground in 0.36 s. Modules → Quick Battle staged Security 3v3. Three Blue troops accepted a right-click attack on Red #8 during combat. Plain 4 staged a second 3v3 after cleanup. All three accepted the attack on #14. Two Blue attackers used ammunition with #14 as their target within 0.80 s and 0.88 s. Both fights had damage and Red wins. Combat was already active, so damage to an explicitly designated target remains unconfirmed. |
| Groups and exit | Two Red survivors occupied all nine shortcuts simultaneously without a visible collision. Shift+9 followed by Move produced 2/2 arrivals. All nine slots recalled both soldiers and cleared individually. Group restored slot 1. Backspace reached Field clear at 12:16:24, then Shift+1 returned empty. Recentering released focus. End left RTS off after two camera checks at 12:16:39. The game remained open on foot. |

## HUD and frame time

The 360-piece limit applies to the game-sprite path. The following are offline counts. The peak tests include different menu states between revisions. Carbon's busiest case combined a 40v40 field, nine shields, long saved names, a notice and drag selection.

| Offline fixture | `b6deb32` | `1000242` | `e25def5` |
|---|---:|---:|---:|
| 5v5 default / selected | 184 / 234 | 106 / 126 | 106 / 126 |
| 40v40 selected | 303 | 199 | 199 |
| 40v40 damaged and dragging | 311 | 207 | 207 |
| 40v40 squad builder | 238 | 253 | 253 |
| Highest tested 20v20 / 40v40 | 311 / 357 | 213 / 316 | 213 / 316 |

Live measurements used 15 game-window counter samples per revision, roughly 1.05 s apart. Each used the default 34 m view at Starlet Motel with the field empty, Units open on All, and the same GPS state.

| Runtime and local time | Median FPS | Median frame time | Observed range | Median draws/frame |
|---|---:|---:|---:|---:|
| `b6deb32` 11:44 | 43 | 23.4 ms | 23.2–23.7 ms | 5,541 |
| `1000242` 11:52 | 43 | 23.1 ms | 22.6–23.3 ms | 5,522 |
| `e25def5` 12:10 | 44 | 22.9 ms | 22.7–23.3 ms | 5,018 |

Lighting, world activity and draw counts varied. This small idle sample cannot establish a speedup or combat frame time. The 600-tick reports for the two Carbon sessions (68 and 30 reports respectively) both reached 203/360 pieces with zero reported drops. No RTS errors or tick gaps were reported during these active intervals.

VISE recorded separate Luau hitches around reload and first opening. They were 105.1 ms and 103.0 ms on `1000242`, then 47.3 ms and 92.5 ms on `e25def5`. The first session also had 24.3 ms VISE Luau and 36.1 ms ViceHook warnings. Attribution is unresolved. Recheck the first opening on the next native pass.

## Remaining coverage

* **Pending.** Owner acceptance, another native resolution and the overlay-enabled game path. The available game window was fixed. Display settings were preserved. The sprite and overlay comparisons at other sizes were offline.
* **Deferred.** Fire Cycle and Seek & Destroy are grey and inert. Hold is Hold Position. The [roadmap](../roadmap/rts-core-and-stability.md) retains earlier limitations, including [issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1). Phase 3 follows Phase 5 acceptance. Phase 4 is deferred.

## Rollback

The private `rollback-b6deb32` matched all 69 checksums, including the unchanged pointer. Its sibling `phase5-e25def5-additions.sha256` records the 371 new files relative to that baseline. Earlier rollback sets remain intact.

1. Finish the encounter, request cleanup, wait for **Field clear**, exit RTS and confirm camera release. Close the game before restoring files. Never reload while cleanup is pending.
2. Verify the backup and installed file identities. Preserve any local differences before proceeding. Restore the 68 baseline script and artwork files. Leave the matching pointer unchanged.
3. Remove only matching additions in the private manifest, comprising 368 extra overlay PNGs, `rts_carbon.luau`, `rts_markers.luau` and `rts_panels.png`. Do not remove the containing directories.
4. Recheck the restored files against the backup. Preserve `scripts/.data/rts_mouse.json`, the UI kit, other mods, saves and settings.
