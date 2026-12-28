# GTA VI RTS · Experiment 03

A single-player battlefield editor for **GTA VI 1.0.2.1 and VISE 1.0.0**. Fly across the map, deploy infantry, send squads into buildings or shuttles and watch Rockstar AI fight. [Evidence, issues and rollback](HANDOFF.md).

## First battle

Start on foot away from traffic. Press **F2**, then **T** and choose **Meadow**. Press **5** on an empty field for 5v5. Combat starts automatically when the preset finishes deploying. **Shift+C** orbits the fight, **Shift+H** toggles the panels, and WASD releases the camera. **Backspace** resets the field. Wait for **Field clear** before leaving with **End**.

For large battles, try **9** at Meadow. Allow time for all 80 soldiers to load. The editor stages battle presets one soldier at a time and retries blocked slots. Manual placement has no fixed team cap. Game performance, free space, streaming and native request limits still apply. The player stays at the starting position and remains vulnerable.

## Build a squad

1. Choose **Teams** to set up two to four ownership teams and their mutual relations. Click a coloured card at the top left to select that team's troops and set the default placement destination. **Comma** and **period** cycle through the active teams.
2. In the right-hand **Catalogue**, open **Units → Personnel** or **Groups**. **Faction** filters the roster. Police includes Police and SWAT. Mafia, Security, Cartel, Dealer, Rangers and Kingfishers have their own collections. Browsing leaves team ownership and the current troop selection unchanged.
3. Select a row to inspect its role and kit. Search accepts letters, digits and spaces, ignores case and can find a weapon such as K17. Press **Enter** to leave search. **Loadout** sets the appearance, weapon and armor for new infantry on the destination team.
4. Check **Place on**. Click the destination to cycle teams without changing your command selection. Click **Place Unit**, **Place Group** or **Place Van**, then left-click clear terrain. Hold **Shift** while placing to repeat. Right-click or press **Esc** to cancel.

**Groups** can reinforce a live fight. The [catalogue](docs/ui-preview/compact-catalogue/README.md) now includes 12 personnel roles and 15 group presets. Infantry team (3) and Infantry squad (5) use the chosen role and team kit. The other 13, from SWAT pair to River crew, keep their assigned roles and weapons. **Units → Vehicles** offers a shared Vapid Shuttle.

**Groups → Build** starts with a copy of the selected group. Choose two to five people. Select each member on the left, then set appearance, weapon and armor. Choose Block, Line, Column or Wedge. Use **Back** and **Next** to choose one of nine slots from **Alpha** through **India**. Click **Name** and type up to 12 letters, digits or spaces. Enter keeps the name, Esc cancels the text edit and an empty name uses the slot label. Saving over an occupied slot takes a second click. Find the squad in **Groups → Saved**, check **Place on**, then use **Place Group**. Editing a copy leaves deployed troops alone.

VISE stores the squad name, formation and member kits in the `squads` key of `scripts/.data/rts_mouse.json`. Saves use the script storage API and disk writes are asynchronous. Keep that file when updating. Newer or malformed squad records prevent overwriting the library. Existing valid entries can still be used when readable. Builds with memory-only recipes require those squads to be entered once in the new builder.

**Modules** lets you choose different Blue and Red lineups. Click each team row and pick a built-in or saved squad. Choose **Loadout** to return to the team's infantry kit. Select a battle size, then **Stage Battle** on a clear field. Each side cycles through its members in order until its ranks are full. A 3v3 uses only the first three members of a five-person squad. Staging keeps the battle's rank positions. Number keys and the **Battles** menu continue using team loadouts. The menu also supports three or four active teams.

The preview estimates each group member's position. Once the ground click resolves, each slot keeps its own world coordinates and kit while the camera moves. Terrain checks run one at a time. Up to five loading and tracked creation jobs can overlap, so soldiers can appear at different times. Blocked slots get bounded retries. If the group deploys with incomplete equipment, the HUD reports how many kits were verified. Try stock armor for models that cannot accept the requested percentage. **Cancel** keeps deployed soldiers and drains outstanding requests. Use **Backspace** to remove the whole field.

## Command selected troops

Left-click a soldier, squad badge or shortcut. Drag a box for several units or Shift-click to adjust the selection. **G** groups teammates and **Shift+G** splits them. **Roster** provides individual access to squad members. Left-click empty ground to deselect. Right-click to move, attack a hostile unit, board a friendly shuttle or use a marked entrance.

The bottom-left dock shows the selection, health, orders and feedback. **Move** and **Attack Move** take a left-click destination. **Follow** tracks the selection with the camera. Double-click a unit or choose **Edit** to change equipment, speed or engagement rules. **Formation** can move a squad immediately when valid positions are available. Armor support varies by model.

