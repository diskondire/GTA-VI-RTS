# GTA-RTS Phase 5 — owner-approved design source handoff

**Design approved. Runtime integrated on [`e25def5`](https://github.com/diskondire/GTA-VI-RTS/commit/e25def53a70fe42a0ac7eb6b295418726ebe9382) on `develop/experiment-03`.** See [focused verification](../../testing/phase-5-carbon.md) for native evidence and outstanding owner acceptance.

## Exact owner-approved reference artifact

- [GTA_RTS_Carbon_Compact_Orders.html](GTA_RTS_Carbon_Compact_Orders.html) was copied unchanged from the approved attachment.
- **544064 bytes** with SHA-256 `f8ff901c2674956d39ef806f7091061cdb91993f53a9d4b7907ab693ca167e31`.
- [`b3813ac`](https://github.com/diskondire/GTA-VI-RTS/commit/b3813ac98ee5350c1376c05ab9c00792cde0ef08) published the reference before integration. The GitHub blob is `f62db793bf2eaae8ac4c26b85fe66984a928c371`. The older bottom-left HTML is historical.
- Keep the directory's byte-preservation rule. The font builder verifies the file digest before extracting the two embedded Inter faces. See the [OFL notice](../../../native/inter-OFL.txt).

## Integration record

1. [`b6deb32`](../../testing/integrated-milestone.md) supplied the running Phase 2 controls, templates, safe entity checks and gameplay baseline. A regression exercised contextual Move, Attack and Shift+left-click queuing on that implementation before the dedicated buttons were removed.
2. [`1000242`](https://github.com/diskondire/GTA-VI-RTS/commit/1000242bfe570d581a84b663d34fd8fdd2f86350) integrated the HUD and input paths. The HTML supplies visual guidance and font payloads. The Luau handlers still own simulation, persistence and cleanup.
3. `e25def5` fixed held presets across Help dismissal, moved the Vehicle popup clear of the heading, separated chart labels from the reticle and bounded marker cost. Keep both atlases, their metadata, the overlay cells and the entry script together.
4. Before further work, check the [handoff](../../../HANDOFF.md), [controls](../../../README.md), [roadmap](../../roadmap/rts-core-and-stability.md) and [Phase 5 evidence](../../testing/phase-5-carbon.md). Preserve any independent changes to HUD, input or artwork. Keep the rollback and squad data intact. Never reload during an encounter or pending cleanup.

## Design — locked

- Carbon neutrals, **Inter throughout**, 310px bottom-left upward-opening faction/sidebar + two-column catalogue, nav Menu / Units / Map / Teams.
- Compact command teams at top right, roster management inside Teams, GOH-inspired active-team control group badges bottom centre.
- The bottom-right dock spans 416 reference pixels with a valid selection. Its 4 × 3 grid uses 36px-high buttons and 2px gaps. Without a selection the information pane closes and the orders stay disabled at the same right edge.
- The rows contain Attack Move, Stop, Hold Position and Patrol, then Garrison, Seek & Destroy, Follow Camera and Formation, then Vehicle, Fire Cycle, Group and Split. Seek and Fire are disabled in the installed reference. The [P2B candidate](../../testing/p2b-orders.md) exercises them offline using the original artwork and grid. Hold Position retains its existing combat rules.
- Combat uses red, Hold and Garrison green, movement blue, Stop amber, camera and vehicles cyan, and organisation violet. Disabled commands are grey. Team colours remain independent.
- Ctrl+1–9 assigns, Shift+1–9 recalls, Ctrl+Shift+1–9 clears. Plain digits retain field functions. Group and Split edit control-group membership. G and Shift+G form and disband physical squads.
- Preserve existing contextual controls, shift queue, command team isolation, lifecycle, map data, deployments and persistence.
- No speculative game launch, release, merge to main, or native acceptance claim.

Carbon acceptance is pending. The owner authorized separate offline vehicle and objective prototypes. Keep them out of the runtime and approved layout.
