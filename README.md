# GTA VI RTS — Mouse experiment 01.1

This standalone Luau prototype tests whether the game's look controls can drive a precise RTS pointer. It targets VISE 1.0.0 and GTA VI 1.0.2.1. Version 01.1 has been tested offline. Real mouse routing and camera recovery still need in-game verification.

**For the later in-game test**, the only runtime file is [scripts/rts_mouse.luau](scripts/rts_mouse.luau). It belongs in the runner's top-level `scripts` directory when ready. Leave the tests here. There are no companion plugins, asset files or mod dependencies beyond the standard VISE bundle and its HUD overlay.

## First run

1. Stand unarmed on foot in a quiet open area, outside missions, away from overhead structures. Close menus and turn off other camera mods. The world stays live. The player can still take damage.
2. Tap **F7**. Expect a white crosshair at center, a diagnostic panel at upper left and a north-up view tilted 72 degrees down. **End** exits. F7 also toggles off.
3. With controllers at rest and no keys held, move only the mouse slowly left and right, then up and down. Check for smooth motion, drift when stopped, and changes in **U** or **N**. Try fast sweeps. Leave **RATE** on for the first run.
4. Hold the left button and drag in each direction. Look for a green box and a single increment of Drag on release. Right-click for an amber pulse. Exit if either click fires, aims or triggers another game action. These are screen-only tests. No NPCs, world picking or unit orders are involved.
5. Pan, zoom and reset. Release all buttons and exit. Confirm the normal camera, movement, aiming and HUD return. Repeat F7 once to check re-entry.

| Input | Action |
|---|---|
| F7 / End | Toggle / exit |
| WASD | Pan within 45 m of the starting point |
| Page Up / Page Down | Lower / raise the camera, 16–60 m above the starting elevation |
| Home | Reset camera and recenter pointer |
| M | Cycle AUTO, UNBOUND, NORMAL, PAD, KEYS |
| T | Switch look timing between RATE and DELTA |
| Minus / equals | Halve / double cursor speed |
| Y | Reverse the vertical pointer axis |
| IJKL | Move the pointer in KEYS mode |

## Reading the input panel

- **U** and **N** are unbound and normal game look inputs. **Pad** shows the right stick. AUTO ignores small signals per axis (up to 0.01 for look, 0.04 for pad). It takes both axes from the strongest source and gives the current source a 20% preference until motion stops. **Last** shows the last moving source. Peaks include noise before filtering and accumulate throughout one activation.
- **RATE** treats the look signal as a sustained speed. If the same physical sweep moves the pointer less at higher frame rates, try **DELTA**. It treats each look sample as displacement, with sensitivity matched to RATE at 60 Hz. The pad and keyboard always use RATE. T changes only how U and N are interpreted.
- The script samples mouse buttons during script ticks and HUD draws. A press held across both counts once. Very short clicks between all samples can still be missed.
- Use M to isolate each source. In KEYS mode use IJKL to verify the crosshair independently. For a clean mouse-only reading, exit and enter again before moving only the mouse. Some runners also map IJKL to look input.
- Note the active mode, timing, peak readings, inverted axes, drift and whether the player reacted to clicks. The existing VISE log records activation, mode changes, errors and an exit summary under `[RTS Mouse]`. No continuous input trace is saved.

## Exit and recovery

If no HUD appears, use **End**. The script also requests exit after about two seconds of active ticks without a successful HUD draw. During normal operation it suppresses attack and aim on the exit tick and until both buttons are released. Exit and release the buttons before reloading scripts or changing saves.

Camera cleanup checks which camera is rendering before switching back to gameplay. An unknown result defers cleanup. After four unsuccessful attempts, the script blocks new sessions and requests a manual retry. Release the mouse buttons and **tap End** again. The script cannot retry once unloaded or while native calls are unavailable. It never freezes or teleports the player or changes streaming focus.

## Offline checks

With Node and `luau-web` 1.5.1 available, run `node tests/check.mjs`. An optional argument can point to an existing luau-web module entry file. The harness compiles the standalone file and exercises its callbacks against simulated input, HUD, camera and lifecycle events. These checks cannot validate native mouse routing, visual alignment, frame pacing or gameplay input suppression.
