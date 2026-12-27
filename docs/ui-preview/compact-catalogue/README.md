# Compact faction catalogue

The black-and-gold catalogue and combined squad dock are implemented in development checkpoint `c004209`. The image below is the selected design reference. See the [controls and installation guide](../../../README.md) and [handoff](../../../HANDOFF.md) for the current build and gameplay evidence.

![Selected design showing the right-hand catalogue and bottom-left squad dock](compact-faction-catalogue.webp)

## Using the catalogue

The top-left team cards select troops and set the default placement team. Comma selects the previous team and period selects the next. Tab and Alt already have game bindings on the local runner. The **Place on** control cycles the placement team independently. **Teams** sets the Blue, Red, Green and Violet relationships.

**Faction** filters the catalogue. Changing it cancels an armed placement while leaving the selection, ownership and diplomacy intact. Selecting a row shows its details. Click **Place Unit**, **Place Group** or **Place Van** to arm the tool, then click terrain. Search matches names, descriptions and weapons without regard to case. Press Enter to finish typing.

| Faction | Personnel | Mixed groups |
|---|---|---|
| Police | Police, SWAT | Patrol detail (3), Raid team (5) |
| Mafia | Mafia | Street crew (5) |
| Security | Security | None |
| Cartel | Cartel | Street crew (5) |
| Dealer | Dealer | Street crew (5) |

**All factions** lists all six roles. Each collection supports the three-person Infantry team and five-person Infantry squad using the selected role and team loadout. Mixed groups appear wherever a member matches the filter. Street crew always places two Mafia, two Cartel and one Dealer when all slots succeed. **Vehicles** shares one Vapid Shuttle across collections.

**Groups** deploys reinforcements. Use the left-hand **Roster** and squad shortcuts to select existing actors. The compact dock combines health, status, movement, selected-unit Hold, Garrison, camera Follow and contextual vehicle orders. **Modules** contains the two-team battle presets from 3v3 to 40v40. Staging requires an empty field. The **Battles** menu also supports three or four active teams.

## Artwork and rendering

[The original theme pack](GTA_RTS_GTA_Theme_Pack.zip) includes 64 SVGs, PNGs at 24, 32, 64 and 128 pixels, four icon atlases, metadata and 13 legacy composites. The generated runtime files are already included. To regenerate them on Windows, run [`native/build-hud.ps1`](../../../native/build-hud.ps1) from the repository root with the ZIP in this folder.

- **Game sprites** use [`rts_symbols.png`](../../../scripts/lib/rts_symbols.png) with the matching [Luau bounds](../../../scripts/lib/rts_symbols.luau). The 2048 × 2048 atlas holds 453 labels and 46 icons. Keys are case-sensitive. Keep the exact [role names](../../../scripts/lib/rts_infantry.luau) shown in the Personnel column, including `SWAT`. The key `hold` is a hand icon and `HOLD` is its text label.
- **VISE overlay** uses [individual 60 × 60 PNGs](../../../scripts/lib/rts_icons/) because its image call draws the entire texture. The generator exports each icon from the same packed rectangle.
- The generator imports the 13 legacy composites and 15 additional glyphs using the pack's neutral atlas metadata. The remaining 18 are the existing team, casualty and squad markers. Each composite marker still uses one sprite. Keep the pack's icon-only atlases separate from the combined runtime atlas.

At `c004209`, offline checks covered all 499 bounds, original label positions and pixels, overlay parity, supplied icon pixels and repeat builds. The later change to T for the chart replaced four labels and moved other bounds. The team terminology update also changed the atlas and its texture key. Keep the atlas and metadata from the same build. See the [field measurements](../../testing/field-measurements.md) for live input and sprite observations.
