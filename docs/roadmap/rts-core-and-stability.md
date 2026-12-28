# GTA-RTS — Owner-approved development roadmap
Approved 28 December 2026. The checklist below records development verification. Owner acceptance is separate.
The verified stability baseline is `04e53fd`. `112e73c` supplies the original matched performance sample.
Read [HANDOFF.md](../../HANDOFF.md) for current evidence and rollback, [README](../../README.md) for controls, and [issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1) for city recovery.

## Priority and scope
Finish RTS Core & Stability before expanding the roster significantly. Preserve the installed interface during core work and keep the original icon assets. The owner-selected bottom-left catalogue and compact bottom-right squad dock are the Phase 5 reference; earlier catalogue/dock positions are superseded for that future UI pass. Other discarded HUD alternatives remain out of scope. This roadmap approves the direction, not simultaneous implementation of every later phase or unverified native capability.

## Phase 1 — Stability and reliability (critical)
**Revised priorities, 28 December.** The [essential checks](../testing/phase-1.md) passed on `04e53fd`. [Integrated runtime `b6deb32`](../testing/integrated-milestone.md) combines that baseline with the immediate Phase 2 work. Retain the Police/SWAT conflict guard and the existing camera focus, collision and ray recovery. The isolated player experiment is complete.
- **Passed within scope.** Cancel a queued drive, recover a blocked reservation, move after unloading, recover missing ground for placement and Move, verify command ownership and clear the field.
- **Deferred.** Keep the law-only firing limitation, inconsistent long-range performance and failed Parked Car result visible. Reconstruction of the original camera path is deferred. Leave issue #1 open.
- **Integrated checks completed with limits.** The uninterrupted session lasted 31 min 18 s. A separate matched 40v40 produced 15/15 post-fight arrivals. Overflow, seat recovery and cleanup passed. One borrowed car failed to reach its goal and unloaded automatically. Native stationary retry remains unconfirmed. The wider transport matrix is deferred.