**Control groups** remember the selected soldiers in nine slots per team until Field clear or exit. Press **Ctrl+1–9** to assign and **Shift+1–9** to recall. **Ctrl+Shift+1–9** clears a slot. A recall skips unavailable soldiers and leaves current orders running. A vehicle requires the same full, verified crew. Place on and faction browsing do not move a group to another team.

**Waypoints** use **Shift+right-click** on clear ground or **Shift+left-click** on empty terrain with soldiers selected. Shift-clicking a soldier still adjusts selection. Start a route with Move, Attack Move, Patrol or Drive. Add up to eight destinations including the active one. Use **Attack Move** and Shift-click a destination to queue an attacking leg. Ordinary accepted orders replace the route. Stop cancels pending clicks and the remaining route. A failed leg ends that soldier's route. The camera can move while the ground check runs.

| Order | Behaviour |
|---|---|
| Move | Prioritises the destination over automatic combat. A new move replaces the old route. |
| Attack Move | Pauses for visible enemies and resumes each formation slot after contact ends. A stalled soldier can try a short sidestep once. |
| Stop (X or More → Stop) | Cancels the selected route and suppresses automatic targeting until a new order. A seated driver brakes with the crew aboard. Stopping during boarding uses the safe unload path. Wait for doorway, equipment or unconfirmed seat transitions to finish before retrying. |
| Patrol (Z or More → Patrol) | Click a destination, then Shift-click additional points. Each soldier visits the points, returns to their original position and repeats. A visible hostile can interrupt the current leg. Patrol resumes it after contact ends. |
| Hold | Stops eligible selected infantry and defends against visible enemies. Other troops keep fighting. Move, Attack Move or a manual attack replaces Hold. Boarding, equipment changes and doorway crossings take priority. |
| Garrison | Uses a verified entrance. Occupants defend visible contacts from inside. |

Outdoor contact checks use **42 m for K17**, **50 m for PD-90** and **65 m for FRA, Duke 556, M350 and Goodwin**. Garrison uses 45 m. Attack Move allows an existing contact another 10 m and 1.5 seconds behind cover. Mobile fighters can approach more distant targets. GTA controls aiming, shooting and damage. A soldier may close the distance before firing. If GTA drops an automatic pursuit and the soldier has stopped firing and closing the distance, the editor can try up to three short approaches over checked ground. Hold, Garrison, explicit attacks and movement orders keep their own rules.

Hostile teams engage automatically. Use **Edit → Engagement** to change the rules for a selection.

| Engagement | Targets |
|---|---|
| Diplomacy | Hostile RTS teams only. Default |
| Free fire | All other RTS teams, including allies |
| Rampage | Other teams and eligible civilian and police NPCs within 45 m. This can cause collateral damage. It excludes teammates, the player and protected actors |

**Police and SWAT.** If the game treats opposing officers as friendly, the editor shows **Police clash** and checks other enemies. Mix in a non-police role such as Security. Both sides can still move. A Police/SWAT-only battle can remain undecided. [Test results](docs/testing/phase-1.md).

Rampage is opt-in per selection. Attack Move may stop for a visible street target under this policy. A normal Move takes priority over street targeting. Only owned RTS actors receive orders. After observed gunfire, the editor checks for nearby police before trying to send up to two tracked officers. It never sets the player's wanted level or takes control of bystanders. The game's own response may vary.

## Quick controls

| Input | Action |
|---|---|
| Comma / period | Select the previous / next team and set its placement destination |
| 1 / 2 / 0 | Arm Blue / Red infantry placement or a shuttle for the destination team |
| 3 / Esc | Return to command mode / close a menu, cancel a tool or clear the selection |
| 4 / 5 / 6 / 7 / 8 / 9 | Stage 3, 5, 10, 20, 30 or 40 per side on an empty field |
| X / Z | Stop / arm Patrol for the selected troops |
| Shift+ground click | Add a waypoint while commanding troops |
| Ctrl / Shift / Ctrl+Shift with 1–9 | Assign / recall / clear a control group on this team |
| G / Shift+G | Group / split |
| Ctrl+G | Manual door search or use the marked entrance |
| U | Unload selected crews, or all crews with no selection |
| T | Travel chart. Drag or use WASD to pan, scroll to zoom. Click terrain to mark a point, then **Teleport to Waypoint** |
| M / R / O | Open GTA's map / return on the tested build / fly to an existing waypoint |
| Backspace | Clear owned units, casualties, vehicles, responders and pending placements |
| Delete | Clear marked doors, pending picks and staging. Existing orders continue |
| H / Shift+H / B | Controls / toggle panels / diagnostic display |
| F2 / End | Toggle RTS / exit and recover |

Use the top number row. Tab and Alt retain their game bindings. Panels capture clicks, and the wheel scrolls the catalogue when the pointer is over it. Search captures typing and Backspace until you leave the field.

