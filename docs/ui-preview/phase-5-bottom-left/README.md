# Phase 5 UI — Carbon Compact Orders (final approved baseline)

**Owner-approved design, 28 December 2026.** Integrated and installed on `e25def5` on `develop/experiment-03`. [Focused verification](../../testing/phase-5-carbon.md) distinguishes tests, native coverage and limits. Owner acceptance remains open. See [Phase 5 in the roadmap](../../roadmap/rts-core-and-stability.md#phase-5--ui-refinement-and-persistence).

Start with the [integration handoff](CODEX_PHASE5_HANDOFF.md) and [current controls](../../../README.md).

## Final owner-approved baseline — Carbon Compact Orders (28 December 2026)

Open the unchanged [Carbon Compact Orders HTML](GTA_RTS_Carbon_Compact_Orders.html) locally for the approved design. Its 544064 bytes have SHA-256 `f8ff901c2674956d39ef806f7091061cdb91993f53a9d4b7907ab693ca167e31`. The HTML demonstrates interactions. Luau and the VISE storage API provide the game behaviour.

- Carbon neutral graphite palette, Inter throughout and original GTA-RTS production icons. The team colours remain Blue, Red, Green and Violet.
- Preserve the 310px bottom-left upward-opening catalogue with faction sidebar and two-column cards, Menu/Units/Map/Teams navigation, compact upper-right command teams, no coordinates or Zoom/Step controls.
- Roster management is in Teams. The active team's populated control groups appear as shields at bottom centre, with number, type, headcount, health and selection. Click to recall, double-click to centre and Ctrl+click to replace. Ctrl+1–9 assigns, Shift+1–9 recalls and Ctrl+Shift+1–9 clears. Plain digits preserve placement, command and staging. Group assigns the first free slot and Split removes selected members from assignments. G and Shift+G manage physical squads.
- Bottom-right Squad Info sits to the left of Orders. The combined dock is 416px wide with a 4 × 3 grid, 36px-high buttons and 2px gaps. An empty or invalid selection hides the inspector and disables the grid.
- Rows contain Attack Move, Stop, Hold Position and Patrol, then Garrison, Seek & Destroy, Camera Follow and Formation, then Vehicle, Fire Cycle, Group and Split. Right-click handles Move and hostile Attack. Shift+left-click on empty terrain appends a waypoint. Shift+right-click remains available.
- Fire Cycle and Seek & Destroy are grey and disabled on `e25def5`. The [offline P2B implementation](../../testing/p2b-orders.md) activates them for eligible infantry. Fire at will, Hold fire, Return fire and Mixed use the approved states. Hold remains Hold Position.
- Combat uses red #ff8582, Hold and Garrison green #8dd59c, movement blue #79bfff, Stop amber #edc27c, camera and vehicle cyan #7cd6d2, and formation and groups violet #bfa7f0. The design pairs white labels with tinted icons and thin bottom accents. Hover and armed states deepen the tint. Disabled buttons are grey. Team colours remain independent.
- Minimalist markers use a team dot or transport symbol, unpadded count, selected brackets and conditional health. Labels separate within a bounded set of offsets. Each painted marker follows its displayed click region. Actor body and vehicle hit records remain separate.

## Historical prototype reference

For the earlier layout only, open [GTA_RTS_Future_State_UI_Bottom_Left.html](GTA_RTS_Future_State_UI_Bottom_Left.html) in a browser after downloading it. It is self-contained and includes the interactive prototype, feature index and design notes. It is a browser simulation, with no connection to GTA, VISE or native AI.

This is the smaller **bottom-left** option selected after the two-position comparison. It combines catalogue **02 Card Grid** and **04 Faction Browser**. The upper-left variant and earlier right-hand catalogue are comparison history, not the implementation target. Retain the other selected Layout 01 arrangements.

## Layout reference

CSS dimensions below are proportions and spacing references. Validate actual native scaling and legibility in the Windows/VISE renderer.

| Element | Reference layout |
|---|---|
| Catalogue | 310px wide; 12px from the desktop left/bottom edges; bottom header with content expanding upward |
| Catalogue contents | Units / Groups / Modules; search; Personnel / Vehicles where relevant; selected-entry details; separate placement team and explicit Place action |
| Faction/card area | 76px faction sidebar plus two card columns; cards at least 66px high with 18px icons; names and metadata wrap |
| Compact spacing | 32px minimum header; 5px catalogue-body padding/gaps; results scroll within a 198px maximum-height area |
| Modules | Hide the faction sidebar and use the full two-column card area |
| Teams | Upper-right compact cards; roster inside Teams; GOH-style groups bottom centre |
| Squad dock | Bottom-right; 416px reference width; 178px squad-information area to the left of orders |
| Orders | Compact 4 × 3 reference grid, 36px command height, 2px gaps; expose only implemented actions with valid availability states |
| No world selection | Hide squad information, retain disabled orders at the same right edge; dock contracts to orders-only width |
| Navigation | Menu / Units / Map / Teams |

On narrower desktop previews (761–920px), the catalogue rises above the measured command-dock height to avoid overlap. On phone-sized previews (760px or less), the HTML uses a stacked layout with the catalogue beneath the field. Production should preserve the selected desktop arrangement while fitting supported game resolutions, rather than copy phone preview CSS into the native HUD.

The bottom-left variant moves notifications clear of the catalogue. Preserve access to status messages without obscuring team controls, world selection or orders. Keep top-right coordinates and battlefield Zoom/Step buttons removed; retain the supported camera controls.

## Interaction contract

1. The catalogue header and top Units button toggle its content. Collapsing or reopening preserves tab, faction, search, selected entry, destination team, selected units, drafts and any armed action. These are visibility changes, not command cancellation.
2. An actual faction change preserves current runtime semantics: it cancels an armed placement and filters content without changing actor ownership, diplomacy or world selection.
3. Faction appearance and ownership remain separate. Police or Mafia chooses catalogue content; Blue, Red, Green or Violet chooses ownership. Keep the explicit placement action before a terrain click.
4. Squad information requires a valid world unit/squad selection. A catalogue-card selection alone must not reveal it. Empty, dead or stale selections must not leave usable commands bound to invalid actors.
5. Clearing world selection hides the information area and cancels an armed unit order without cancelling a separately armed catalogue placement or module action. Other teams' orders remain intact.
6. Preserve keyboard focus, scroll containment, held-key guards, HUD hiding/restoration and suppression of world clicks through UI. Do not copy illustrative HTML key bindings over verified runtime bindings.

## Navigation and feature boundaries

- **Map** combines the chart, regional and location shortcuts, Pin Here, Go to Pin, Scout, Set Field, Home, GPS and chart marks. T still opens the RTS chart. M still opens GTA's own map in the field or chart.
- **Modules → Quick Battle** exposes six standard two-team sizes. **Custom Battle** adds independent lineups for two to four sides, with at most ten troops per side on three or four teams. Existing empty-field and staging guards apply. **Menu → Developer Tools** holds stress presets and diagnostics.
- **Teams** contains roster paging, selection, team count and diplomacy. The upper-right cards select the command team. The placement chip changes only the destination team.
- **Persistence** uses the existing nine named slots and versioned VISE data. Keep `scripts/.data/rts_mouse.json` during upgrades. The browser's candidate units, modules and future combat behaviours remain outside the runtime scope.

## Styling and assets

Carbon tokens, Inter, compact spacing and state colours apply to the HUD, editors, roster, map and notifications. [The original icon pack](../compact-catalogue/README.md#artwork-and-rendering) remains the artwork source. The [Inter notice](../../../native/inter-OFL.txt) accompanies the embedded fonts and rasterised text. The desktop UI scales uniformly. The native test used 2560 × 1440.

The sprite renderer uses two packed textures. The overlay draws standalone cells. Regeneration, pixel checks and the supported installation set are covered in the [installation guide](../../../README.md#installation).

## Verification and acceptance

The [test record](../../testing/phase-5-carbon.md) covers actual field interactions, measured HUD use, offline viewport checks, remaining native coverage and the rollback. The [handoff](../../../HANDOFF.md) identifies the installed revision. Later phase prototypes remain offline and outside the HUD.
