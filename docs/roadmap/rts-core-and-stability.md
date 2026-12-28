# GTA-RTS — Owner-approved development roadmap
Approved 28 December 2026. Planning document, not a claim of implementation.
Baseline runtime: 112e73c; previous documentation checkpoint: c9b9c7d.
Read [HANDOFF.md](../../HANDOFF.md) for current evidence and rollback, [README](../../README.md) for controls, and [issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1) for city recovery.

## Priority and scope
Finish RTS Core & Stability before expanding the roster significantly. Preserve the selected compact black-and-gold interface and original icon assets. The cancelled alternative HUD remains out of scope. This roadmap approves the direction, not simultaneous implementation of every later phase or unverified native capability.

## Phase 1 — Stability and reliability (critical)
- Revisit original city camera route and post-firefight lockout. Existing bounded collision recovery passed three city trials, but the original streaming trigger and Move rejection cause are not established. Keep issue #1 open until acceptance evidence supports closure.
- Investigate quiet combat, dropped native tasks, excessive approach and inconsistent long-range firing; measure observed fire, ammunition, movement and damage, not task assignment alone.
- Verify parked-car positive case, boarding, driving, blocked passenger recovery, overflow, unloading and cleanup. Preserve strict ownership/identity/seat guards.
- Run a continuous 30-minute single-player mixed session with travel, encounters, reinforcements and transports; capture performance, streaming, queue and cleanup evidence. Repeat targeted regressions on integrated checkpoint.

## Phase 2 — Advanced RTS controls (high)
Use a unified order lifecycle rather than disconnected command handlers. Preserve Move, Attack, Attack Move, Hold and Garrison. Keep Follow as camera behaviour.
- Immediate milestone: explicit Stop (cancel active and queued orders), Patrol (repeatable route with cancellation), Shift-click waypoint queue, keyboard control groups, conflict-free team switching and feedback.
- Define clear order replacement, interruption, completion and cancellation semantics. Validate dead/stale selections and team isolation; retain existing orders on other teams.
- Next: bounded Seek & Destroy, persistent Stay Mounted (explicit unloading overrides automatic dismount restriction; does not imply mounted combat).
- Investigate Defend Area and separate Fire at Will / Hold Fire / Return Fire behaviours; respect diplomacy and existing engagement rules. Do not claim native support without evidence.
- Keep contextual controls compact; use existing artwork. Current comma/period and number-key bindings require a conflict review before changes.

## Phase 3 — Vehicle expansion (high, later)
Investigate supported faction-specific vehicle models: Police patrol cars/SUVs; SWAT tactical vans/armoured transport; Mafia sedans/SUVs; Cartel pickups/off-road; Security SUVs/vans; Rangers utility/off-road; Kingfishers pickups and eventually boats. These are candidate categories, not verified models. Current catalogue has a shared Vapid Shuttle.
Research mounted combat, convoys, automatic crew assignment and vehicle formations separately. Gate on native feasibility, verified seat/ownership behaviour and regression tests.

## Phase 4 — Scenario editor (later)
Proposed implemented-only Modules: Capture Area, Defend Area, Patrol Route, Reinforcements (conditional triggers), Convoy, Deployment Zone, Scenario Save/Load. Define completion and cancellation, bounded activity, cleanup and compatibility with existing battle staging. No decorative nonfunctional controls.

## Phase 5 — UI refinement and persistence
Simplify the split Battles/Teams and Map/Locations navigation without reviving the cancelled layout. Keep compact squad dock, separate roster faction and ownership team, original icons and explicit placement. Improve feedback and discoverability.
### Owner-approved navigation consolidation (deferred)
- Remove the top-level Battles tab only after migrating its functionality into Modules.
- Modules → Quick Battle: standard battle presets. Modules → Custom Battle: custom lineups and three/four-team battle configuration.
- Keep team diplomacy under Teams; move development-only stress tests and combat diagnostics under Menu → Developer Tools.
- Preserve existing staging guards and supported battle sizes; verify parity, hotkey compatibility, and input capture before removing the old entry point.
- Map/Locations consolidation remains a later proposal, not part of this specific approval.