## Finding a battlefield

**F2 starts in free flight.** Fly directly to any streamed area, even with troops deployed. Shift immediately switches to fast travel and releasing it restores normal speed. Zoom out to cover more ground. Location shortcuts travel immediately. Chart marks are local to the open chart. Click **Teleport to Waypoint** or press **O** to travel to a mark. Close with T, Esc or right-click to discard it. **N** is an optional higher survey view. Press it again over dry, stable terrain to set a new local Home point, or just choose a deployment tool. A placement or order works directly from the survey view.

**Using GTA's map.** Press **M** from the editor or the travel chart. Pan to a destination, press **Shift** to set it on the tested keyboard layout, then **R** to return. Click **Teleport to Waypoint** on the toolbar or chart, or press **O**. On the chart, **Use GTA GPS** replaces a temporary mark with the game's waypoint. Existing waypoints never move the camera automatically. GTA's full map pauses simulation. The RTS travel chart uses a separate location survey and keeps the simulation running.

Locations include West Lawn for infantry, North Field for a shuttle road, Motel for the office door and Meadow for large battles. The distance is measured from the player’s starting position. The editor leaves the player there.

**Pin** remembers the current scout point or field centre for this F2 session. **Go** revisits it. **Home** on an empty field returns streaming focus to the player. Use the roster and **C** to revisit deployed units.

If collision data disappears after travel, the editor can recheck the destination and missing formation slots for up to 2.4 seconds while it owns streaming focus. For a distant missing surface it can repeat the same ray twice. Only a verified hit can issue an order. A replacement click cancels the wait. A recovered distant order can keep its street loaded for up to 15 seconds if the view stays still. If you see **Ground unavailable - retry**, fly closer and choose a clear spot. An angled view can hit a roof or traffic before the intended street.

## Boarding and driving

Place a shuttle on a clear road. Select up to six teammates and right-click the shuttle, or select an empty shuttle and choose **Pick Crew**. Right-click clear road ahead or choose **Drive** and left-click. You can queue a route during boarding. Shift-click clear road to extend it. Each leg waits for the previous stop to be confirmed and rechecks the crew and road. Use **X** to stop or **U** to unload. Give fresh foot orders once everyone is out. Park before changing the engine or driving style in **Edit**.

With infantry selected, open **Vehicles** in the squad dock.

- **Parked Car** requests entry to an empty, unlocked parked car. Click the vehicle directly in a crowded lot. A ground click works when only one car is within four metres.
- **Hijack** attempts a stopped civilian car. **Nearest Driver** watches for stopped traffic within 32 metres for up to ten seconds. **Nearest Car** checks once for an empty vehicle. Esc or right-click cancels the search. An eligible locked, empty car allows one native break-in attempt and may stay unlocked. The player's last vehicle, mission vehicles and cars with unrelated passengers are excluded.

The HUD shows confirmed seats over reserved crew. Distant passengers can walk closer and a stalled passenger can try one spare door. Once the driver is confirmed, squad members without a seat can split off on foot. A grouped passenger who times out safely on foot can also split off. The verified crew can then continue its queued drive. A failed driver, an ungrouped boarding failure or an unexpected passenger cancels that route. Borrowed cars stay unowned and survive reset.

If a soldier appears to be in an unverified vehicle, orders to that soldier wait for confirmed footing. Other units can continue. The editor never adopts the unknown vehicle. A squadmate whose footing cannot be verified can remain grouped. Use the roster to select that soldier separately. A lost identity or uncertain seat can still block cleanup.

## Buildings and Room View

Select infantry and frame an entrance. Right-click a marked door or use **Garrison** to search nearby and send the original selection. Changing the selection cancels a pending search. **Ctrl+G** runs a manual search or uses the marker. The editor never unlocks building doors. A stalled crossing can retry through the middle once. Obstacles, unloaded rooms and the navmesh can block entry.

GTA must confirm the interior and room. Select an occupant or squad and press **C** or choose **Room View** in the dock, under **More** when present. Press **C** again to restore the previous camera. Use **Exit** at the marked door or move outside. A holstered weapon can prevent combat. Near Starlet Motel, try West Lawn instead of the courtyard.

## Camera and pointer controls

| Input | Action |
|---|---|
| WASD / Shift | Fly level with a gentle start and immediate stop. Hold Shift for instant fast travel |
| Wheel | Fine zoom toward the pointer over terrain. One notch moves about 2.3 m inward at the default view and at most 5.6 m at survey height |
| Q / E | Descend / ascend without turning, including through walls or roofs |
| Z / X | Patrol / Stop for a selection. Neither key moves the camera |
| Middle drag | Look around from a fixed position in AUTO |
| R / F | Tilt down / up |
| C / Home | Frame selection or marker / reset view and recenter |
| Shift+C | Follow selected troops, including passengers. With no selection, orbit the fight |
| Shift+H during follow | Toggle the score-only view. Restore markers with Shift+H or release follow with WASD before orders or Backspace |
| Page Up / Page Down | Zoom toward or away from the centre |
| IJKL / Shift | Fallback pointer in AUTO or KEYS / fine control |
| Minus and equals | Adjust gain. In diagnostics M / T / Y change source / timing / invert Y |

