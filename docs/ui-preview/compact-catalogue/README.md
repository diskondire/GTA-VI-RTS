# Compact faction catalogue

The black-and-gold catalogue and combined squad dock first appeared in development checkpoint `c004209`. The image below documents that earlier runtime design. For the owner's latest Phase 5 selection, use the [310px bottom-left catalogue and compact bottom-right squad dock](../phase-5-bottom-left/README.md). That future UI pass supersedes the older panel positions and gold-heavy styling; it is not yet evidence of native integration. See the [controls and installation guide](../../../README.md) and [handoff](../../../HANDOFF.md) for the current build and gameplay evidence.

![Earlier runtime design showing the right-hand catalogue and bottom-left squad dock](compact-faction-catalogue.webp)

## Using the catalogue

The top-left team cards select troops and set the default placement team. Comma selects the previous team and period selects the next. Tab and Alt already have game bindings on the local runner. The **Place on** control cycles the placement team independently. **Teams** sets the Blue, Red, Green and Violet relationships.

**Faction** filters the catalogue. Changing it cancels an armed placement while leaving the selection, ownership and diplomacy intact. Selecting a row shows its details. Click **Place Unit**, **Place Group** or **Place Van** to arm the tool, then click terrain. Search matches names, descriptions and weapons without regard to case. Press Enter to finish typing.

| Faction | Personnel | Presets containing these roles |
|---|---|---|
| Police | Police, SWAT | Patrol detail (3), Raid team (5), SWAT pair (2) |
| Mafia | Mafia | Street crew (5), Mafia escort (3) |
| Security | Security, Bodyguard, Bank guard | VIP escort (3), Bank detail (4), Mafia escort (3) |
| Cartel | Cartel | Street crew (5), Cartel squad (4) |
| Dealer | Dealer | Street crew (5), Lookouts (2) |
| Rangers | Park ranger, Trail ranger | Ranger pair (2), Trail patrol (4) |
| Kingfishers | Kingfisher, Crew guard | River crew (4), River patrol (3) |

**All factions** shows 12 roles with 20 stock model identifiers. There are **15 built-in groups**. Each collection includes Infantry team (3) and Infantry squad (5) with the current role and team loadout. The other 13 have fixed member kits. A group can appear under more than one faction. For example, Mafia escort combines two Mafia with a Bodyguard. **Vehicles** offers one shared Vapid Shuttle.

**Groups → Build** copies the selected group. Choose two to five members, click a member row and set appearance, primary weapon and body armor. Stock leaves model armor unchanged. A setting of 0% requests no armor. Block, Line, Column and Wedge set the placement preview, intended starting positions and movement formation. Ground and occupancy checks can change individual positions.

Choose **Alpha**, **Bravo** or **Charlie** and press **Save**. An occupied slot requires **Replace**. An edit cancels the confirmation. **Saved** filters by a member's faction, role or weapon and by slot name or formation. Each row shows the saved formation and headcount. **Build** edits a copy. Saves survive field reset and F2 during the same script load. Reloading the script or exiting the game clears them. Placement still requires **Place Group** and a terrain click. Editing or replacing a slot leaves existing troops and team kits alone.

**Groups** deploys reinforcements. Use the left-hand **Roster** and squad shortcuts to select existing actors. The compact dock combines health, status, movement, selected-unit Hold, Garrison, camera Follow and contextual vehicle orders. **Modules** contains the two-team battle presets from 3v3 to 40v40. Staging requires an empty field. Click **Blue** or **Red** inside Modules to choose a fixed preset or a saved squad independently. **Loadout** restores that side's normal infantry kit. Staging copies both lists and repeats or truncates each to exactly the chosen size. For example, 5v5 with Trail patrol uses its four members and repeats the first one. These choices leave ownership and number-key presets alone. The **Battles** menu also supports three or four active teams.

## Artwork and rendering

[The original theme pack](GTA_RTS_GTA_Theme_Pack.zip) includes 64 SVGs, PNGs at 24, 32, 64 and 128 pixels, four icon atlases, metadata and 13 legacy composites. The generated runtime files are already included. To regenerate them on Windows, run [`native/build-hud.ps1`](../../../native/build-hud.ps1) from the repository root with the ZIP in this folder.

- **Game sprites** use [`rts_symbols.png`](../../../scripts/lib/rts_symbols.png) with the matching [Luau bounds](../../../scripts/lib/rts_symbols.luau). The 2048 × 2048 atlas holds 509 labels and 46 icons. Keys are case-sensitive. Keep the exact [role names](../../../scripts/lib/rts_infantry.luau) shown in the Personnel column, including `SWAT`. The key `hold` is a hand icon and `HOLD` is its text label.
- **VISE overlay** uses [individual 60 × 60 PNGs](../../../scripts/lib/rts_icons/) because its image call draws the entire texture. The generator exports each icon from the same packed rectangle.
- The generator imports the 13 legacy composites and 15 additional glyphs using the pack's neutral atlas metadata. The remaining 18 are the existing team, casualty and squad markers. Each composite marker still uses one sprite. Keep the pack's icon-only atlases separate from the combined runtime atlas.

At `c004209`, offline checks covered all 499 bounds, original label positions and pixels, overlay parity, supplied icon pixels and repeat builds. The later change to T for the chart replaced four labels and moved other bounds. The team terminology update also changed the atlas and its texture key. The expanded catalogue at `0a81111` packed 554 cells. The builder and battle selectors at `112e73c` use 555. Its 40-pixel label cells use a four-pixel text offset correction in the sprite renderer. Bounds, top and bottom glyph clearance and all 46 individual icon copies were checked. Keep the atlas and metadata from the same build. See the [field measurements](../../testing/field-measurements.md) for live input and sprite observations.
