# Airport streaming and pedestrians — isolated Issue #1 experiment

The owner reported missing check-in detail and an apparently empty terminal. The original view was roughly (-2320, -809, 11.36) looking almost horizontally. Terrain collision was already reported loaded. The airport map destination landed at a different level, so it is not a substitute for this view.

## What was observed

- On 262888b the guarded player-at-eye test held for about 12 seconds with 0–5 mm reported separation, alpha 0 and damage disabled. The movement clearance guard stopped it. On the repeat visit check-in detail was visible with the player still home. The next move was refused by the occupancy check. Both runs returned to the original position with reported error 0.000 m, health 109, alpha 255, damage enabled and collision on. Field clear, focus release and camera shutdown were logged. There was no matched cold-cache image pair. Neither an improvement from the player move nor sustained following is established.
- With 6ae830a in normal free flight, before deployment, two temporary read-only observers counted live non-player humans in 45 m spheres. The first found 12 near the camera, including 10 in interior 117761 and two exterior. Check-in was 49.4 m from that camera. A later sample found four within 45 m of the original check-in point, all within 2.5 m vertically and in 117761. Nearest distance was 7.4 m. At the then-current camera, 86.5 m from check-in, four of five were more than 2.5 m below it.
- At check-in the coordinate query returned 81665 without confirmed readiness. The collision query returned 117761 ready. The camera also produced a different pair of ready IDs elsewhere. A count based on the coordinate ID alone would have missed all four check-in pedestrians. These are different times and overlapping volumes. Counts cannot be added or treated as population change, line of sight, rendering, task state or proof of an empty terminal.

## Candidate and acceptance

For free flight within 95 m horizontally of check-in and world Z between 3 and 21, use the camera eye instead of a potentially distant orbit target and its ground height. Give deliberate placement and order retries priority. Only pin a valid cold interior identified by collision, releasing the owned pin on a room change, departure, map travel, home or cleanup. Normal F2 does not relocate the player. No traffic or crowd overrides, forced spawns, interior identifiers or IPL names are used to populate the terminal.

Test the identical shallow approach from outside the streaming area, then repeat warm. Check actual surfaces, signs and pedestrians on the same level, collision, floor placement, order recovery and exit. Record disagreement between interior IDs separately. Verify that going overhead restores normal ground focus and leaving releases focus and any acquired pin. Keep Issue #1 open until live acceptance. Never reload during an encounter or cleanup.