## Phase 2 — Advanced RTS controls (high)
**Implemented and exercised on `b6deb32`.** The [control guide](../../README.md#command-selected-troops) and [test record](../testing/integrated-milestone.md) cover the following behaviours.

- Infantry use a shared order lifecycle with cancellation, replacement, completion and combat interruption. Stop, Patrol and Shift-click queues coexist with Move, Attack, Attack Move, Hold and Garrison. Follow remains camera behaviour. Vehicle routes retain separate driver, seat and speed checks.
- Each command team has nine keyboard shortcuts. Ctrl assigns, Shift recalls and Ctrl+Shift clears a number. Unmodified numbers, comma and period remain available. Dead, stale or newly mounted soldiers cannot grant control of another crew.
- Nine named squad slots use versioned VISE storage. A fresh script instance reloaded a saved mixed Wedge and deployed its exact kits. The game process stayed open.
- The parallel Phase 5 UI chat owns visual design, layouts, typography and artwork. Runtime integration, installation and gameplay verification remain here. Before merging UI work reconcile `rts_mouse.luau`, `rts_hud.luau`, `rts_catalogue.luau` and `rts_editor.luau` with this build. Keep the placement team, world selection, faction filter and input capture independent.
- Later: bounded Seek & Destroy, persistent Stay Mounted (explicit unloading overrides automatic dismount restriction; does not imply mounted combat).
- Investigate Defend Area and separate Fire at Will / Hold Fire / Return Fire behaviours; respect diplomacy and existing engagement rules. Do not claim native support without evidence.
- Keep contextual controls compact and reuse the existing artwork. Verify the documented shortcuts when changing input handling.

## Phase 3 — Vehicle expansion (high, later)
Investigate supported faction-specific vehicle models: Police patrol cars/SUVs; SWAT tactical vans/armoured transport; Mafia sedans/SUVs; Cartel pickups/off-road; Security SUVs/vans; Rangers utility/off-road; Kingfishers pickups and eventually boats. These are candidate categories, not verified models. Current catalogue has a shared Vapid Shuttle.
Research mounted combat, convoys, automatic crew assignment and vehicle formations separately. Gate on native feasibility, verified seat/ownership behaviour and regression tests.

## Phase 4 — Scenario editor (later)
Proposed implemented-only Modules: Capture Area, Defend Area, Patrol Route, Reinforcements (conditional triggers), Convoy, Deployment Zone, Scenario Save/Load. Define completion and cancellation, bounded activity, cleanup and compatibility with existing battle staging. No decorative nonfunctional controls.

## Phase 5 — UI refinement and persistence
**Final owner-approved baseline: Carbon Compact Orders, 28 December 2026.** use the [approved bottom-left UI reference and integration brief](../ui-preview/phase-5-bottom-left/README.md). The owner selected the smaller bottom-left version after comparing upper-left and bottom-left catalogues. This updates Phase 5 scope and supersedes the earlier right-hand catalogue / lower-left squad-dock arrangement. Native integration and acceptance remain pending; Phase 1 stability work retains priority.

### Owner-selected layout
- Bottom-left, toggleable catalogue, **310 CSS px** wide in the HTML reference. Its header stays at the bottom and its content opens upward. Combine the visible faction sidebar from catalogue experiment 04 with the two-column cards from experiment 02.
- Retain **Units / Groups / Modules**, search, Personnel / Vehicles, selected-entry details, separate placement team and explicit placement action. Units and Groups use faction filtering; Modules uses the full card area with the faction sidebar hidden.
- Keep compact command teams at the **upper right**; roster management moves inside Teams. GOH-inspired team-specific control-group shields appear bottom centre. Keep the compact selected-squad information and orders at the **bottom right**, with squad information to the left of orders.
- Show squad information only for a valid selected world unit or squad. With no valid selection, hide the information area and retain disabled orders at the same right edge. Selecting a catalogue card is not battlefield selection.
- Catalogue visibility changes preserve the current tab, faction, query, entry, placement team, selected units, drafts and armed action. An actual faction change retains the existing cancellation semantics for armed placement. Faction appearance and team ownership remain independent.
- Remove the top-right coordinates and battlefield Zoom/Step buttons. Preserve existing camera controls and supported input bindings. Catalogue, squad dock and notifications must not overlap at supported game resolutions.

### Owner-approved navigation consolidation (deferred)
- Remove the top-level Battles tab only after migrating its functionality into Modules.
- Modules → Quick Battle: standard battle presets. Modules → Custom Battle: custom lineups and three/four-team battle configuration.
- Keep team diplomacy under Teams; move development-only stress tests and combat diagnostics under Menu → Developer Tools.
- Preserve existing staging guards and supported battle sizes; verify parity, hotkey compatibility, and input capture before removing the old entry point.
- Merge **Map and Locations** into one Map workspace with saved locations, waypoints, camera travel and supported deployment-zone access. Preserve all currently supported actions and location data. This consolidation is now included in the owner's Phase 5 selection.
- Target top navigation: **Menu / Units / Map / Teams**. Preserve the existing native-map and RTS-chart bindings until the dedicated input conflict review approves a change; do not copy the HTML's illustrative hotkeys directly.

### Owner-approved visual direction (deferred; 28 December)
Use the final owner-approved Carbon Compact Orders HTML attachment as the design reference (earlier repository HTML is historical). Use neutral graphite Carbon and Inter throughout. Standardize charcoal panels, subtle borders, compact consistent spacing, original GTA icon assets, restrained team-color accents (Blue, Red, Green, Violet), and clear active/hover/disabled/focus states. Use dark team-tinted cards and a slim comma/period switch hint rather than a gold-filled selected card. Use a single component/token system across navigation, roster, catalogue tabs, filters, dropdowns, buttons, tooltips, editors, squad builder, battle setup, diplomacy, map/location controls, notifications, confirmations, progress and empty/error states. Verify Inter licensing and legibility in the native renderer; preview SVGs are illustrative. Validate the actual Windows/VISE renderer and rebuild matching text/icon atlas metadata when necessary. The compact bottom-right command grid is the selected replacement; unrelated discarded large-HUD designs remain cancelled.
World markers: approved minimalist design with small dark badge, team-color dot, unpadded headcount, thin selection brackets, health bar only on damage/selection, zoom-aware sizing, stable overlap handling and distinct vehicle symbols. Preserve accurate world hit targets, visible ownership and existing sprite budget. Defer marker and visual overhaul until after the core milestone; no immediate runtime implementation. The selected visual direction supersedes the old gold-heavy styling only for this future UI pass.

### Final command and control-group specification
- 416px combined dock reference; 4 × 3 grid, 36px buttons, 2px gaps. Remove dedicated Move, Attack and Queue buttons after contextual right-click and Shift+left-click parity; retain their functionality. Fire cycles Fire at Will / Hold Fire / Return Fire; Hold Position remains distinct. Gate unsupported actions on native verification.
- Use red combat, green hold/garrison, blue movement, amber stop, cyan camera/vehicle, violet organisation; white labels and tinted icons/accents, grey disabled. Fire cycle uses red/green/amber. Separate command colours from ownership.
- GOH-style shields replace main HUD roster, showing assigned groups of the active team only, numbers 1–9, type, count, health and selection. Group assigns rather than merges squads; Split removes assignment; click recalls, double-click centres; reconcile Ctrl+number and number bindings. Remove empty groups, preserve ungrouped selection and team isolation. See integration brief for full contract. The final attachment bytes are not yet in the repository.

### Phase 5 UI integration and acceptance
- Implement shared layout and component tokens, then catalogue placement and selection-aware squad dock, then navigation consolidation. Keep the currently verified handlers and guards behind the new controls.
- Treat HTML dimensions as reference values, not unverified native pixel guarantees. Verify scaling, text clipping, scroll access, hit regions, focus, world-click suppression, collapsed state, HUD hiding and restoration in both rendering paths.
- Complete a focused live path: switch faction, choose a placement team, place a group, select it, issue a supported order, clear selection, collapse/reopen the catalogue, switch teams, then use the merged Map workspace. Check both empty and populated catalogues, long names and at least two supported game resolutions.
- Verify battle configuration parity before removing Battles, including supported sizes, custom rosters and three/four-team setup. A renamed menu is not parity evidence.
- Preserve cleanup, ownership, identity, seat and staging guards. Candidate vehicles, advanced orders, scenario modules and mounted behaviours in the HTML do not become implemented through this UI pass; gate them on their own phase and native verification.
- Reuse the original icon pack and matching runtime atlas/metadata. Record native input, clipping and sprite-budget results separately from HTML checks. Publish a coherent checkpoint with handoff and rollback; mark design approval, implementation, offline tests and live acceptance separately.

### Persistence
Retain the implemented squad library, custom names, migration and protection against overwriting unrecognised records. Saved battle configurations, custom locations and scenario import/export remain backlog.

## Feasibility estimates (not native acceptance)
Very high / low: persistent squad templates, control groups, Stop.
High / medium: waypoint queue, Patrol, scenario objectives, faction vehicles.
Medium-high / medium: Seek & Destroy.
Medium / high: convoys, advanced building defence.
Unconfirmed / high: mounted combat.
Unconfirmed / very high: naval and aerial units.

## Milestone acceptance — RTS Core & Stability
### Development progress · 28 December

* `03a0c48` addressed idle focus loss, placement waits, combat retries and transport readbacks. A matched 90.7 m test confirmed that both rifle users fired after closing to 56.4 m. See [field measurements](../testing/field-measurements.md).
* `783bdbd` recovered a distant street failure in the live game. All nine post-fight survivors reached new destinations across two squads. Individual and group placement and interrupted cleanup passed. `e1d0dea` recovered a separate missing surface by repeating the original ray. [Issue #1 remains open](../testing/city-recovery.md) because the original camera path and ambient NPC behaviour are still unconfirmed.
* The combined city build `e1d0dea` passed 197 offline groups and strict validation of 17 scripts. Both views passed post-fight Moves and reinforcement checks. [Moving the player](../research/player-streaming.md) introduced a player collision failure at distance. The trial was removed and the development architecture remains unchanged.
* [Phase 1 checkpoint `04e53fd`](../testing/phase-1.md) handles the Police/SWAT combat conflict. All six Patrol members reached fresh destinations and engaged eligible Security opponents. Police-only firing remains blocked. Four shuttle riders boarded, completed a queued drive and disembarked. Parked Car and long-range consistency failed their focused checks. The runtime passed 201 groups and 17 strict scripts.
* The essential retest on `04e53fd` confirmed one alternate seat, a safe passenger split, one queued dispatch and independent arrivals. Cancellation, post-unload movement and shallow city recovery also passed. The [integrated checks on `b6deb32`](../testing/integrated-milestone.md) confirmed post-fight orders and reinforcement in both views. One overhead soldier stalled and was unavailable for two orders before dying. That cause remains unknown.

- [x] Complete the revised essential Phase 1 checks and document remaining city and combat limitations.
- [x] Integrate Stop, Patrol, waypoint queues and order interruption and replacement.
- [x] Exercise keyboard control groups, team switching and unmodified battle keys.
- [x] Verify disk-backed custom squads after a VISE script restart.
- [x] Run a continuous 30-minute mixed session, focused transport regressions and a separate 40v40 comparison. See the failed drive and unconfirmed retry above.
- [x] Verify 233 regression groups, 20 strict scripts, installed files, rollback and final cleanup.
- [ ] Owner playtesting and acceptance.

Deferred items remain open with their last measured status. Later phases remain backlog unless separately authorised.

## Development constraints
Work on develop/experiment-03 only. Preserve local changes, saves, settings and unrelated mods; no main/release changes. Use existing dependencies and development install workflow; no unnecessary rebuilds or release packages. Never hot-reload during active encounters or pending cleanup. Keep raw logs and gameplay captures private. Publish coherent checkpoints and update handoff and issue evidence; distinguish implemented, offline tested, live tested, owner accepted, and blocked. The [handoff](../../HANDOFF.md) identifies the installed runtime separately from documentation commits.
