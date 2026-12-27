# GTA VI RTS · Experiment 03

Single-player battlefield editor for **GTA VI 1.0.2.1 and VISE 1.0.0**. Create infantry, command either faction and watch native AI fight through the free camera. [Live evidence, current issues and rollback](HANDOFF.md).

## First battle

Stand on foot well away from traffic and other characters. Press **F2**. Put the center of the view over open ground. Press **5** to place five per side. Wait for **Squads ready** and press **Space**. Backspace clears the field. End returns to gameplay.

Near the Starlet Motel starting position, Home followed by a preset uses the lawn west of the building. This avoids the courtyard where security NPCs can receive a pistol but fail to draw it. Other locations use the current view. Avoid placing soldiers next to the player, on roofs or near parked cars. The player remains vulnerable.

## Editor

| Input | Action |
|---|---|
| 1 / 2 | Blue / Red placement. Left-click clear ground for each soldier during setup |
| 3 | Select mode. Click a marker or drag a box. A mixed box prefers Blue |
| Left panel | Select one soldier or the entire faction. Use the arrow to page through the roster |
| Right-click | Move selected troops in formation or attack a marked enemy. With no selection, mark terrain |
| 4 / 5 / 6 / 7 / 8 / 9 | Stage 3, 5, 10, 20, 30 or 40 per side on an empty field. Larger sizes are stress tests |
| Space | Fight / hold / resume |
| Backspace | Remove script-owned armies including casualties and pending spawns |
| Delete | Discard terrain clicks and stop staging. Already issued orders continue |
| V / H / B | Toggle editor panels / help / legacy diagnostics |
| F2 / End | Toggle RTS / exit and recover |

Use the top number row. The score counts active fighters. Abilities, paths and damage come from the game. Manual placement has no fixed faction cap. VISE requests, available space and game performance still limit what can spawn. Each placement checks terrain, ownership and equipment. If a slot stays blocked, reposition and place the remaining units manually. Never force a reset by unloading a busy script.

## Camera and pointer controls

| Input | Action |
|---|---|
| WASD / Shift | Pan relative to the current heading / move faster |
| Wheel / Z and X | Dolly in and out. Wheel follows the pointer over terrain |
| Middle drag | Orbit and tilt in AUTO |
| Q and E / R and F | Rotate / tilt with keys |
| C / Home | Frame selection or marker / reset view and recenter |
| Page Up / Page Down | Original overhead zoom range of 16–60 m |
| IJKL / Shift | Fallback pointer in AUTO or KEYS / fine control |
| M / T / Y / minus and equals | Input source / timing / invert Y / adjust gain |

The center stays within 45 m of the entry point. Close inspection reaches 3.5 m at the default pitch. Shallow angles have a shorter boom. The camera can intersect walls, trees or roofs. Home restores the overview. Right-click terrain tests the visible surface. A subsequent click replaces an unfinished pick.

## Installation

Keep all files under [scripts](scripts) at their relative paths in the VISE scripts directory. Keep the bundled UI kit and its atlas installed for frame generation. There is no RydeME runtime dependency.

The local runner needs the [pointer plugin](native/rts_pointer.c) for relative motion, wheel zoom and middle drag. Build on Windows x64 with the VISE SDK, [GameInput headers](https://www.nuget.org/packages/Microsoft.GameInput/4.1.327) and Zig. Run `native/build.ps1 -ViseHeaders <sdk/include> -GameInputHeaders <native/include/v0> -OutputDir <build>` and place the tested `rts_pointer.asi` in the VISE plugins folder while the game is closed. Restart the game for a native plugin update. [GameInput](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/input/advanced/input-keyboard-mouse?view=gdk-2610) is read only during a foreground AUTO session with an active lease. The labels and symbols are already included. `native/build-hud.ps1` rebuilds them on Windows.

## Exit and recovery

Backspace should show **Field clear** after deletion is confirmed. F2, End and camera loss also request unit cleanup. If cleanup remains pending, let the script keep ticking and tap End to retry. Never reload or remove the script or switch saves with a creation or deletion outstanding. A pending VISE spawn can outlive the script.

If no HUD appears, use **End**. The script also requests exit after about two seconds of active ticks without a successful HUD draw. During normal operation it suppresses attack and aim on the exit tick and until both buttons are released. Exit and release the buttons before reloading scripts or changing saves.

Camera cleanup checks which camera is rendering before switching back to gameplay. An unknown result defers cleanup. After four unsuccessful attempts, the script blocks new sessions and requests a manual retry. Release the mouse buttons and **tap End** again. The script cannot retry once unloaded or while native calls are unavailable. It never freezes or teleports the player or changes streaming focus.

## Offline checks

With Node and luau-web 1.5.1 available, run `node tests/check.mjs` from the repository root. Pass an existing luau-web module path as the first argument if needed. The tests run actual Luau callbacks against fake native results. Native acceptance requires a separate in-game run. See [HANDOFF.md](HANDOFF.md).