### Owner-approved visual direction (deferred; 28 December)
Use the latest squared-off, bold military/RTS sans-serif typography mockup as the visual reference for the entire editor. Standardize charcoal panels, subtle borders, compact consistent spacing, original GTA icon assets, restrained team-color accents (Blue, Red, Green, Violet), and clear active/hover/disabled/focus states. Use dark team-tinted cards and a slim comma/period switch hint rather than a gold-filled selected card. Keep the compact lower-left command dock and right-hand faction catalogue; do not revive the cancelled large HUD. Use a single component/token system across navigation, roster, catalogue tabs, filters, dropdowns, buttons, tooltips, editors, squad builder, battle setup, diplomacy, map/location controls, notifications, confirmations, progress and empty/error states. Font candidate: Rajdhani or a comparable squared sans-serif with verified license and legibility; the generated mockup does not identify an exact font. Validate the actual Windows/VISE renderer and rebuild matching text/icon atlas metadata when necessary.
World markers: approved minimalist design with small dark badge, team-color dot, unpadded headcount, thin selection brackets, health bar only on damage/selection, zoom-aware sizing, stable overlap handling and distinct vehicle symbols. Preserve accurate world hit targets, visible ownership and existing sprite budget. Defer marker and visual overhaul until after the core milestone; no immediate runtime implementation. The selected visual direction supersedes the old gold-heavy styling only for this future UI pass.

Persistent squad templates are an immediate milestone item despite broader UI polish being later: replace session-only Alpha/Bravo/Charlie limitation with safe disk persistence, custom names and human-readable versioned JSON. Preserve existing templates and settings; handle invalid data and migration. Later consider saved battle configurations, custom locations, scenario import/export.

## Feasibility estimates (not native acceptance)
Very high / low: persistent squad templates, control groups, Stop.
High / medium: waypoint queue, Patrol, scenario objectives, faction vehicles.
Medium-high / medium: Seek & Destroy.
Medium / high: convoys, advanced building defence.
Unconfirmed / high: mounted combat.
Unconfirmed / very high: naval and aerial units.

## Next milestone acceptance — RTS Core & Stability
### Development progress · 28 December

* `03a0c48` addressed idle focus loss, placement waits, combat retries and transport readbacks. A matched 90.7 m test confirmed that both rifle users fired after closing to 56.4 m. See [field measurements](../testing/field-measurements.md).
* `783bdbd` recovered a distant street failure in the live game. All nine post-fight survivors reached new destinations across two squads. Individual and group placement and interrupted cleanup passed. `e1d0dea` recovered a separate missing surface by repeating the original ray. [Issue #1 remains open](../testing/city-recovery.md) pending integrated checks and confirmation of the original route.
* The combined city build `e1d0dea` passed 197 offline groups and strict validation of 17 scripts. Both views passed post-fight Moves and reinforcement checks. [Moving the player](../research/player-streaming.md) introduced a player collision failure at distance. The trial was removed and the development architecture remains unchanged.
* [Phase 1 checkpoint `04e53fd`](../testing/phase-1.md) handles the Police/SWAT combat conflict. All six Patrol members reached fresh destinations and engaged eligible Security opponents. Police-only firing remains blocked. Four shuttle riders boarded, completed a queued drive and disembarked. Parked Car and long-range consistency failed their focused checks. Blocked-passenger recovery, overflow, integrated regressions and the uninterrupted mixed comparison remain open. The runtime passed 201 groups and 17 strict scripts.
* Keep Phase 1 first. Preserve the separate Phase 2 work and pause order-system expansion.

- [ ] Investigate and address city/streaming and combat reliability; report residual unknowns.
- [ ] Unified order lifecycle with Stop, Patrol and waypoint queue.
- [ ] Keyboard control groups and documented conflict-free bindings.
- [ ] Persistent custom squad templates, including restart verification.
- [ ] Extended mixed gameplay, transport verification and performance checks.
- [ ] Offline regression, strict VISE validation and focused live acceptance; document installed and pushed revisions and rollback.
Later phase items remain backlog unless separately selected for implementation. Owner playtesting of the overnight build is recommended before major runtime changes; do not treat Codex test records as owner acceptance.

## Development constraints
Work on develop/experiment-03 only. Preserve local changes, saves, settings and unrelated mods; no main/release changes. Use existing dependencies and development install workflow; no unnecessary rebuilds or release packages. Never hot-reload during active encounters or pending cleanup. Keep raw logs and gameplay captures private. Publish coherent checkpoints and update handoff and issue evidence; distinguish implemented, offline tested, live tested, owner accepted, and blocked. No game launch or runtime changes are made by this documentation commit.
