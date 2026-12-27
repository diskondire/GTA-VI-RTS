# GTA VI RTS · Experiment 03

A single-player battlefield editor for **GTA VI 1.0.2.1 and VISE 1.0.0**. Fly across the map, deploy infantry, send squads into buildings or shuttles and watch Rockstar AI fight. [Evidence, issues and rollback](HANDOFF.md).

## First battle

Start on foot away from traffic. Press **F2**, then **M** and choose **Meadow**. Press **5** on an empty field for 5v5. Combat starts automatically when the preset finishes deploying. **Shift+C** orbits the fight, **Shift+H** toggles the panels, and WASD releases the camera. **Backspace** resets the field. Wait for **Field clear** before leaving with **End**.

For large battles, try **9** at Meadow. Allow time for all 80 soldiers to load. The editor checks each placement separately and retries blocked slots. Manual placement has no fixed faction cap. Game performance, free space, streaming and native request limits still apply. The player stays at the starting position and remains vulnerable.

## Build a squad

1. In **Units**, pick a side and appearance. **Loadout** sets a kit for new infantry on this side. Search filters the catalogue. Use Enter to leave search.
2. Click a role, team, squad or shuttle, then left-click open terrain. The selected tool stays armed for more clicks while you hold Shift. A preview shows estimated positions. GTA validates each slot before deployment. Infantry team and Infantry squad use the side's template. Patrol detail, Raid team and Street crew place mixed roles and weapons without changing that template.
3. Left-click a soldier, squad badge or shortcut. Drag a box for several units or Shift-click to change the selection. Press **G** to form one squad from selected teammates. Each squad has one badge at ground level. **Shift+G** splits it. Open **Roster** to select individual members.
4. Left-click empty ground to deselect. Right-click to move, attack a hostile unit, board a friendly shuttle or use a marked entrance. For a specific order, click **Move** or **Attack Move**, then left-click terrain. Attack Move pauses for visible enemies and resumes toward each soldier's formation position when contact ends. K17 users check within 32 m, PD-90 users within 36 m and longer guns within 45 m. A blocked soldier can try a short sidestep once. A fresh move or attack overrides it. Esc clears a tool or selection. **3** returns to command mode.
5. Double-click a unit or choose **Edit**. Apply a loadout, speed, engagement rule or formation. Formation changes move a squad immediately when it has valid positions. Armor depends on the model's equipment. A verified weapon can still be applied without armor.

**Factions** configures two to four sides and the relationship between each pair. **Battles** includes presets for the active factions. Hostile teams engage automatically and accept new orders and reinforcements during combat. The normal editor has no battle pause button.

| Engagement | Targets |
|---|---|
| Diplomacy | Hostile RTS factions only. Default |
| Free fire | All other RTS sides, including allies |
| Rampage | Other sides and nearby eligible civilian and police NPCs. This can cause collateral damage. It excludes teammates, the player and protected actors |

Rampage is opt-in per selection. Attack Move may stop for a visible street target under this policy. A normal Move takes priority over street targeting. Only owned RTS actors receive orders. After observed gunfire, the editor checks for nearby police before trying to send up to two tracked officers. It never sets the player's wanted level or takes control of bystanders. The game's own response may vary.

## Quick controls

| Input | Action |
|---|---|
| 1 / 2 / 0 | Place Blue / Red infantry or a shuttle for the chosen side |
| 4 / 5 / 6 / 7 / 8 / 9 | Stage 3, 5, 10, 20, 30 or 40 per side on an empty field |
| G / Shift+G | Group / split |
| Ctrl+G | Manual door search or use the marked entrance |
| U | Unload selected crews, or all crews with no selection |
| M | Travel chart. Drag or use WASD to pan, scroll to zoom. Click terrain to mark a point, then **Teleport to Waypoint** |
| V / R / O | Open GTA's map / return on the tested build / fly to an existing waypoint |
| Backspace | Clear owned units, casualties, vehicles, responders and pending placements |
| Delete | Clear marked doors, pending picks and staging. Existing orders continue |
| H / Shift+H / B | Controls / toggle panels / diagnostic display |
| F2 / End | Toggle RTS / exit and recover |

