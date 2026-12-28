# Phase 5 UI — Carbon Compact Orders (final approved baseline)

Owner selected on 28 December 2026, Singapore. **Design approved; native implementation and live acceptance pending.** This reference belongs to the existing [Phase 5 UI refinement and persistence scope](../../roadmap/rts-core-and-stability.md#phase-5--ui-refinement-and-persistence). It does not change the Phase 1 stability priority in [HANDOFF.md](../../../HANDOFF.md).

**Codex startup:** [read the checksum-verified Phase 5 handoff](CODEX_PHASE5_HANDOFF.md). The final HTML remains an owner-provided Library/conversation attachment and is not yet in this GitHub directory. Do not substitute the historical HTML below for final visual implementation.

## Final owner-approved baseline — Carbon Compact Orders (28 December 2026)

The final approved artifact is **GTA_RTS_Carbon_Compact_Orders.html** (owner-approved conversation attachment). The earlier bottom-left HTML in this directory is historical, not the final visual reference. The exact final attachment must be copied from the owner-provided file into this directory; this documentation publication does not include its bytes.

- Carbon neutral graphite palette, Inter throughout, original GTA-RTS production icons; team ownership remains Blue/Red/Green/Violet.
- Preserve the 310px bottom-left upward-opening catalogue with faction sidebar and two-column cards, Menu/Units/Map/Teams navigation, compact upper-right command teams, no coordinates or Zoom/Step controls.
- Move roster management into Teams. Replace the main-HUD roster with Gates of Hell-inspired shield control-group badges at bottom centre. Show assigned groups for active team only; number 1–9 per team, type, headcount, health, selection highlight. Click recalls, double-click centres camera; Ctrl+1–9 assigns/replaces, 1–9 recalls subject to binding reconciliation. Group assigns without merging underlying squads; Split removes assignment, not actors. Remove empty groups; preserve ungrouped selection and ownership isolation.
- Bottom-right selected-only Squad Info left of Orders. Combined dock reference width 416px; order buttons 36px high, 2px gaps, compact 4 × 3 grid, no unused slots. Hide info on invalid/empty selection, disable orders.
- Orders in reference order: Attack Move, Stop, Hold Position, Patrol; Garrison, Seek & Destroy, Camera Follow, Formation; Vehicle, Fire mode, Group, Split. Remove dedicated Move, Attack and Queue buttons, not their functionality. Contextual right-click terrain/hostile and Shift+left-click waypoint queue require verified input integration; preserve working paths until parity.
- Fire is one cycling control: Fire at Will → Hold Fire → Return Fire → Fire at Will. Hold Position is distinct. Expose only verified runtime behaviours; do not fake unsupported states. Mixed selections require explicit treatment and tested ownership/cancellation.
- Command accents: combat red #ff8582, hold/garrison green #8dd59c, movement blue #79bfff, stop amber #edc27c, camera/vehicle cyan #7cd6d2, formation/group/split violet #bfa7f0. Fire mode uses red/green/amber respectively. White labels, tinted icons and thin bottom accents, stronger hover/armed tint, grey disabled. Keep command semantics separate from team colours.
- Retain approved minimalist world markers and Map/Battles migration requirements. Validate native font/atlas licensing, clipping, scaling, HUD input capture, team switching, group lifecycle, command availability and sprite budget. Browser prototype is not native acceptance.

## Historical prototype reference

For the earlier layout only, open [GTA_RTS_Future_State_UI_Bottom_Left.html](GTA_RTS_Future_State_UI_Bottom_Left.html) in a browser after downloading it. It is self-contained and includes the interactive prototype, feature index and design notes. It is a browser simulation, with no connection to GTA, VISE or native AI.

This is the smaller **bottom-left** option selected after the two-position comparison. It combines catalogue **02 Card Grid** and **04 Faction Browser**. The upper-left variant and earlier right-hand catalogue are comparison history, not the implementation target. Retain the other selected Layout 01 arrangements.

## Layout to implement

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
| Navigation | Menu / Units / Map / Teams, subject to completed battle migration |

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

- **Map + Locations:** one Map workspace for existing map/chart access, saved locations, waypoints, camera travel and supported deployment-zone controls. Preserve current data and actions. The runtime's RTS-chart and native-map shortcuts remain unchanged until an explicit input review approves a replacement.
- **Battles → Modules:** migrate standard presets to Quick Battle and custom rosters / three- or four-team setup to Custom Battle. Verify all currently supported battle sizes, guards and input paths before deleting the old entry point.
- **Teams:** ownership and diplomacy remain here. Move development-only battle stress tests and diagnostics into Menu → Developer Tools.
- **Orders and modules:** the HTML contains future controls for design completeness. It does not authorize pretending that Patrol, queues, advanced behaviours, candidate vehicles, scenario modules or mounted combat are already implemented. Use verified native handlers and their actual completion, cancellation, ownership and cleanup rules. Hide unsupported production actions or clearly explain their unavailable state.
- **Persistence:** retain the immediate milestone for safe disk-backed named squad templates. Browser localStorage is demonstration logic, not the native persistence implementation. Preserve templates/settings and validate schema, bad data, migration and restart behaviour through the existing persistence work.

## Styling and assets

Use one component/token system for charcoal panels, subtle borders, Inter typography, compact spacing, restrained team accents and consistent active/hover/disabled/focus states. Apply it to menus, roster, catalogue, editors, builder, battle setup, diplomacy, map/location controls, notifications, confirmations, progress and empty/error states.

Reuse the [original GTA-RTS icon pack and runtime rendering pipeline](../compact-catalogue/README.md#artwork-and-rendering). The historical HTML contains illustrative SVGs and local font fallbacks; the final Carbon prototype embeds Inter. Neither is a replacement atlas. Verify font availability/license and native legibility. Keep regenerated atlas, metadata and overlay icons from one build, and retain the current sprite budget. The previously approved minimalist world-marker direction remains part of the deferred visual pass, with its own native hit-target and overlap checks.

## Implementation sequence and acceptance

1. After the core stability gate, translate shared tokens and the selected panel anchors into the existing rendering paths. Preserve current handlers and guards.
2. Integrate the faction/card catalogue and selection-aware squad dock. Check long entries, empty results, scroll access, dropdown open/closed states, and small supported game resolutions.
3. Consolidate Map/Locations. Migrate Battles functionality to Modules, verify parity, then remove the old top-level entry point.
4. Run a focused live path: change faction and ownership independently, place a group, select it, issue a supported order, clear selection, collapse/reopen the catalogue, switch teams and use the merged Map workspace. Verify overlay and sprite hit regions, text clipping, input capture, HUD restoration and performance.
5. Record implementation, offline tests and live acceptance separately. Publish the integrated revision, matching assets, rollback and updated handoff. HTML interaction checks alone do not establish game-runtime correctness.

The approved HTML's prior interaction checks and source comparisons are design-level evidence only. This publication adds the selected reference and Phase 5 scope; it does not launch the game, change the installed runtime, complete Phase 5 or close the city/streaming issue.
