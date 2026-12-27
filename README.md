# GTA VI RTS — Experiment 03 · Infantry combat

**[ChatGPT and Codex handoff](HANDOFF.md)** · [Offline checks](#offline-checks) · [Exit and recovery](#exit-and-recovery)

Build two squads on foot, direct either side and let Rockstar's AI fight from the overhead view. With no units selected, right-click still places the Experiment 02 diamond.

**Offline tests passed. Live 5v5 is unverified.** The target is VISE 1.0.0 with its HUD overlay on GTA VI 1.0.2.1. See the [handoff](HANDOFF.md) for the current test session.

The standalone runtime is [scripts/rts_mouse.luau](scripts/rts_mouse.luau) and all four modules in [scripts/lib](scripts/lib). Preserve those paths. Only the offline harness needs Node.

## Battle controls

| Input | Action |
|---|---|
| 1 / 2 | Choose Blue / Red placement during setup. Left-click open ground for each unit |
| 3 | Return to selection mode. Left-click a dot or drag a box. Click empty space to deselect |
| Right-click ground | Send the selection to a small formation around the diamond |
| Right-click enemy dot | Focus the selection on that unit and start both sides fighting |
| Space | Start automatic combat or cease fire and hold position |
| Backspace | Reset both armies, including casualties and queued spawns. Stay overhead |

Use the top number row. Both sides are selectable. A mixed box chooses Blue. Wait for a surface result before clicking again because newer clicks replace unfinished rays. Count the colored dots and watch the ready totals before starting. Keep placements a few metres apart and away from the player. A yellow ring marks each selection. The bar above a dot shows health. Movement takes priority until arrival or failure, then automatic combat resumes if live.

## Later in-game checklist

Run the camera checks first, then the [progressive infantry checks](HANDOFF.md#live-acceptance).

1. Stand unarmed on foot in a quiet open area, outside missions, away from overhead structures. Close menus and turn off other camera mods. The world stays live. The player can still take damage.
2. Tap **F2**. Expect a white crosshair at center, a diagnostic panel at upper left and a north-up view tilted 72 degrees down. **End** exits. F2 also toggles off.
3. With controllers at rest and no keys held, move only the mouse slowly left and right, then up and down. Check for smooth motion, drift when stopped, and changes in **Last**. Try fast sweeps. Leave **RATE** on for the first run.
4. Drag with the left button. Look for a green box. Right-click an identifiable spot on pavement. **Exit if either button fires, aims or triggers another game action.**
5. An amber pulse acknowledges the click. A green diamond and XYZ indicate a surface hit. Try the center, corners and a slope. Pan and zoom while watching the same spot. Pan offscreen, then use Home to return. Check that the first pan keeps the initial 34 m altitude.
6. Try a wall, vehicle and water. Record the panel message if a surface is unexpectedly accepted or rejected. Right-click twice quickly, then use Delete. An older marker should never reappear.
7. Release all buttons and exit. Confirm the normal camera, movement, aiming and HUD return. Repeat F2 once and check that the marker is gone.

The diamond is a HUD projection of a collision point. A roof or bridge can qualify. An obstacle can hide the ground while the diamond stays visible. Walkability, route availability and streaming outside the local area remain untested.

## Camera and pointer controls

| Input | Action |
|---|---|
| F2 / End | Toggle / exit |
| Left drag | Draw the selection rectangle |
| Right click / Delete | Replace the marker / clear it and discard pending picks. Delete leaves issued tasks intact |
| WASD | Pan within 45 m of the starting point |
| Page Up / Page Down | Lower / raise the camera, 16–60 m above the starting elevation |
| Home | Reset camera and recenter pointer while retaining the destination |
| M | Cycle AUTO, UNBOUND, NORMAL, PAD, KEYS |
| T | Switch look timing between RATE and DELTA |
| Minus / equals | Halve / double cursor speed |
| Y | Reverse the vertical pointer axis |
| IJKL | Move the pointer in KEYS mode |

## Reading the input panel

- **U** and **N** are unbound and normal game look inputs. **Pad** shows the right stick. AUTO ignores small signals per axis (up to 0.01 for look, 0.04 for pad). It takes both axes from the strongest source and gives the current source a 20% preference until motion stops. **Last** shows the last moving source. Peaks include noise before filtering and accumulate throughout one activation.
- **RATE** treats the look signal as a sustained speed. If the same physical sweep moves the pointer less at higher frame rates, try **DELTA**. It treats each look sample as displacement, with sensitivity matched to RATE at 60 Hz. The pad and keyboard always use RATE. T changes only how U and N are interpreted.
- The overlay samples mouse buttons on script ticks and HUD draws. If frame generation disables the overlay, the bundled VISE UI kit draws a compact panel using game sprites. That path samples once per tick and omits the detailed input rows. Very short clicks between samples can still be missed.
- Use M to isolate each source. In KEYS mode use IJKL to verify the crosshair independently. For a clean mouse-only reading, exit and enter again before moving only the mouse. Some runners also map IJKL to look input.
- Note the active mode, timing, peak readings, inverted axes, drift and whether the player reacted to clicks. The existing VISE log records activation, mode changes, errors and an exit summary under `[RTS Mouse]`. No continuous input trace is saved.

## Exit and recovery

Backspace should show **Field clear** after deletion is confirmed. F2, End and camera loss also request unit cleanup. If cleanup remains pending, let the script keep ticking and tap End to retry. Never reload or remove the script or switch saves with a creation or deletion outstanding. A pending VISE spawn can outlive the script.

If no HUD appears, use **End**. The script also requests exit after about two seconds of active ticks without a successful HUD draw. During normal operation it suppresses attack and aim on the exit tick and until both buttons are released. Exit and release the buttons before reloading scripts or changing saves.

Camera cleanup checks which camera is rendering before switching back to gameplay. An unknown result defers cleanup. After four unsuccessful attempts, the script blocks new sessions and requests a manual retry. Release the mouse buttons and **tap End** again. The script cannot retry once unloaded or while native calls are unavailable. It never freezes or teleports the player or changes streaming focus.

## Offline checks

With Node and `luau-web` 1.5.1 available, run `node tests/check.mjs` from the repository root. An optional argument can point to an existing luau-web entry file. The harness compiles all five Luau files and exercises their callbacks with simulated VISE calls. Expect 30 PASS lines, including 3,240 synthetic terrain picks. See the [handoff](HANDOFF.md) for measurements and remaining native checks.
