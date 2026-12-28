# Compact faction catalogue

The image below records the black-and-gold design from development checkpoint `c004209`. The current [Carbon Compact Orders interface](../phase-5-bottom-left/README.md) uses the same original icons and a new arrangement. See the [player guide](../../../README.md) for controls and the [handoff](../../../HANDOFF.md) for runtime verification.

![Earlier runtime design showing the right-hand catalogue and bottom-left squad dock](compact-faction-catalogue.webp)

## Using the catalogue

Select a command team in the upper right or use comma and period. The coloured button beside Place cycles placement ownership independently. Both methods keep the selected group and kit ready without changing the destination team’s default loadout. **Teams → Diplomacy** sets relationships.

The catalogue shows up to six cards in three rows. The scrollbar appears when more results are available. Wheel one row at a time, drag the thumb or click the track to jump. The footer shows the visible range. In large battles on the game sprite backend, hover a group to see its composition or select it to read the details in the footer.

**Faction** filters the catalogue. Changing it cancels an armed placement while leaving the selection, ownership and diplomacy intact. Each faction remembers its group card, search and scroll position separately for presets and saved squads during the session. Click a group card, optionally press **1** (Blue) or **2** (Red) to change the destination, then click clear terrain. The preset or saved group stays armed. For a single unit or van, click **Place Unit** or **Place Van** first. Search matches names, descriptions and weapons without regard to case. Press Enter to finish typing.

| Faction | Personnel | Presets containing these roles |
|---|---|---|
| Police | Police, SWAT, Traffic police, Beach police, Airport police, Tactical police | Police patrol (3), SWAT raid (5), Traffic pair (2), Beach patrol (3), Airport unit (4), Tactical team (4), SWAT pair (2) |
| Mafia | Mafia, Mafia guard, Mafia muscle | Mixed gang (5), Mafia escort (3) |
| Security | Security, Bodyguard, Bank guard, Depot guard, Private guard | Security escort (3), Bank security (4), Mafia escort (3) |
| Cartel | Cartel, Cartel raider, Cartel crew | Mixed gang (5), Cartel squad (4) |
| Dealer | Dealer, Dealer runner, Dealer guard | Mixed gang (5), Dealer pair (2) |
| Rangers | Park ranger, Trail ranger | Park rangers (2), Ranger patrol (4) |
| Kingfishers | Kingfisher, Crew guard | Kingfishers (4), Kingfishers (3) |

**All factions** shows 24 roles with 40 distinct stock model identifiers. Mafia guard and Mafia muscle let you pick specific looks from the original randomized Mafia card. Appearance labels leave weapon selection and combat tuning independent. There are **19 built-in groups**. Each collection includes Infantry team (3) and Infantry squad (5) with the current role and team loadout. The other 17 have fixed member kits. A group can appear under more than one faction. For example, Mafia escort combines two Mafia with a Bodyguard. **Vehicles** offers one shared Vapid Shuttle.

**Groups → Build** copies the selected group. Choose two to five members, click a member row and set appearance, primary weapon and body armor. The three pages above Appearance cover eight roles each. Stock leaves model armor unchanged. A setting of 0% requests no armor. Block, Line, Column and Wedge set the placement preview, intended starting positions and movement formation. Ground and occupancy checks can change individual positions.

Choose one of nine slots from Alpha through India and press **Save**. An occupied slot requires **Replace**. **Saved** filters the disk-backed library by faction, member, weapon, name or formation. **Build** edits a copy. See [Build a squad](../../../README.md#build-a-squad) for persistence and safe replacement.

**Groups** deploys reinforcements. Open **Teams → Roster** for individual soldiers and squads. **Modules** contains Quick Battle and Custom Battle. A custom lineup can draw from built-in or saved squads on two to four teams. Staging requires an empty field.

## Artwork and rendering

[The original theme pack](GTA_RTS_GTA_Theme_Pack.zip) includes 64 SVGs, PNGs at 24, 32, 64 and 128 pixels, four icon atlases, metadata and 13 legacy composites. The generated runtime files are already included. To regenerate them on Windows, run [`native/build-hud.ps1`](../../../native/build-hud.ps1) from the repository root with the ZIP in this folder.

- **Game sprites** use [symbols](../../../scripts/lib/rts_symbols.png), [panel artwork](../../../scripts/lib/rts_panels.png) and [case-sensitive bounds](../../../scripts/lib/rts_symbols.luau). The two 2048 × 2048 sheets on `e25def5` contain 1,493 cells in total. The key `hold` is a hand icon and `HOLD` is its text label.
- **VISE overlay** uses [414 individual PNGs](../../../scripts/lib/rts_icons/) because its image call draws the entire texture. All 46 original standalone icons remain byte-identical. Additional cells cover Inter glyphs, commands, shields, navigation and markers.
- Keep the ZIP, [approved HTML](../phase-5-bottom-left/GTA_RTS_Carbon_Compact_Orders.html), [Inter licence](../../../native/inter-OFL.txt) and build scripts together. Run [the asset check](../../../tests/carbon-assets.ps1) after regenerating. The existing travel chart is independent.

At `c004209`, offline checks covered all 499 bounds, original label positions and pixels, overlay parity, supplied icon pixels and repeat builds. The later change to T for the chart replaced four labels and moved other bounds. The team terminology update also changed the atlas and its texture key. The expanded catalogue at `0a81111` packed 554 cells. The builder and battle selectors at `112e73c` use 555. Its 40-pixel label cells use a four-pixel text offset correction in the sprite renderer. Bounds, top and bottom glyph clearance and all 46 individual icon copies were checked. Keep the atlas and metadata from the same build. See the [field measurements](../../testing/field-measurements.md) for live input and sprite observations.
