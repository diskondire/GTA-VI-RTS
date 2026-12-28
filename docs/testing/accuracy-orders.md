# Combat tuning and long approaches

## What shipped

The Phase 4 hotfix runtime `45e2b80` adds Combat beside Teams. Apply changes the current field and future deployments without reloading scripts. Presets A and B live in memory until script reload. The on-screen readback describes the last verified accuracy for one soldier. The count describes the whole batch. Only eligible owned infantry on foot are updated, at most two per tick. Repeated applications use the original accuracy to prevent stacking.

The follow-up default changes only the spotting bonus from 8 to 0 m. Extra range remains selectable. The installed trial can use the same setting through Combat, Spotting bonus, 0 m, Apply. **Defaults** in the trial build still selects 8 m.

## What we measured

Two five-person groups, Mixed gang versus SWAT raid, began roughly 205–208 m apart at the same farm. No law-versus-law pairing. Runs used natural lighting and weather. Time is in game seconds from each soldier's first sampled positive line of sight to an eligible opponent outside Stop until observed shooting or an ammunition decrease on the same weapon. Samples are roughly half a second apart. Target switches are included. This measures response to first visible contact. It cannot establish conscious recognition, exact trigger time or hit rate.

| Runtime | Order | Blue median | Red median | Within 2 s |
| --- | --- | ---: | ---: | ---: |
| `633b97f` historical | Attack Move | 21.30 s | 19.46 s | 0/10 |
| `b4c6f31` | Attack Move | 15.06 s | 11.52 s | 0/10 |
| `b4c6f31` | Move then explicit Attack | 1.64 s | 2.71 s | 3/10 |
| `45e2b80` | Attack Move with +8 m | 50.09 s | 39.76 s | 0/10 |

* In the first new run both sides advanced 79–86 m before initial sight. In the explicit run they used Move under neutral diplomacy, then Stop and opposing right-click Attack orders at 37–44 m. Two Blue walkers stalled near the final point, reached a nearby road point on retry and stalled again on the return. All ten were present. Red received its order 1.16 s earlier. Blue initially faced away. The sight clock excludes that turn. Red won both runs.
* The longer scan found visible peers at 54–59 m, with actual K17 acquisition beyond 42 m. The first sampled ammunition decrease came 38.45 s after the first positive sight across the field. All ten eventually fired or spent ammo. The trial ended by truce. Keeping extra range optional reflects this result. None of the runs establish causation. **Reliable two-second fire remains open.**
* A separate `9ba8eba` experiment requested a native senses multiplier. All ten immediate seeing-range reads stayed around 59 m. That write was removed. The panel changes scripted candidate distance and scheduling, never bypassing LOS. The scan value is the base interval. Retry is a minimum wait for a corroborated inactive opening task, not an aim timer.
* In the owner's separate encounter, 15 Mafia had K17 and zero armour. Two five-person police groups used mixed kits, six SWAT with verified 50 armour. Both sides showed 150 HP before damage. Nine on each side fell before truce, leaving one officer and six Mafia. Blue had failed LOS on 45 of 56 recorded retries. Retries do not count shots or hits. There is no evidence of bonus Mafia health.

## Hotfix checks

* On `45e2b80` both group cards deployed directly on the next terrain click. Destination switching preserved placement. The bottom shields appeared. Setup and Live were absent. Earlier `28139c4` checks covered Q up, E down, Area on a selected group, and five separate markers after Split. The final open catalogue uses 39.6% of screen height.
* With ten stopped soldiers, Apply changed accuracy from stock 35/45 to 45/55 at +10. Defaults and Apply restored 39/50 at +5. The engine returned 39 for 40 requested. Both passes verified 10/10, with selection and Stop preserved. This confirms settings, not improved hit percentage.
* Lethal downs defaults on. It requires recent combat HP loss, two corroborated down checks, identity and ownership verification, no shooting and no vehicle involvement. The request respects invincibility. The unit remains tracked until an engine death read. One request at 45 HP was followed by a confirmed fall. This does not establish that every incapacitation is bypassed or that the request caused that death.
* Offline coverage includes preset isolation, bounded accuracy and rounding, cancellation on reset, failed and changed identities, rejected health writes, recovery from short knockdowns, hidden opponents, formation placement and custom squad slots. No raw traces or images are published.
