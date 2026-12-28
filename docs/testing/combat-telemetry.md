# Combat diagnostics and firefight checks

## Scope

[Field verification](area-live.md) includes the matched P2B trial and the later walk-past on `0eb2e80`. The two inactivity alerts in the latter capture occurred after both actors had already fired. Neither alerted on the crossing. With a target still active in native combat and the line-of-sight read turning false, neither the sustained clear-sight nor the dry-fire rule matched.

The original offline work used `e25def5` as a reference. All scenarios below drive real Luau callbacks with synthetic native observations. Task counts, bridge reads and simulated positions cannot establish native shooting, damage, frame time or pathfinding.

See [Returning fire after a long approach](red-response.md) for the controlled two-survivor comparisons and the limits of the native sight and injury reads.

## Private combat capture

Since `8b3a2eb` an armed capture also records up to 128 Area decision summaries independently of the combat sample budget. These cover observed post checks and reasons for route refusal. A noncombat defence can produce these events with zero combat samples.

The offline build adds an optional **Ctrl+Shift+B** chord in the normal F2 field. It leaves B diagnostics, search and the squad editor alone. Capture starts off. Pressing the chord again stops it. Reset, exit and the 4,800-probe limit stop it automatically. No HUD panel, persistence or separate game-side file is added. The recorder sends short `[RTS Trace]` records to the existing local VISE log. Keep the log and reconstructed positions private. Do not deploy or run this build during the development hold.

Once a capture exists, read a **private copy** locally. The reader uses Python's standard library and takes a file path or stdin. It selects the last capture, reports missing boundaries and counts mismatches, and ignores unrelated log entries.

```text
python -B tools/combat_trace.py "path/to/private-copy.log" --list
python -B tools/combat_trace.py "path/to/private-copy.log" --incident 1
python -B tools/combat_trace.py "path/to/private-copy.log" --actor 22
```

On newer builds a private `profile` record associates an owned soldier with the actual model variant, personality ID and native cop classification when available. Role and variant are also included in samples. A classification does not establish which behaviour is active. A logged `Response blocked` describes a guard at one decision, not a medical diagnosis or a continuous state. The reader accepts logs without these additions.

Incident numbers are one-based. The incident view includes the soldier and peer from two seconds before the candidate interval to two seconds after it, subject to available samples. A sample carries the soldier's XYZ, horizontal forward vector, speed, HP, current order, route movement flag, kit index, drawn state, reserve, shooting, reload and ragdoll reads. It also carries the assigned opponent ID, native target match, peer ID and XYZ, distance, facing dot product, line of sight and native combat with that peer. A dot product of 1 means facing the peer, 0 means sideways and −1 means facing away. Body orientation cannot establish aim. The recorder prefers the assigned hostile. Without one, it starts with the nearest eligible tracked opponent, tries another after a blocked sightline and follows a visible close peer through a pass. It does not enumerate ambient actors. Zero means no target, and `?` marks unknowns, including an unmatched engine handle. Raw handles and player identifiers are never written.

The recorder samples verified, owned infantry during active battles, on the script tick. It probes at most one soldier and peer per tick with at least 40 ms between probes. Each soldier normally waits 400 ms, falling to 160 ms near contact or a suspicious observation. Above ten soldiers, alternate slots give selected troops priority and can follow one suspicious unselected contact for up to five seconds. Focus a small selection when diagnosing a large battle. At high populations the observed interval can exceed the detection window. A short burst, a second threat or a crossing between reads can be missed.

The [P2B candidate](p2b-orders.md) appends `e` for fire mode and `j` for whether the current discipline and search boundary permit this peer. The local timeline displays `mode=W`, `H` or `R` for Fire at will, Hold fire or Return fire, plus `permitted=1`, `0` or `?`. Earlier records remain readable. Permission alone does not establish visibility, an actual attack or damage. Intentional silence and contacts outside a search sector are excluded from inactivity checks. Changing modes starts a fresh history.

## Incident meanings

These are candidates for review. The detector keeps up to 32 snapshots per soldier over five seconds. A new battle, changed identity, weapon, order, route leg or a gap over 1.2 s breaks continuity. Matching alerts have a six-second cooldown. Ordinary movement, Stop, intentional pauses and known law conflicts are excluded. The reader separates assignments, observed shooting and same-weapon ammo decreases. HP loss alone cannot identify a shooter.

| Kind | Evidence sought |
|---|---|
| `missed` | A visible peer passed within 10 m, the relative bearing reversed and separation grew without observed combat or fire from this soldier. Check the other soldier independently. |
| `overrun` | The same crossing while walking on Attack Move with at least 2 m of forward progress towards the peer's earlier position. |
| `inactive` | At least 2 s facing an unobstructed opponent within the contact band with no observed combat. |
| `stationary` | A stationary, armed soldier remains quiet during a verified contact. Check posture, sight and the assigned target before interpreting it. |
| `hurtquiet` | A surviving soldier remains quiet after observed health loss, with enough subsequent samples to assess a response. The hit alone cannot trigger it. |
| `silentturn` | A mobile soldier sees an assigned peer, then turns away and loses sight during a silent native engagement. This can occur outside Attack Move. |
| `dry` | At least 4.5 s facing a visible assigned opponent in native combat with no observed shooting or ammo decrease. |
| `turnaway` | A close Attack Move soldier had forward sight, then faced away with lost sight for at least one second. The active native target still matched during that second. Requires an eligible opponent, unchanged ammunition and no sampled shot, reload or knockdown. This can precede either recovery or a missed exchange. |
| `interruption` | An advancing route went from combat, shooting or reload to movement against the same peer within 0.75 s. Review the visibility transition. |
| `oscillation` | At least three alternating assignments between the same two opponents within five seconds without observed fire. |

