# Compact faction catalogue — design handoff

**Status: design handoff only.** This package records the owner's selected compact black-and-gold interface. The existing runtime baseline, `4950ccc`, does not implement this catalogue redesign. This upload contains documentation and artwork; the tested runtime remains unchanged. It does not establish installation or deployment of the proposed interface.

![Selected compact layout](compact-faction-catalogue.webp)

## Selected layout

Use `compact-faction-catalogue.webp` as the primary visual reference. Keep the squad and order controls small at the bottom left, with a compact deployment catalogue on the right.

The catalogue uses **Units / Groups / Modules**, with an explicit **Faction** filter. Faction selects the available roster, such as Police or Mafia. Team ownership remains independent: choosing a faction must not transfer existing units or silently change the team receiving commands. Keep the active command team and placement destination clear.

Within the applicable roster, show **Personnel** and **Vehicles** only where supported. **Groups** contains spawnable group presets; it must remain distinguishable from selections or control groups already deployed. **Modules** is reserved for implemented scenario tools. Hide unsupported entries or explain their unavailable state; do not present decorative placeholders as working features.

The cancelled traditional RTS alternative is outside this handoff's scope. Do not substitute its large bottom command bar or other layout changes for the selected compact design.

## Original icon assets

Use [GTA_RTS_GTA_Theme_Pack.zip](GTA_RTS_GTA_Theme_Pack.zip), containing the original rendered GTA-themed icon pack: **64 original SVGs**, PNG exports at **24, 32, 64 and 128 pixels**, atlases, metadata and integration instructions. These are the intended visual assets; use the supplied artwork rather than replacing it with generic symbols.

The pack's icon-only atlas must **not** directly replace the runtime's combined text-and-icon atlas. Integrating it requires corresponding renderer and atlas-coordinate handling. Follow the included integration instructions and verify icon clarity at the actual display size.

## Implementation reference

See [HANDOFF.md](../../../HANDOFF.md) for project coordination and runtime context. This package supplies the chosen visual direction and assets; implementation, integration and in-game verification remain separate work.
