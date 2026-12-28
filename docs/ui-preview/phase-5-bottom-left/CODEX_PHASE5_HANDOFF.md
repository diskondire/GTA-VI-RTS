# GTA-RTS Phase 5 — owner-approved design source handoff

Status: **design approved / code integration pending**. Target branch: `develop/experiment-03`.

## Exact owner-approved reference artifact

- Filename: `GTA_RTS_Carbon_Compact_Orders.html`
- Size: **544064 bytes**
- SHA-256: `f8ff901c2674956d39ef806f7091061cdb91993f53a9d4b7907ab693ca167e31`
- User Library entry (requires user account access): https://chatgpt.com/library?file_id=libfile_ac2ba75abea88191adadaea0c6dc27a2&account_id=personal
- The exact HTML file **has not yet been committed to this repository**. The earlier `GTA_RTS_Future_State_UI_Bottom_Left.html` is outdated and **must not** be treated as the approved final appearance.

## Agent startup — required before native changes

1. Read `HANDOFF.md`, `README.md`, `docs/roadmap/rts-core-and-stability.md`, `docs/ui-preview/phase-5-bottom-left/README.md` and `docs/testing/integrated-milestone.md`.
2. Obtain the exact approved HTML attachment from the owner/current conversation or connected Library. If it is not accessible, **stop the pixel/layout implementation and report that the HTML is missing**; do not substitute the historical HTML.
3. Verify exact name, size and SHA-256 above. Copy it unchanged to `docs/ui-preview/phase-5-bottom-left/GTA_RTS_Carbon_Compact_Orders.html`, commit on `develop/experiment-03`, verify the GitHub blob exists.
4. Reconcile against the integrated runtime `b6deb327afb1b2a60b88ccb3cfcd36f39fe3fe6b` (or newer verified branch head), especially `scripts/rts_mouse.luau`, `scripts/lib/rts_hud.luau`, `rts_catalogue.luau`, `rts_editor.luau` and new Phase 2 libraries. Do not overwrite working controls/persistence with a browser simulation.
5. Implement in measured stages with original assets and matching atlas/metadata. Keep rollback, settings, saved squad data and unrelated mods intact. Distinguish documentation/design from actual runtime and live test acceptance.

## Design — locked

- Carbon neutrals, **Inter throughout**, 310px bottom-left upward-opening faction/sidebar + two-column catalogue, nav Menu / Units / Map / Teams.
- Compact command teams at top right, roster management inside Teams, GOH-inspired active-team control group badges bottom centre.
- Bottom-right selected Squad Info next to 416px combined dock; 4×3 colour-coded orders, 36px button height, 2px spacing. No standalone Move, Attack, Queue controls after proven context-click replacement.
- 12 orders: Attack Move, Stop, Hold Position, Patrol; Garrison, Seek & Destroy, Follow Camera, Formation; Vehicle, Fire Cycle, Group, Split. Fire cycles FIRE → HOLD FIRE → RETURN FIRE. Differentiate Hold Position from Hold Fire.
- Accents: red combat, green hold, blue movement, amber stop, cyan camera/vehicle, violet organization; fire-mode colours change with mode. Disabled grey. Team colours independent.
- Control group UX proposed in mockup may differ from live bindings: current runtime Ctrl+1–9 assign; Shift+1–9 recall; Ctrl+Shift+1–9 clear; plain 1–9 are used by staging/commands. Reconcile **without breaking existing shortcuts**.
- Fire Cycle and Seek & Destroy require new verified native mechanics; disabled or deferred until real handlers are tested. Group/Split are control-group assignment operations, **not physical squad merge/destruction**.
- Preserve existing contextual controls, shift queue, command team isolation, lifecycle, map data, deployments and persistence.
- No speculative game launch, release, merge to main, or native acceptance claim.

This handoff is actionable planning and design integration guidance, **not the missing approved source file**.
