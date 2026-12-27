# GTA VI RTS · Experiment 03

Single-player battlefield editor for **GTA VI 1.0.2.1 and VISE 1.0.0**. Find a battlefield, deploy Blue and Red infantry, move them by shuttle or on foot and watch Rockstar AI fight from the free camera. [Live evidence, current issues and rollback](HANDOFF.md).

## First battle

Stand on foot well away from traffic and other characters. Press **F2**, fly with **WASD** and hold **Shift** for longer trips. Scroll to change height. Center the view on open ground. Press **5** to place five per side. Wait for **Squads ready** and press **Space**. Backspace clears the field. End returns to gameplay.

Near the Starlet Motel starting position, Home followed by a preset uses the lawn west of the building. This avoids the courtyard where security NPCs can receive a pistol but fail to draw it. For a remote start, click **Meadow** in Locations or simply fly anywhere with open ground. Other locations use the current view. Avoid placing soldiers next to the player, on roofs or near parked cars. The player remains vulnerable.

**Watch a large battle.** On an empty field, click **Meadow**. Press **9** once and let both counters reach 40. Press **Space**, then **Shift+C** for the orbit and **Shift+H** for an unobstructed view with the score. Repeat **Shift+H** to see unit markers again. WASD releases the tracking camera.

## Editor

| Input | Action |
|---|---|
| 1 / 2 | Blue / Red placement. Left-click clear ground for each soldier during setup |
| 0 | Place a shuttle for the last chosen side. The van buttons choose Blue or Red directly |
| U | Unload selected crews or all crews if no troops are selected |
| G | Find an unlocked door around the view, then order selected troops inside |
| 3 | Select mode. Click a soldier, van body or marker, or drag a box. A mixed box prefers Blue |
| Left panel | Select one soldier or the entire faction. Use the arrow to page through the roster |
| Right-click | Move selected troops in formation or attack a marked enemy. With no selection, mark terrain |
| 4 / 5 / 6 / 7 / 8 / 9 | Stage 3, 5, 10, 20, 30 or 40 per side on an empty field. Larger sizes are stress tests |
| Space | Fight / hold / resume |
| Backspace | Remove script-owned armies including casualties and pending spawns |
| Delete | Clear the marked door and terrain clicks and stop staging. Already issued orders continue |
| Shift+H / H / B | Toggle editor panels / switch help or roster / legacy diagnostics |
| F2 / End | Toggle RTS / exit and recover |

Use the top number row. The score counts active fighters. Abilities, paths and damage come from the game. Manual placement has no fixed faction cap. VISE requests, available space and game performance still limit what can spawn. Each placement checks terrain, ownership and equipment. If a slot stays blocked, reposition and place the remaining units manually. Never force a reset by unloading a busy script.

## Finding a battlefield

**F2 starts in free flight.** Fly directly to any streamed area, even with troops deployed. Shift accelerates while held. Zoom out to cover more ground. **O** uses an existing in-game waypoint. **N** is an optional higher survey view. Press it again over dry, stable terrain to set a new local Home point, or just choose a deployment tool. A placement or order works directly from the survey view.

Locations include West Lawn for infantry, North Field for a shuttle road, Motel for the office door and Meadow for large battles. The distance is measured from the player’s starting position. The editor leaves the player there.

**Pin** remembers the current scout point or deployed field center for the current F2 session. **Go** revisits it. **Home** on an empty field returns the streaming focus to the player. Use the roster and **C** to revisit deployed units. A new two-army preset needs an empty roster. Streaming, local geometry, water, traffic, weapon restrictions and the navmesh all matter. A ready anchor cannot guarantee a valid spawn at every click.

## Shuttles and entrances

