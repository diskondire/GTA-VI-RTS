# GTA-RTS — Owner-approved development roadmap
Approved 28 December 2026. The checklist below records development verification. Owner acceptance is separate.
The verified stability baseline is `04e53fd`. `112e73c` supplies the original matched performance sample.
Read [HANDOFF.md](../../HANDOFF.md) for current evidence and rollback, [README](../../README.md) for controls, and [issue #1](https://github.com/diskondire/GTA-VI-RTS/issues/1) for city recovery.

## Priority and scope
Carbon Compact Orders is integrated on `develop/experiment-03` over Phase 2 baseline `b6deb32`. The [Phase 5 results](../testing/phase-5-carbon.md) cover `e25def5`. [Focused live checks](../testing/area-live.md) cover P2B and the separate Phase 4 worktree. Carbon owner acceptance remains pending. Preserve the original artwork and the stability, input and persistence safeguards.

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
- The approved Phase 5 handoff was reconciled with the Phase 2 entry script, HUD, catalogue and editor. Keep command ownership, placement, faction filters and field selection independent.
### P2B — Fire Cycle and Seek & Destroy

- [x] Integrate Fire at will, Hold fire and Return fire with the local combat improvements, diplomacy, incident detection and the existing Carbon controls. Verify the controller offline.
- [x] Exercise a bounded Seek sweep with visible targets, terrain checks, cancellation, deadlines and final Stop. See [offline results](../testing/p2b-orders.md).
- [x] Observe firing, withholding, target readback, interrupted sweeps, resume, Stop and cleanup on `d0af7ad`. A Return fire window also expired without a shot.
- [x] On the isolated Phase 4 branch, detect sustained loss of facing and sight during close Attack Move combat and bound the wait for the original target. [Matched trials](../testing/attack-move-live.md) show both close firing and a detected walk-past on `082dbd8`.
- [x] On the isolated Phase 4 branch, add per-contact evidence, bounded recovery and model readbacks. [Long-approach trials](../testing/red-response.md) include mixed Police and SWAT against Street Crew, Security controls and a 5v5. The extra opening retry was reverted. `5328fd1` matches the tested `633b97f` runtime.
- [ ] Consistent return fire through the last survivors remains open. Compare explicit Attack on both sides at matched distance and verify whether a safe change of angle actually restores fire. Keep Attack Move and the law-conflict guard available.
- [ ] Resolve the remaining close walk-past. In the failed trial, sight stayed false through the turn. Both soldiers arrived before spending ammunition. Owner acceptance remains open. Stay Mounted remains separate.
- Keep contextual controls compact and reuse the existing artwork. Verify the documented shortcuts when changing input handling.

## Phase 3 — Vehicle expansion

Crew planning remains isolated on `develop/phase-3-vehicles` at `b29c548`. It is excluded from P2B and the Phase 4 tests.
Investigate supported faction-specific vehicle models: Police patrol cars/SUVs; SWAT tactical vans/armoured transport; Mafia sedans/SUVs; Cartel pickups/off-road; Security SUVs/vans; Rangers utility/off-road; Kingfishers pickups and eventually boats. These are candidate categories, not verified models. Current catalogue has a shared Vapid Shuttle.
[Automatic passenger fire](../research/automatic-passenger-fire.md) has candidate names in the local VISE profile. Typed calls, seat compatibility, driver continuity and cancellation remain unverified. Keep mounted weapons, convoys, crew assignment and vehicle formations separate. Gate on native feasibility, verified seat/ownership behaviour and regression tests.

## Phase 4 — Scenario editor

The [isolated offline scenario prototype](../testing/phase-4-scenarios.md) at `4851b61` covers Capture Area, Defend Area, conditional reinforcements, deployment zones, completion and a versioned draft format with mocked storage. Integration, native acceptance and persistent storage remain pending. Patrol Route and Convoy remain proposals. Keep all modules bounded, compatible with battle staging and cleanup, and expose only functional controls.

**Area orders, Stages A–C.** [Establish Defence and Secure Area](../testing/area-orders.md) remain independent of scenario scoring. [Live checks](../testing/area-live.md) verified movement, replacement, combat interruption and return. Three incomplete searches on sloping ground completed after `ca3fa41`. Broader cover and casualty recovery remain open. See [technical research](../research/automatic-area-defence.md).

**Stage D, partial native verification.** [Optional defensive posts](../testing/area-posts.md) start off. Heading correction and stationary mode readback were observed. A drift advantage remains unproven. On `0eb2e80` the motel and gas station allowed manual entry and exit. Both refused automatic entry at the interior navigation check. Keep the safety checks, the branch isolation and the deferral of native guard tasks and persistent defensive areas.

## Phase 5 — UI refinement and persistence
**Carbon Compact Orders, 28 December 2026.** The [unchanged approved design](../ui-preview/phase-5-bottom-left/GTA_RTS_Carbon_Compact_Orders.html) was verified on GitHub at `b3813ac` before integration. [Implementation and test evidence](../testing/phase-5-carbon.md) covers `1000242` and installed build `e25def5`. Owner acceptance remains pending.

### Owner-selected layout
- Bottom-left, toggleable catalogue, **310 CSS px** wide in the HTML reference. Its header stays at the bottom and its content opens upward. Combine the visible faction sidebar from catalogue experiment 04 with the two-column cards from experiment 02.
- Retain **Units / Groups / Modules**, search, Personnel / Vehicles, selected-entry details, separate placement team and explicit placement action. Units and Groups use faction filtering; Modules uses the full card area with the faction sidebar hidden.
- Keep compact command teams at the **upper right**; roster management moves inside Teams. GOH-inspired team-specific control-group shields appear bottom centre. Keep the compact selected-squad information and orders at the **bottom right**, with squad information to the left of orders.
- Show squad information only for a valid selected world unit or squad. With no valid selection, hide the information area and retain disabled orders at the same right edge. Selecting a catalogue card is not battlefield selection.
- Catalogue visibility changes preserve the current tab, faction, query, entry, placement team, selected units, drafts and armed action. An actual faction change retains the existing cancellation semantics for armed placement. Faction appearance and team ownership remain independent.
- Remove the top-right coordinates and battlefield Zoom/Step buttons. Preserve existing camera controls and supported input bindings. Catalogue, squad dock and notifications must not overlap at supported game resolutions.

### Navigation and appearance

- Menu / Units / Map / Teams retain native keyboard paths. Map combines the chart, locations, local pin, waypoint controls, survey and ground-checked field setup.
- Modules contains Quick Battle and Custom Battle. Standard two-team sizes range from 3v3 through 40v40. Custom lineups include built-in and saved squads for two to four sides. Larger team counts retain the 3, 5 and 10 per side choices. Menu → Developer Tools provides stress presets and diagnostics.
- Teams contains diplomacy and roster management. Command cards, the placement button and the faction filter have separate roles.
- Carbon graphite panels use Inter and original GTA-RTS icons. World markers show team, count, selection and conditional health, with a distinct transport symbol. A bounded layout separates nearby markers and prioritises the selection when the sprite allowance is exhausted. Underlying hits remain available.

### Final command and control-group specification
- The 416px dock uses a 4 × 3 grid with 36px buttons and 2px gaps. Context clicks retain Move, hostile Attack and Shift queues. Fire Cycle and Seek & Destroy are disabled in `e25def5` and were exercised on `d0af7ad`. Hold Position keeps its existing behaviour.
- Use red combat, green hold/garrison, blue movement, amber stop, cyan camera/vehicle, violet organisation; white labels and tinted icons/accents, grey disabled. Fire cycle uses red/green/amber. Separate command colours from ownership.
- Active-team shields show assignments, type, number, count, health and selection. Group assigns to the next available slot. Split removes selected members from assignments. Neither changes physical squads. Click recalls, double-click centres and Ctrl+click replaces. See [the control guide](../../README.md#command-selected-troops).

### Phase 5 UI integration and acceptance
- [x] Publish and verify the exact 544064-byte reference. Preserve all 46 original overlay icons.
- [x] Implement Carbon, Inter, shared layout, command states, catalogue, markers, shields and consolidated workspaces.
- [x] Exercise contextual parity before retiring the old buttons. Verify menu guards, all battle sizes and lineup choices offline.
- [x] Check the sprite and overlay paths offline at 720p, 1080p, 1440p and ultrawide. Check long names, shield bounds and the 360-piece game HUD limit.
- [x] Exercise deployment, orders, ownership, map, both battle menus, squad persistence and cleanup on the live game-sprite path. Verify rollback and the installed set.
- [ ] Native coverage at a second game resolution and on an overlay-enabled runner. The current window is fixed at 2560 × 1440. Other sizes and the overlay have offline coverage.
- [ ] Owner acceptance of the installed UI. Keep offline experiments separate from live acceptance.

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

The core acceptance checklist refers to the Phase 2 baseline. The UI pass reuses the earlier endurance and combat evidence. Known limitations retain their last measured status.

## Development constraints
Keep `develop/experiment-03`, `develop/phase-3-vehicles` and `develop/phase-4-scenarios` independent. No merges without approval. Preserve local changes, saves, settings and unrelated mods. Leave main and releases untouched. Use existing dependencies and development installs. Never reload during active encounters or pending cleanup. Keep raw logs and gameplay captures private. Publish coherent checkpoints. Distinguish implementation, offline tests, live results, owner acceptance and blockers. The [handoff](../../HANDOFF.md) records the installed revision separately from documentation commits.