There is no fixed battlefield radius. The engine must provide ground, collision, pathing and a valid environment for each action. Distant areas may stop simulating until the camera returns. Free flight can zoom to 0.65 m at the default pitch. There is no automatic ground clearance. The camera can intersect walls, trees or roofs. Home restores the overview. Right-clicking terrain tests the visible surface. A new ordinary order replaces an unfinished pick. Shift-clicking open ground queues the next destination while the previous check finishes. A right-click on a shuttle can still board it with Shift held.

## Installation

For this development checkpoint, copy the entire [scripts](scripts) tree into the VISE scripts directory, preserving relative paths. The set contains **20 Luau files and 48 PNGs**. Keep `rts_mouse.luau`, the 19 libraries, `lib/rts_symbols.png`, `lib/rts_chart.png` and all 46 files in `lib/rts_icons/` together. Keep VISE's bundled UI kit and atlas installed for the game-sprite renderer. There is no RydeME runtime dependency.

Keep the matching [RTS Pointer 0.4.0](native/rts_pointer.c) plugin for relative motion, wheel zoom and middle drag. For a new build, use Windows x64 with the VISE SDK, [GameInput headers](https://www.nuget.org/packages/Microsoft.GameInput/4.1.327) and Zig. Run `native/build.ps1 -ViseHeaders <sdk/include> -GameInputHeaders <native/include/v0> -OutputDir <build>`. Install `rts_pointer.asi` in the VISE plugins folder with the game closed. [GameInput](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/input/advanced/input-keyboard-mouse?view=gdk-2610) is read only during a foreground AUTO session with an active lease.

The runtime artwork is included. On Windows, `native/build-hud.ps1` reads the [supplied artwork package](docs/ui-preview/compact-catalogue/README.md) and regenerates the combined atlas, Luau bounds and individual overlay icons. Keep the original ZIP in the repository for regeneration.

## Survey credits

The optional travel chart uses locations from [Ober Driver by armaku](https://github.com/armaku-mods/OberDriver), © 2026 armaku, [gtadb.org and contributors](https://gtadb.org) and RydeME R1 annotations and offsets, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The build extracts 1,372 XYZ records, combines them into 1,232 cells of 40 m and renders north-up density and elevation contours. The chart shows sampled areas. It cannot determine road access or exact shorelines. Rebuild with `native/build-chart.ps1 -SurveyPath <path-to-R1-locations/index.luau>`. Appearance and weapon keys were cross-checked against the local VISE catalogue. The editor uses no external spawner at runtime.

## Exit and recovery

Backspace requests cleanup. F2, End and camera loss also request it. Every outstanding creation keeps its own request ID until a terminal result arrives. The editor checks each exact handle, model, ownership, assigned group and seat state before removal. Late results remain tracked even after other deletions exhaust their retries.

Wait for **Field clear**. If cleanup remains pending, let the script keep ticking and tap **End** to retry. After a stalled cleanup, each new End press allows one extra normal exit attempt for a live, verified rider in a stopped vehicle. A dead or unverified occupant can leave cleanup pending. Never hot-reload during a live encounter. Never reload or remove the script or switch saves with a creation or deletion outstanding. A pending VISE spawn can outlive the script.

If no HUD appears, use **End**. The script also requests exit after about two seconds of active ticks without a successful HUD draw. During normal operation it suppresses attack and aim on the exit tick and until both buttons are released. Exit and release the buttons before reloading scripts or changing saves.

Camera cleanup checks which camera is rendering before switching back to gameplay. An unknown result defers cleanup. After four unsuccessful attempts, the script blocks new sessions and requests a manual retry. Release the mouse buttons and **tap End** again. The script cannot retry once unloaded or while native calls are unavailable. The editor never hides, freezes or teleports the player. Streaming focus follows the camera during travel. Home on an empty field and RTS exit clear the editor's focus.

## Offline checks

With Node and luau-web 1.5.1 available, run `node tests/check.mjs` from the repository root. Pass an existing luau-web module path as the first argument if needed. The tests run actual Luau callbacks against fake native results. The [integrated test record](docs/testing/integrated-milestone.md) covers live orders, city recovery, transport limitations and the 40v40 comparison. See [HANDOFF.md](HANDOFF.md) for the installed revision and rollback.