Use the top number row. Left and right panels capture clicks. Wheel input over the catalogue scrolls the list. The editor doesn't show a clock.

## Finding a battlefield

**F2 starts in free flight.** Fly directly to any streamed area, even with troops deployed. Shift immediately switches to fast travel and releasing it restores normal speed. Zoom out to cover more ground. Location shortcuts travel immediately. Chart marks are local to the open chart. Click **Teleport to Waypoint** or press **O** to travel to a mark. Close with M, Esc or right-click to discard it. **N** is an optional higher survey view. Press it again over dry, stable terrain to set a new local Home point, or just choose a deployment tool. A placement or order works directly from the survey view.

**Using GTA's map.** Press **V** from the editor or the travel chart. Pan to a destination, press **Shift** to set it on the tested keyboard layout, then **R** to return. Click **Teleport to Waypoint** on the toolbar or chart, or press **O**. On the chart, **Use GTA GPS** replaces a temporary mark with the game's waypoint. Existing waypoints never move the camera automatically. GTA's full map pauses simulation. The RTS travel chart uses a separate location survey and keeps the simulation running.

Locations include West Lawn for infantry, North Field for a shuttle road, Motel for the office door and Meadow for large battles. The distance is measured from the player’s starting position. The editor leaves the player there.

**Pin** remembers the current scout point or deployed field center for the current F2 session. **Go** revisits it. **Home** on an empty field returns the streaming focus to the player. Use the roster and **C** to revisit deployed units. A new two-army preset needs an empty roster. Streaming, local geometry, water, traffic, weapon restrictions and the navmesh all matter. A ready anchor cannot guarantee a valid spawn at every click.

## Shuttles and entrances

- Place a shuttle on a clear road, select up to six teammates and right-click the shuttle to board. You can also select an empty shuttle and choose **Pick Crew**. Select the loaded shuttle, then right-click clear road ahead or choose **Drive** and left-click. You can queue a destination while boarding. **U** unloads. Park before changing the engine or driving style in Edit.
- **Parked Car** requests entry to an empty, unlocked parked car. Click the vehicle directly in a crowded lot. A ground click works when only one car is within four metres.
- **Hijack** lets the selected infantry attempt to take a stopped civilian car. Click it, or choose **Nearest Driver** to watch for stopped traffic within 32 metres for up to ten seconds. **Nearest Car** checks once for an empty vehicle. Esc or right-click cancels the search. On an eligible locked, empty car, Hijack can try one native break-in when the driver reaches the door. A successful unlock still needs a confirmed driver. Distant passengers can walk closer before boarding. The first soldier takes the wheel before passengers board. You can queue a road destination while they enter. The car displays confirmed seats over reserved crew. A stalled passenger can try one spare door. Once the driver is confirmed, squad members without a seat split off as individually selectable foot soldiers. If a grouped passenger times out on foot, the verified crew can continue the queued drive. A failed driver or an ungrouped boarding failure cancels it. The player’s last vehicle, mission vehicles and occupied passenger seats are excluded. Borrowed cars remain unowned and survive reset. During native vehicle control the HUD tracks the journey and waits to verify the crew again. A blocked route can end in a stop and unload. Use clear roads for best results.
- Select infantry and frame an entrance. A background scan marks an available door. Right-click it or use **Garrison**. If no marker is visible, Garrison searches nearby cells and sends the original selection to the closest candidate it finds. A new selection cancels a pending order. **Ctrl+G** remains available for a manual search. The editor never unlocks building doors. It skips ambiguous interior-to-interior doors for automatic entry. If a door object is missing at the gas station or office, the editor can retry a previously walked route after checking inside and outside collision. A stalled crossing can retry through the middle of the entrance once. GTA must confirm the interior and room. Defenders use stationary combat and seek visible targets from inside. Select an occupant or squad and press **C** or choose **Room View** for an indoor view. Press **C** again to restore the previous camera. Use **Exit** at the marked door or move outside. Obstacles, unstreamed rooms and the navmesh can block entry.
- A holstered weapon can prevent combat. Near Starlet Motel, try West Lawn instead of the courtyard.

