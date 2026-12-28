# GTA VI RTS · Experiment 03

A single-player battlefield editor for **GTA VI 1.0.2.1 and VISE 1.0.0**. Fly across the map, deploy infantry, send squads into buildings or shuttles and watch Rockstar AI fight. [Evidence, issues and rollback](HANDOFF.md). The [Carbon Compact Orders guide](docs/ui-preview/phase-5-bottom-left/README.md) links the approved design and [focused native test results](docs/testing/phase-5-carbon.md).

**Development status.** The runtime on `main` matches [17927d8](https://github.com/diskondire/GTA-VI-RTS/commit/17927d87535ffb9b2724031df4fb83ca44c5dbf8). The [airport streaming change](docs/research/airport-streaming.md) passed offline tests and awaits in-game verification. [Field checks](docs/testing/area-live.md) cover P2B and the [Area orders](docs/testing/area-orders.md). Automatic entry has not passed at either tested door. [Scenario scoring](docs/testing/phase-4-scenarios.md) still runs only in tests.

For installation, see [the development build instructions](#installation). To contribute, read [CONTRIBUTING.md](CONTRIBUTING.md). Install only the runtime files described below. The player relocation experiment stays in `experiments/`.

## First battle

Start on foot away from traffic. Press **F2**, open **Map** with **T** and choose **Meadow**. On an empty field press **5** for 5v5. To use the mouse, open **Modules → Quick Battle → Configure**, choose **5v5** and click **Stage Battle**. Combat starts automatically when deployment finishes. **Shift+C** orbits the fight, **Shift+H** toggles the entire RTS display, and WASD releases the camera. **Backspace** resets the field. Wait for **Field clear** before leaving with **End**.

For large battles, try **9** at Meadow. Allow time for all 80 soldiers to load. The editor stages battle presets one soldier at a time and retries blocked slots. Manual placement has no fixed team cap. Game performance, free space, streaming and native request limits still apply. The player stays at the starting position and remains vulnerable.

## Build a squad

1. Open **Teams → Diplomacy** to set up two to four teams and their relationships. Click a command card at the upper right to select that team's troops and set the default placement team. **Comma** and **period** cycle through teams.
2. Open the bottom-left **Catalogue** using its header or **Units** in the top bar. Choose **Units → Personnel** or **Groups**. Use the faction sidebar to browse appearances. Police includes Police, SWAT, Traffic, Beach, Airport and Tactical officers. Mafia, Security, Cartel, Dealer, Rangers and Kingfishers have their own collections. Changing filters cancels placement. The Groups tab remembers each faction’s last preset, saved choice, search and scroll position during this RTS session.
3. Browse up to six cards at a time. Scroll the wheel over the catalogue, drag the scrollbar or click its track to jump. The footer shows the visible range. Select a card to inspect its role and kit. Search accepts letters, digits and spaces, ignores case and can find a weapon such as K17. Press **Enter** to leave search. **Loadout** sets the appearance, weapon and armor for new infantry on the destination team.
4. Check the coloured team button beside **Place**. Click it to cycle placement teams without changing your command selection. Selecting a group card immediately arms placement. Press **1** for Blue or **2** for Red to change the destination without leaving Groups, then left-click to deploy the same group. Switching command cards, pressing comma or period, or cycling the placement team keeps that group and its kit ready. This leaves the destination team’s default loadout and existing soldiers unchanged. Left-click clear terrain to deploy. For a single unit or van, use **Place Unit** or **Place Van** first. Hold **Shift** while placing to repeat. Right-click or press **Esc** to cancel.

**Groups** can reinforce a live fight. The [catalogue](docs/ui-preview/compact-catalogue/README.md#using-the-catalogue) includes 24 personnel roles and 19 group presets. The first two cards show the current role and size, for example **Mafia (3)** and **Mafia (5)**. The other 17 presets keep fixed kits. Older names such as Street crew and Raid team still work in search. **Units → Vehicles** offers a shared Vapid Shuttle.

**Groups → Build** starts with a copy of the selected group. Choose two to five people. Select each member on the left, then set appearance, weapon and armor. Choose Block, Line, Column or Wedge. Use **Back** and **Next** to choose one of nine slots from **Alpha** through **India**. Click **Name** and type up to 12 letters, digits or spaces. Enter keeps the name, Esc cancels the text edit and an empty name uses the slot label. Saving over an occupied slot takes a second click. Find the squad in **Groups → Saved**, click its card, check the placement team, then click clear ground. Editing a copy leaves deployed troops alone.

VISE stores the squad name, formation and member kits in the `squads` key of `scripts/.data/rts_mouse.json`. Saves use the script storage API and disk writes are asynchronous. Keep that file when updating. Newer or malformed squad records prevent overwriting the library. Existing valid entries can still be used when readable. Builds with memory-only recipes require those squads to be entered once in the new builder.

**Modules** contains two battle setups. Pick a card and click **Configure**. **Quick Battle** uses the two team loadouts and supports 3, 5, 10, 20, 30 or 40 per side. **Custom Battle** supports the same two-team sizes, plus three or four teams with 3, 5 or 10 each. Click a team row for a preset or saved squad. **Loadout** restores that team's default kit. Each lineup repeats or truncates to fill its ranks. A 3v3 uses the first three members of a five-person squad. Click **Stage Battle** on a clear field. Number-key presets keep their normal kits. **Menu → Developer Tools** contains the stress presets and diagnostics.

The preview estimates each group member's position. Once the ground click resolves, each slot keeps its own world coordinates and kit while the camera moves. Terrain checks run one at a time. Up to five loading and tracked creation jobs can overlap, so soldiers can appear at different times. Blocked slots get bounded retries. If the group deploys with incomplete equipment, the HUD reports how many kits were verified. Try stock armor for models that cannot accept the requested percentage. **Cancel** keeps deployed soldiers and drains outstanding requests. Use **Backspace** to remove the whole field.

## Command selected troops

Individual markers stay smaller than squad markers and stop growing at close range. Battle outcomes and routine status updates stay in the log. The normal HUD keeps active tool prompts, warnings and field cleanup feedback.

Left-click a soldier or a squad marker, drag a box for several units or Shift-click to adjust the selection. **Teams → Roster** gives access to individual members and squads. **G** forms a physical squad and **Shift+G** disbands it. To deselect, click empty ground or the **X** in Squad Info.

The bottom-right **Squad Info** panel appears beside **Orders** when you select a valid unit or vehicle. Click a member to select them. Right-click ground to **Move**, an eligible opponent to **Attack**, a friendly shuttle to board or a marked entrance to enter. **Attack Move** and **Patrol** take a left-click destination. **Follow** tracks the selection with the camera. Double-click a unit or choose **Edit** for equipment, speed and engagement rules. **Form** opens formation choices. **Hold** means hold position. **Fire** and **Seek** use the two [P2B slots](docs/testing/p2b-orders.md). The earlier `e25def5` has both disabled.

* **Fire** cycles Fire at will → Hold fire → Return fire. A mixed selection resets to Fire at will. The stance belongs to each deployed infantry member. It leaves engagement rules and saved squads alone. Hold fire and Return fire block direct Attack. Return fire requires an observed hostile shot with a matching target.
* **Seek** takes a left-click on clear ground. Ready outdoor infantry at Fire at will sweep the destination and both flanks, react to visible contacts and finish at Stop. The order replaces a route and cannot be extended with Shift. Stop or a new order cancels the sweep. No mounted combat is enabled. See the [automatic passenger fire investigation](docs/research/automatic-passenger-fire.md).

**Control groups** remember soldiers in nine slots per team until Field clear or exit. **Ctrl+1–9** assigns or replaces, **Shift+1–9** recalls and **Ctrl+Shift+1–9** clears a slot. The bottom-centre shields show the active team's assignments. Click to recall, double-click to centre or Ctrl+click to replace. **Group** assigns the next free slot. Group deployments automatically take the first free slot on their team. Full banks keep all existing assignments. **Split** removes selected soldiers from shortcuts and separates their physical squad markers. It leaves other multi-member squads together. Recall skips unavailable soldiers and keeps existing orders. A vehicle requires the same full, verified crew. Placement and faction changes leave the shortcut bank alone.

**Waypoints** use **Shift+right-click** on clear ground or **Shift+left-click** on empty terrain with soldiers selected. Shift-clicking a soldier still adjusts selection. Start a route with Move, Attack Move, Patrol or Drive. Add up to eight destinations including the active one. Use **Attack Move** and Shift-click a destination to queue an attacking leg. Ordinary accepted orders replace the route. Stop cancels pending clicks and the remaining route. A failed leg ends that soldier's route. The camera can move while the ground check runs.

| Order | Behaviour |
|---|---|
| Move | Prioritises the destination over automatic combat. A new move replaces the old route. |
| Attack Move | Pauses for visible enemies and resumes each formation slot after contact ends. A stalled soldier can try a short sidestep once. |
| Stop (X or Orders → Stop) | Cancels the selected route and suppresses automatic targeting until a new order. A seated driver brakes with the crew aboard. Stopping during boarding uses the safe unload path. Wait for doorway, equipment or unconfirmed seat transitions to finish before retrying. |
| Patrol (Z or Orders → Patrol) | Click a destination, then Shift-click additional points. Each soldier visits the points, returns to their original position and repeats. A visible hostile can interrupt the current leg. Patrol resumes it after contact ends. |
| Hold | Stops eligible selected infantry and defends against visible enemies. Other troops keep fighting. Move, Attack Move or a manual attack replaces Hold. Boarding, equipment changes and doorway crossings take priority. |
| Garrison | Uses a verified entrance. Occupants defend visible contacts from inside. |

### Combat tuning

Click **Combat** beside Teams. Adjust the draft and press **Apply**. Orders continue. **Defaults** and **Load A/B** prepare a draft. **Save A/B** stores the draft in memory. Closing discards pending edits. Applied values and presets survive Field clear and F2 until the script reloads. [Measurements and limits](docs/testing/accuracy-orders.md) cover the long approaches.

* **Accuracy bonus** adds 0–25 points to original accuracy, capped at 60 without reducing stronger stock values. Apply checks existing on-foot infantry two per tick. The panel shows one sampled readback and the number verified. Skipped soldiers need another Apply when eligible.
* **Spotting bonus** extends regular outdoor Attack Move checks by 0–10 m. **Scan interval** sets 200–600 ms plus up to 100 ms of stagger. **Dropped task retry** sets the earliest review threshold for an inactive, visible first contact. It cannot force a shot or cancel a burst.
* **Lethal downs** starts on. After recent HP loss in combat it requests zero health once for a verified RTS soldier who stays down with corroborating injury or dying signals on two checks. The engine still has to confirm death. Turn it off and Apply for normal native injury handling. It does not raise damage per hit.

[Long-approach comparisons](docs/testing/red-response.md) show that both direct Attack and Attack Move can pause before firing. Move runs to a destination. Attack Move looks for enemies on the way and can resume its route. Direct Attack focuses a chosen enemy. A sustained hidden assignment may yield to a visible eligible threat. Mobile infantry can try a short checked step after repeated loss of sight. Position changes and firing remain subject to the game's navigation and combat behaviour.

Base outdoor contact checks use **42 m for K17**, **50 m for PD-90** and **65 m for FRA, Duke 556, M350 and Goodwin**. Garrison uses 45 m. The default spotting bonus is zero. A bonus of 8 m makes regular Attack Move check at **50 / 58 / 73 m** for new contacts. It retains existing contacts up to 10 m beyond the base range and allows a 1.5 s sight gap. In a [close encounter](docs/testing/attack-move-live.md), a soldier who turns away with the same verified combat target can wait up to 3.5 s from initial contact before resuming the route. That exception starts within 10 m and can continue out to 20 m. Soldiers can still pass before firing if sight does not return. Recent shots, ammunition use, reloads or knockdowns can delay resuming the route. Mobile fighters can approach more distant targets. GTA controls aiming, shooting and damage. A soldier may close the distance before firing. If GTA drops an automatic pursuit and the soldier has stopped firing and closing the distance, the editor can try up to three short approaches over checked ground. Hold, Garrison, explicit attacks and movement orders keep their own rules.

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
| 1 / 2 | Change group placement to Blue / Red in Groups. Outside Groups, arm a single Blue / Red soldier |
| 0 | Arm a shuttle for the destination team |
| 3 / Esc | Return to command mode / close a menu, cancel a tool or clear the selection |
| 4 / 5 / 6 / 7 / 8 / 9 | Stage 3, 5, 10, 20, 30 or 40 per side on an empty field |
| X / Z | Stop / arm Patrol for the selected troops |
| Shift+ground click | Add a waypoint while commanding troops |
| Ctrl / Shift / Ctrl+Shift with 1–9 | Assign / recall / clear a control group on this team |
| G / Shift+G | Form / disband a physical squad |
| Ctrl+G | Manual door search or use the marked entrance |
| U | Unload selected crews, or all crews with no selection |
| T | Travel chart. Drag or use WASD to pan, scroll to zoom. Click terrain to mark a point, then **Teleport to Waypoint** |
| M / R / O | Open GTA's map / return on the tested build / fly to an existing waypoint |
| Backspace | Clear owned units, casualties, vehicles, responders and pending placements |
| Delete | Clear marked doors, pending picks and staging. Existing orders continue |
| H / Shift+H / B | Controls / toggle the entire RTS display / diagnostics |
| F2 / End | Toggle RTS / exit and recover |

Use the top number row. Tab and Alt retain their game bindings. Panels capture clicks, and the wheel scrolls the catalogue when the pointer is over it. Search captures typing and Backspace until you leave the field.

## Finding a battlefield

**F2 starts in free flight.** Fly directly to any streamed area, even with troops deployed. Shift immediately switches to fast travel and releasing it restores normal speed. Zoom out to cover more ground. Location shortcuts travel immediately. Chart marks are local to the open chart. Click **Teleport to Waypoint** or press **O** to travel to a mark. Close with T, Esc or right-click to discard it. **N** is an optional higher survey view. Press it again over dry, stable terrain to set a new local Home point, or just choose a deployment tool. A placement or order works directly from the survey view.

**Using GTA's map.** Press **M** from the editor or the travel chart. Pan to a destination, press **Shift** to set it on the tested keyboard layout, then **R** to return. Choose **Teleport to Waypoint** on the chart or press **O**. On the chart, **Use GTA GPS** replaces a temporary mark with the game's waypoint. Existing waypoints never move the camera automatically. GTA's full map pauses simulation. The RTS travel chart uses a separate location survey and keeps the simulation running.

Locations include West Lawn for infantry, North Field for a shuttle road, Motel for the office door and Meadow for large battles. The distance is measured from the player’s starting position. The editor leaves the player there.

**Map → Pin Here** remembers the scout point or field centre for this F2 session. **Go to Pin** revisits it. **Scout** and **Set Field** use the same ground checks as **N**. **Home** on an empty field returns streaming focus to the player. Use **Teams → Roster** and **C** to revisit deployed units.

If collision data disappears after travel, the editor can recheck the destination and missing formation slots for up to 2.4 seconds while it owns streaming focus. For a distant missing surface it can repeat the same ray twice. Only a verified hit can issue an order. A replacement click cancels the wait. A recovered distant order can keep its street loaded for up to 15 seconds if the view stays still. If you see **Ground unavailable - retry**, fly closer and choose a clear spot. An angled view can hit a roof or traffic before the intended street.

## Boarding and driving

Place a shuttle on a clear road. Select up to six teammates and right-click the shuttle, or select an empty shuttle and choose **Vehicle → Pick Crew**. Right-click clear road ahead or choose **Vehicle → Drive** and left-click. You can queue a route during boarding. Shift-click clear road to extend it. Each leg waits for the previous stop to be confirmed and rechecks the crew and road. Use **X** to stop or **U** to unload. Give fresh foot orders once everyone is out. Park before changing the engine or driving style in **Edit**.

With infantry selected, open **Vehicle** in the Orders dock.

- **Parked Car** requests entry to an empty, unlocked parked car. Click the vehicle directly in a crowded lot. A ground click works when only one car is within four metres.
- **Hijack** attempts a stopped civilian car. **Nearest Driver** watches for stopped traffic within 32 metres for up to ten seconds. **Nearest Car** checks once for an empty vehicle. Esc or right-click cancels the search. An eligible locked, empty car allows one native break-in attempt and may stay unlocked. The player's last vehicle, mission vehicles and cars with unrelated passengers are excluded.

The shuttle marker counts confirmed riders. Squad Info shows riders against capacity for the shuttle and against reserved crew for a borrowed car. Distant passengers can walk closer and a stalled passenger can try one spare door. Once the driver is confirmed, squad members without a seat can split off on foot. A grouped passenger who times out safely on foot can also split off. The verified crew can then continue its queued drive. A failed driver, an ungrouped boarding failure or an unexpected passenger cancels that route. Borrowed cars stay unowned and survive reset.

If a soldier appears to be in an unverified vehicle, orders to that soldier wait for confirmed footing. Other units can continue. The editor never adopts the unknown vehicle. A squadmate whose footing cannot be verified can remain grouped. Use the roster to select that soldier separately. A lost identity or uncertain seat can still block cleanup.

## Buildings and Room View

Select infantry and frame an entrance. Right-click a marked door or use **Garrison** to search nearby and send the original selection. Changing the selection cancels a pending search. **Ctrl+G** runs a manual search or uses the marker. The editor never unlocks building doors. A stalled crossing can retry through the middle once. Obstacles, unloaded rooms and the navmesh can block entry.

GTA must confirm the interior and room. Select an occupant or squad and press **C** or choose **Menu → Room View**. Press **C** again to restore the previous camera. Use **Exit** at the marked door or move outside. A holstered weapon can prevent combat. Near Starlet Motel, try West Lawn instead of the courtyard.

## Camera and pointer controls

| Input | Action |
|---|---|
| WASD / Shift | Fly level with a gentle start and immediate stop. Hold Shift for instant fast travel |
| Wheel | Scroll up to rise and down to descend over the battlefield. The camera stays above the same spot even when tilted. The catalogue scrolls and the tactical map zooms when in use |
| Z / X | Patrol / Stop for a selection. Neither key moves the camera |
| Middle drag | Look around from a fixed position in AUTO |
| R / F | Tilt down / up |
| C / Home | Frame selection or marker / reset view and recenter |
| Shift+C | Follow selected troops, including passengers. With no selection, orbit the fight |
| Shift+H | Hide the RTS interface, cursor, team totals and world badges in free flight or follow. Press again before issuing orders or clearing the field |
| Page Up / Page Down | Zoom toward or away from the centre |
| IJKL / Shift | Fallback pointer in AUTO or KEYS / fine control |
| Minus and equals | Adjust gain. In diagnostics M / T / Y change source / timing / invert Y |

There is no fixed battlefield radius. The engine must provide ground, collision, pathing and a valid environment for each action. Distant areas may stop simulating until the camera returns. Free flight can zoom to 0.65 m at the default pitch. There is no automatic ground clearance. The camera can intersect walls, trees or roofs. Home restores the overview. Right-clicking terrain tests the visible surface. A new ordinary order replaces an unfinished pick. Shift-clicking open ground queues the next destination while the previous check finishes. A right-click on a shuttle can still board it with Shift held.

## Installation

**Phase 4 development build based on P2B.** See [the handoff](HANDOFF.md) for the exact installed revision and rollback, [field results](docs/testing/area-live.md) for limitations and [combat diagnostics](docs/testing/combat-telemetry.md) for the private opt-in recorder.

With the game closed after verified cleanup, copy the [scripts](scripts) tree into the VISE scripts directory, preserving relative paths. The development set contains **26 Luau files and 428 PNGs**. Install `rts_mouse.luau`, its 25 libraries including `lib/rts_posts.luau`, `lib/rts_area.luau`, `lib/rts_tactics.luau` and `lib/rts_telemetry.luau`, `lib/rts_symbols.png`, `lib/rts_panels.png`, `lib/rts_chart.png` and all 425 files in `lib/rts_icons/` together. Preserve the squad data, other scripts and the bundled VISE UI kit and atlas. There is no RydeME runtime dependency.

Keep the matching [RTS Pointer 0.4.0](native/rts_pointer.c) plugin for relative motion, wheel input and middle drag. For a new build, use Windows x64 with the VISE SDK, [GameInput headers](https://www.nuget.org/packages/Microsoft.GameInput/4.1.327) and Zig. Run `native/build.ps1 -ViseHeaders <sdk/include> -GameInputHeaders <native/include/v0> -OutputDir <build>`. Install `rts_pointer.asi` in the VISE plugins folder with the game closed. [GameInput](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/input/advanced/input-keyboard-mouse?view=gdk-2610) is read only during a foreground AUTO session with an active lease.

The artwork ships with the source. On Windows, `native/build-hud.ps1` reads the [original icon pack](docs/ui-preview/compact-catalogue/README.md#artwork-and-rendering) and [approved HTML](docs/ui-preview/phase-5-bottom-left/GTA_RTS_Carbon_Compact_Orders.html). It uses Python's standard library and a private font collection to rasterise the embedded Inter faces for both rendering paths. See the [Inter licence](native/inter-OFL.txt). Run `tests/carbon-assets.ps1` to verify the HTML, atlas bounds and overlay pixels.

## License and credits

The original GTA VI RTS source code is available under the [MIT License](LICENSE). This grant excludes third-party materials, game content, artwork, fonts and survey data. [Inter](native/inter-OFL.txt) uses the SIL Open Font License. See the [artwork notes](docs/ui-preview/compact-catalogue/README.md#artwork-and-rendering) for the supplied design assets. GTA VI and VISE are separate dependencies.

## Survey credits

The optional travel chart uses locations from [Ober Driver by armaku](https://github.com/armaku-mods/OberDriver), © 2026 armaku, [gtadb.org and contributors](https://gtadb.org) and RydeME R1 annotations and offsets, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The build extracts 1,372 XYZ records, combines them into 1,232 cells of 40 m and renders north-up density and elevation contours. The chart shows sampled areas. It cannot determine road access or exact shorelines. Rebuild with `native/build-chart.ps1 -SurveyPath <path-to-R1-locations/index.luau>`. Appearance and weapon keys were cross-checked against the local VISE catalogue. The editor uses no external spawner at runtime.

## Exit and recovery

Backspace requests cleanup. F2, End and camera loss also request it. Every outstanding creation keeps its own request ID until a terminal result arrives. The editor checks each exact handle, model, ownership, assigned group and seat state before removal. Late results remain tracked even after other deletions exhaust their retries.

Wait for **Field clear**. If cleanup remains pending, let the script keep ticking and tap **End** to retry. After a stalled cleanup, each new End press allows one extra normal exit attempt for a live, verified rider in a stopped vehicle. A dead or unverified occupant can leave cleanup pending. Never hot-reload during a live encounter. Never reload or remove the script or switch saves with a creation or deletion outstanding. A pending VISE spawn can outlive the script.

If no HUD appears, use **End**. The script also requests exit after about two seconds of active ticks without a successful HUD draw. During normal operation it suppresses attack and aim on the exit tick and until both buttons are released. Exit and release the buttons before reloading scripts or changing saves.

Camera cleanup checks which camera is rendering before switching back to gameplay. An unknown result defers cleanup. After four unsuccessful attempts, the script blocks new sessions and requests a manual retry. Release the mouse buttons and **tap End** again. The script cannot retry once unloaded or while native calls are unavailable. The editor never hides, freezes or teleports the player. Streaming focus follows the camera during travel. Home on an empty field and RTS exit clear the editor's focus.

## Area orders on this branch

Select one to ten ready outdoor infantry on one command team and choose **Area** next to **Edit** in Squad Info. Choose **Establish Defence** or **Secure Area**, then click the centre and a second ground point 10–25 m away. The dotted preview estimates the radius on level terrain. Right-click or Escape cancels aiming. **X** stops an active order. Replace an area order before queuing waypoints.

Defence assigns posts and returns soldiers after contact. Secure requires Fire at will and hands off to defence after the checked sweep and quiet period. A sweep can finish while hidden opposition still contests a scenario. Manual Garrison remains available.

[Stage D options](docs/testing/area-posts.md) start off each time you open Area. **Face Outward** requests a single turn toward the assigned sector. **Fixed Post** requests stationary combat movement after arrival. **Auto Garrison** may send one of two to ten soldiers through a verified entrance after the group settles. Select that soldier alone and use Garrison at the same entrance to exit before moving outside. If a crossing stops with uncertain room evidence, check the doorway. All three options await live testing.

## Offline checks

Run `python -B -m unittest discover -s tests -p 'test_combat_trace.py'` for the standalone trace reader. It uses synthetic captures and requires only Python's standard library.

With Node and luau-web 1.5.1 available, run `node tests/check.mjs` from the repository root. Pass an existing luau-web module path as the first argument if needed. The tests run actual Luau callbacks against fake native results. The [offline test record](docs/testing/p2b-orders.md) covers fire discipline, search, the 40v40 comparisons and the HUD budget. The [Phase 5 test record](docs/testing/phase-5-carbon.md) covers the updated HUD, controls and renderer limits. The earlier [integrated test record](docs/testing/integrated-milestone.md) covers live orders, city recovery, transport limitations and the 40v40 comparison. See [HANDOFF.md](HANDOFF.md) for the installed revision and rollback.
