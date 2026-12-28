# Combat diagnostics and firefight checks

## Scope

Offline development only. The reference runtime is `e25def5`. No changes have been installed, reloaded into the game or published. All scenarios below drive real Luau callbacks with synthetic native observations. Task counts, bridge reads and simulated positions cannot establish native shooting, damage, frame time or pathfinding.

## Private combat capture

The offline build adds an optional **Ctrl+Shift+B** chord in the normal F2 field. It leaves B diagnostics, search and the squad editor alone. Capture starts off. Pressing the chord again stops it. Reset, exit and the 4,800-probe limit stop it automatically. No HUD panel, persistence or separate game-side file is added. The recorder sends short `[RTS Trace]` records to the existing local VISE log. Keep the log and reconstructed positions private. Do not deploy or run this build during the development hold.

Once a capture exists, read a **private copy** locally. The reader uses Python's standard library and takes a file path or stdin. It selects the last capture, reports missing boundaries and counts mismatches, and ignores unrelated log entries.

```text
python -B tools/combat_trace.py "path/to/private-copy.log" --list
python -B tools/combat_trace.py "path/to/private-copy.log" --incident 1
python -B tools/combat_trace.py "path/to/private-copy.log" --actor 22
```

Incident numbers are one-based. The incident view includes the soldier and peer from two seconds before the candidate interval to two seconds after it, subject to available samples. A sample carries the soldier's XYZ, horizontal forward vector, speed, HP, current order, route movement flag, kit index, drawn state, reserve, shooting, reload and ragdoll reads. It also carries the assigned opponent ID, native target match, peer ID and XYZ, distance, facing dot product, line of sight and native combat with that peer. A dot product of 1 means facing the peer, 0 means sideways and −1 means facing away. Body orientation cannot establish aim. The recorder uses the assigned hostile when valid, otherwise the nearest eligible tracked opponent. It does not enumerate ambient actors. Zero means no target, and `?` marks unknowns, including an unmatched engine handle. Raw handles and player identifiers are never written.

The recorder samples verified, owned infantry during active battles, on the script tick. It probes at most one soldier and peer per tick with at least 40 ms between probes. Each soldier normally waits 400 ms, falling to 160 ms near contact or a suspicious observation. Above ten soldiers, alternate slots give selected troops priority. Focus a small selection when diagnosing a large battle. At high populations the observed interval can exceed the detection window. A short burst, a second threat or a crossing between reads can be missed.

## Incident meanings

These are candidates for review. The detector keeps up to 32 snapshots per soldier over five seconds. A new battle, changed identity, weapon, order, route leg or a gap over 1.2 s breaks continuity. Matching alerts have a six-second cooldown. Ordinary movement, Stop, intentional pauses and known law conflicts are excluded. The reader separates assignments, observed shooting and same-weapon ammo decreases. HP loss alone cannot identify a shooter.

| Kind | Evidence sought |
|---|---|
| `missed` | A visible peer passed within 10 m, the relative bearing reversed and separation grew without observed combat or fire from this soldier. Check the other soldier independently. |
| `overrun` | The same crossing while walking on Attack Move with at least 2 m of forward progress towards the peer's earlier position. |
| `inactive` | At least 2 s facing an unobstructed opponent within the contact band with no observed combat. |
| `dry` | At least 4.5 s facing a visible assigned opponent in native combat with no observed shooting or ammo decrease. |
| `interruption` | An advancing route went from combat, shooting or reload to movement against the same peer within 0.75 s. Review the visibility transition. |
| `oscillation` | At least three alternating assignments between the same two opponents within five seconds without observed fire. |

The recorder uses the field clock, which clamps long frames. Sensor failure does not grant targeting authority or initiate cleanup. A capture can be incomplete if VISE drops log lines, a reader is unavailable, or the user exits mid-incident. The earlier play session did not contain these new records and cannot be reconstructed retroactively.
