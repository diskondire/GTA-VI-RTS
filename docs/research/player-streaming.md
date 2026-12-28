# Issue #1 · Does moving the player help streaming?

28 December 2026, single-player 1.0.2.1, installed VISE 1.0.0. **Keep the player at home.** The existing recovery passed both views. Moving the player gave no additional successful deployment and introduced a conflict with the remote streaming focus. The prototype remains local on `experiment/issue-1-player-streaming`, separate from development. No player movement code was merged.

## Matched overhead encounter

A used the combined stability build `e1d0dea`. B and C used isolated `ae14088` based on that same code. Each run used the same waypoint, 65 m overhead camera, two three-person Security FRA teams at (1800.69, 143.12) and (1816.69, 121.71), a fresh Move to (1801.07, 129.11), a Security soldier and another three-person team. Both sides expended ammunition or fired, and target health fell. Each team completed all three kits. Each reset cleared the field.

| Player location | First two groups ready (s) | Post-fight arrivals | Reinforcement ready (s) | Ambient foot / rider movement | Frame time median / p95 |
|---|---|---|---:|---|---|
| A · original, 7.9 km away | 1.173 / 1.035 | 2/2 | 1.015 | 33/36 · 117/234 | 24 / 25 ms |
| B · camera at (1796, 125, 68) | 1.340 / 1.277 | 1/1 | 1.167 | 71/71 · 37/57 | 23 / 24 ms |
| C · checked pavement at (1776, 139) | 1.312 / 1.288 | 3/3 | 1.047 | 16/36 · 34/111 | 22 / 24 ms |

Movement counts cover the first 16 s after victory. The read-only meter compared consecutive observations of the same living actor, model, cohort and relationship group within 90 m of the intersection. Each pair counts once per interval, with movement at least 0.5 m. A rider can move with a vehicle. Frame times are engine-reported intervals rounded to milliseconds and grouped into approximately two-second batches over the opening 20 s of combat (848, 868 and 896 frames). These are single trials with different traffic, casualties and cache histories. The small differences cannot establish a performance gain or a change in navigation.

## Distant shallow view

The camera looked east about 15° below the horizon from around (1535, 126, 68), over 260 m from the street. Between runs the camera returned home and streaming focus cleared. Every approach passed through the overhead area. Earlier trials could warm assets. We checked actual collision at four formation offsets and used the same field-centred observer throughout.

* A started at 0/4 loaded. The two groups recovered collision in 0.15 and 0.17 s and equipped in 1.626 and 1.389 s. One initial click hit an entity. Collision dropped to 0/4 again as the 15 s focus expired. Combat still finished. Two survivors arrived after a steep hit was rejected and a street click recovered in 0.15 s. A new group equipped in 1.265 s and an individual equipped after a clear alternative click. No comparable ambient pairs were present in the 16 s after the late casualty. This cannot establish a freeze.
* B lost verified player collision during the pan. Entering the settled view directly succeeded, with the player at (1532, 126, 68). All nine pre-order readings still showed 0/4. A surface retry near (1800, 143) shifted focus and the player safety check failed before creation. Idle frame time over comparable 19 s windows was 24 / 25 ms for both A and B (749 and 766 frames). No battle or post-fight result is available for B here.
* C lost verified player collision during the same pan. A final direct approach on isolated `d45f25b` reached (1538, 126, 68) with 0/4 loaded. No pavement candidate qualified in six seconds. The player remained at home. The added recovery path requested home collision and verified restoration in 0.20 s. Deployment, combat and comparable frame times for C at that angle are unavailable.

## Safety and limits

The trial required an empty field, an exact player identity, a still healthy player on loaded ground and a successful local protection round trip. It validated capsule clearance and nearby occupancy. C also required dry, off-road ground. Only the player’s alpha, damageability, position, velocity and heading were eligible for changes. Existing placement, collision, ownership and cleanup checks stayed active. No freeze, gravity, collision switch, police or NPC-ignore flags were written.

Alpha read 0 and damageability false. The engine visibility flag remained true. Across 71 B and 75 C overhead samples no observed actor reported combat against or contact with the player. That excludes neither detection nor brief interactions. Phone notifications appeared during these trials. Protection was checked by readback, without deliberately injuring the player. An injected error after relocation restored B in 0.52 s. Normal exits restored B and C in 0.50 s each. The other safety stops after moving took 0.50–0.58 s. A separate observer confirmed the original coordinates (0.000 m reported error), heading, zero velocity, alpha 255, damageability enabled, 130 HP, no wanted level, loaded collision and released focus. Hard shutdown has no native recovery callback. The test does not establish safety under process loss.

[Original report](https://github.com/diskondire/GTA-VI-RTS/issues/1) · [Reproduction and recovery](../testing/city-recovery.md)