The recorder uses the field clock, which clamps long frames. Sensor failure does not grant targeting authority or initiate cleanup. A capture can be incomplete if VISE drops log lines, a reader is unavailable, or the user exits mid-incident. The earlier play session did not contain these new records and cannot be reconstructed retroactively.

On the [follow-up builds](attack-move-live.md), `turn-wait` in an armed small-engagement combat trace records a timing decision. It is separate from a `turnaway` incident. One can occur without the other. Neither confirms a shot. The original combat trace reader accepts the new incident kind.

## Offline results · 28 December 2026

The baseline `e25def5` passed its 240 Luau regression groups. The first telemetry checkpoint `cfb8b7b` passed 247. The local gameplay candidate `3877027` passed **263 Luau groups, seven Python reader tests and strict VISE validation of 23 scripts with zero errors or warnings**. These results were repeated from the exact committed code in an isolated offline export. The original regression assertions remain in place. The 12 named optional sensor calls were present in the local 1.0.2.1 map. Static validation and signature-checked mocks cannot guarantee their live behaviour.

Run the Luau suite using [the existing harness](../../README.md#offline-checks). Run `python -B -m unittest discover -s tests -p 'test_combat_trace.py'` for the standalone reader. Use the existing VISE validator with `--strict --check` on the entry point and all runtime libraries beside the bundled UI kit. The new cases live in [firefights.luau](../../tests/firefights.luau) and [telemetry.luau](../../tests/telemetry.luau).

### What changed in the controller

For the before measurements, the same synthetic observations were replayed against the original combat controller with the recorder in `cfb8b7b`. The tests supply actor positions, obstruction, native combat status, reload, ammo and shooting independently. They exercise the real roster, order queue and battle update.

| Synthetic case | Before | Candidate |
|---|---|---|
| Opposing Attack Move paths, six metres apart laterally, with three nearer hidden candidates each | Both advanced past each other at 10, 30 and 60 Hz. | Both acquired the visible fourth opponent within 1.5 s and interrupted their walks before crossing at all three rates. |
| Nine blocked opponents before one visible opponent | Hold and Attack Move failed to acquire the tenth opponent within 9 s. | Both found it within 9 s. The scan keeps the two best candidates and rotates the third after a miss. Each scan uses at most three sight checks. |
| Attack Move or Patrol issued while firing | Each ordered a walk and reissued combat, losing the original firing record. | Neither restarted the fight. Both retained the first route destination and queued leg. Ordinary Move still disengaged. |
| Sight lost during a shot, ammo use, reload or ragdoll in fields of 2 and 11 | All eight cases dropped the original engagement. | All eight maintained it during activity and resumed the exact route after activity ended. Idle controls still resumed. |
| Silent target 28 m away and a visible threat at 6 m | Stayed on the distant opponent through the review. | Switched after a dry or dropped attempt. Manual focus, current fire, reload, a hidden replacement, neutral diplomacy and law conflicts remained protected. |
| Gun drawn while advancing after an earlier holster | The stale flag blocked contact. | A confirmed draw cleared the flag with 41 rounds still present. |
| First rifle range readback refused | The failure remained cached. | A later combat dispatch verified the setting. At most three attempts per weapon with at least 3 s between attempts. |
| Dropped Police/SWAT contact following a reload | The stale reload timestamp prevented the conflict check. | The existing guard deferred the conflicting contact. Police-only firing remains unresolved. |

### Dropped close contacts

In the six-metre fixture, the mock dropped the first combat task. The candidate requires two separate negative combat reads, a live eligible target, a clear sightline and a drawn weapon. It allows one earlier retry within 10 m, then retains the normal backoff. Repeated manual targeting also checks for inactivity and recent weapon activity. Early recovery did not trigger for temporary loss, cancelled orders, recent ammo use, reload, firing, ragdoll, lost sight or an invalid opponent.

| Simulated rate | Previous task retry | Candidate task retry | Inactive alerts before / after |
|---|---:|---:|---:|
| 10 Hz | 3.20 s | 1.40 s | 1 / 0 |
| 30 Hz | 3.07 s | 1.20 s | 1 / 0 |
| 60 Hz | 3.07 s | 1.28 s | 1 / 0 |

These times end when Luau reissues the task. The mock recorded **zero shots** in this case. The separate dry-contact detector covers a task that reports active but shows no shooting or ammo loss.

### Diagnostic cost and limitations

* The original 40v40 mixed fixture measured 45.97 actor bridge calls per tick before and 46.19 after with tracing off. Both made nine task changes in ten simulated seconds.
* A separate close 40v40 fixture included initial dispatch, dropped tasks, firing and ammo changes. Across 600 ticks, the previous controller averaged 48.98 calls per tick with tracing off. The candidate averaged 50.02 off and 60.35 on, with respective peaks of 240 and 255. Both candidate runs recorded 88 combat tasks and matched on final targets, retries, shot flags and gameplay write counts.
* The recorder alone added zero reads while disabled. With tracing enabled, separate selected and unselected fixtures each sampled all 80 actors in 200 probes over ten seconds. An unselected silent contact was detected. With multiple simultaneous incidents, some can still go unobserved. The busiest offline game HUD fixture used 316 of 360 pieces.
* A synthetic overrun was passed through the reader. Four samples showed an actor approaching from 6 m, reaching 1 m and ending 2 m beyond the peer without firing. The reader recovered the event with no assigned or observed native target.
* **Original field checklist** — compare the same two opposing routes in the game, with clear and obstructed sightlines. Check first actual shot or reserve loss, position and facing at contact, resumed waypoint arrivals, false alarms, frame times and final Field clear separately. The earlier owner-reported walk-past remains unreconstructed. No changes were made to engine damage, ammunition grants, the player, streaming, entity ownership or cleanup checks.