- Face along a clear road with Q or E. Place a van in an open area, then select up to six same-side infantry. Right-click its badge to board. Wait for the driver and passenger count. Click the van body, drag a box over it or select a seated passenger. Right-click clear road ahead to drive. You can queue the destination during boarding. Use **U** to unload before starting a fight. Long detours and blocked routes can interrupt a trip.
- Center the view on a building, press **G** and look for a gold door. Select troops outside and press **G** again or right-click the door. An **IN** row means the game reported a room beyond the threshold. Select just that soldier and press **C** for a room-level view. **Home** restores the overhead camera. Right-click open ground outside to leave. A locked or inaccessible entrance is never forced.
- **H** beside a soldier means holstered. Troops can move, board and enter buildings in some restricted areas. They need a drawn weapon to fight. **D** and **P** indicate driver and passenger assignments.

## Camera and pointer controls

| Input | Action |
|---|---|
| WASD / Shift | Pan relative to the current heading / move faster |
| Wheel / Z and X | Dolly in and out. Wheel follows the pointer over terrain |
| Middle drag | Orbit and tilt in AUTO |
| Q and E / R and F | Rotate / tilt with keys |
| C / Home | Frame selection or marker / reset view and recenter |
| Shift+C | Follow selected troops, including passengers. With no selection, orbit the fight |
| Shift+H during follow | Toggle the score-only view. Mouse orders are disabled while markers are hidden |
| Page Up / Page Down | Original overhead zoom range of 16–60 m |
| IJKL / Shift | Fallback pointer in AUTO or KEYS / fine control |
| M / T / Y / minus and equals | Input source / timing / invert Y / adjust gain |

There is no fixed battlefield radius. The engine must provide ground, collision, pathing and a valid environment for each action. Distant areas may stop simulating until the camera returns. Close inspection reaches 3.5 m at the default pitch. Shallow angles have a shorter boom. The camera can intersect walls, trees or roofs. Home restores the overview. Right-click terrain tests the visible surface. A subsequent click replaces an unfinished pick.

## Installation

Keep all files under [scripts](scripts) at their relative paths in the VISE scripts directory. Keep the bundled UI kit and its atlas installed for frame generation. There is no RydeME runtime dependency.

The local runner needs the [pointer plugin](native/rts_pointer.c) for relative motion, wheel zoom and middle drag. Build on Windows x64 with the VISE SDK, [GameInput headers](https://www.nuget.org/packages/Microsoft.GameInput/4.1.327) and Zig. Run `native/build.ps1 -ViseHeaders <sdk/include> -GameInputHeaders <native/include/v0> -OutputDir <build>` and place the tested `rts_pointer.asi` in the VISE plugins folder while the game is closed. Restart the game for a native plugin update. [GameInput](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/input/advanced/input-keyboard-mouse?view=gdk-2610) is read only during a foreground AUTO session with an active lease. The labels and symbols are already included. `native/build-hud.ps1` rebuilds them on Windows.

## Exit and recovery

Backspace should show **Field clear** after deletion is confirmed. F2, End and camera loss also request unit cleanup. If cleanup remains pending, let the script keep ticking and tap End to retry. Never reload or remove the script or switch saves with a creation or deletion outstanding. A pending VISE spawn can outlive the script.

If no HUD appears, use **End**. The script also requests exit after about two seconds of active ticks without a successful HUD draw. During normal operation it suppresses attack and aim on the exit tick and until both buttons are released. Exit and release the buttons before reloading scripts or changing saves.

Camera cleanup checks which camera is rendering before switching back to gameplay. An unknown result defers cleanup. After four unsuccessful attempts, the script blocks new sessions and requests a manual retry. Release the mouse buttons and **tap End** again. The script cannot retry once unloaded or while native calls are unavailable. The editor never hides, freezes or teleports the player. Streaming focus follows the camera during travel. Home on an empty field and RTS exit clear the editor's focus.

## Offline checks

With Node and luau-web 1.5.1 available, run `node tests/check.mjs` from the repository root. Pass an existing luau-web module path as the first argument if needed. The tests run actual Luau callbacks against fake native results. Native acceptance requires a separate in-game run. See [HANDOFF.md](HANDOFF.md).