## Camera and pointer controls

| Input | Action |
|---|---|
| WASD / Shift | Fly level with a gentle start and immediate stop. Hold Shift for instant fast travel |
| Wheel | Fine zoom toward the pointer over terrain. One notch moves about 2.3 m inward at the default view and at most 5.6 m at survey height |
| Q / E | Descend / ascend without turning, including through walls or roofs |
| Middle drag | Look around from a fixed position in AUTO |
| R / F | Tilt down / up |
| C / Home | Frame selection or marker / reset view and recenter |
| Shift+C | Follow selected troops, including passengers. With no selection, orbit the fight |
| Shift+H during follow | Toggle the score-only view. Mouse orders are disabled while markers are hidden |
| Page Up / Page Down | Zoom toward or away from the centre |
| IJKL / Shift | Fallback pointer in AUTO or KEYS / fine control |
| Minus and equals | Adjust gain. In diagnostics M / T / Y change source / timing / invert Y |

There is no fixed battlefield radius. The engine must provide ground, collision, pathing and a valid environment for each action. Distant areas may stop simulating until the camera returns. Free flight can zoom to 0.65 m at the default pitch. There is no automatic ground clearance. The camera can intersect walls, trees or roofs. Home restores the overview. Right-click terrain tests the visible surface. A subsequent click replaces an unfinished pick.

## Installation

Keep all files under [scripts](scripts) at their relative paths in the VISE scripts directory. Keep the bundled UI kit and its atlas installed for frame generation. There is no RydeME runtime dependency.

The local runner needs the [pointer plugin](native/rts_pointer.c) for relative motion, wheel zoom and middle drag. Build on Windows x64 with the VISE SDK, [GameInput headers](https://www.nuget.org/packages/Microsoft.GameInput/4.1.327) and Zig. Run `native/build.ps1 -ViseHeaders <sdk/include> -GameInputHeaders <native/include/v0> -OutputDir <build>` and place the tested `rts_pointer.asi` in the VISE plugins folder while the game is closed. Restart the game for a native plugin update. [GameInput](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/input/advanced/input-keyboard-mouse?view=gdk-2610) is read only during a foreground AUTO session with an active lease. The labels and symbols are already included. `native/build-hud.ps1` rebuilds them on Windows.

## Survey credits

The optional travel chart uses locations from [Ober Driver by armaku](https://github.com/armaku-mods/OberDriver), © 2026 armaku, [gtadb.org and contributors](https://gtadb.org) and RydeME R1 annotations and offsets, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The build extracts 1,372 XYZ records, combines them into 1,232 cells of 40 m and renders north-up density and elevation contours. The chart shows sampled areas. It cannot determine road access or exact shorelines. Rebuild with `native/build-chart.ps1 -SurveyPath <path-to-R1-locations/index.luau>`. Appearance and weapon keys were cross-checked against the local VISE catalogue. The editor uses no external spawner at runtime.

## Exit and recovery

Backspace should show **Field clear** after deletion is confirmed. F2, End and camera loss also request unit cleanup. If cleanup remains pending, let the script keep ticking and tap End to retry. Never reload or remove the script or switch saves with a creation or deletion outstanding. A pending VISE spawn can outlive the script.

If no HUD appears, use **End**. The script also requests exit after about two seconds of active ticks without a successful HUD draw. During normal operation it suppresses attack and aim on the exit tick and until both buttons are released. Exit and release the buttons before reloading scripts or changing saves.

Camera cleanup checks which camera is rendering before switching back to gameplay. An unknown result defers cleanup. After four unsuccessful attempts, the script blocks new sessions and requests a manual retry. Release the mouse buttons and **tap End** again. The script cannot retry once unloaded or while native calls are unavailable. The editor never hides, freezes or teleports the player. Streaming focus follows the camera during travel. Home on an empty field and RTS exit clear the editor's focus.

## Offline checks

With Node and luau-web 1.5.1 available, run `node tests/check.mjs` from the repository root. Pass an existing luau-web module path as the first argument if needed. The tests run actual Luau callbacks against fake native results. Native acceptance requires a separate in-game run. See [HANDOFF.md](HANDOFF.md).
