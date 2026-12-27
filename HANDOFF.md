# GTA VI RTS · ChatGPT and Codex handoff

**Experiment 02 is complete offline. In-game validation is pending.** This file replaces the temporary pause notes from `4fdf01d`. The [tested source and tests](https://github.com/diskondire/GTA-VI-RTS/tree/c7001e5a27b24aac0a473a3ce16413b6bbda8e12) build on Mouse 01.1 (`cc3a7ae`). Check current `main` and local changes before editing. This snapshot may predate later work.

## Start a fresh chat

> Read HANDOFF.md and README.md in the private diskondire/GTA-VI-RTS repository on main. Check the current code and test results against the handoff. Keep this standalone VISE and Luau project separate from RydeME. Work offline until I explicitly authorize installation or game testing. Distinguish simulated results from in-game evidence. Follow my latest request for the next task.

If the chat cannot access this private repository, attach this file and the relevant source files. Keep the repository private.

## Goal and scope

The long-term goal is a single-player sandbox with military gameplay first, combining squad tactics, individual control and eventually bases. Start on one city block with a target of 5–10 units after single-unit movement works. Keep future factions flexible. The user prefers concise, independent recommendations.

The prototype targets VISE 1.0.0 and GTA VI 1.0.2.1. No installation, game launch or RydeME changes were part of Experiment 02. There is no unit selection, spawning, pathfinding, combat or economy yet. The left drag box is visual only.

## Where to look

| File | Responsibility |
|---|---|
| [README.md](README.md) | Controls, exit recovery and a checklist for a future authorized game session |
| [scripts/rts_mouse.luau](scripts/rts_mouse.luau) | F7 and End, camera ownership, cursor, button edges, HUD, terrain tick order |
| [scripts/lib/rts_terrain.luau](scripts/lib/rts_terrain.luau) | Projection calibration, collision request, hit validation and marker reprojection |
| [tests/check.mjs](tests/check.mjs) and [tests/mock.luau](tests/mock.luau) | Luau compilation, simulated VISE environment, input and lifecycle checks |
| [tests/world.luau](tests/world.luau) and [tests/terrain.luau](tests/terrain.luau) | Synthetic camera, delayed hits, independent plane intersection and regression checks |

## Preserve these behaviors

1. Capture the last displayed cursor and viewport on right press. The HUD samples buttons and draws. Game native calls run on script ticks. Keep viewport height separate from camera altitude. Sharing them caused the first pan to jump from 34 m to 60 m.
2. Build the ray before moving the camera. The fixed north-up view looks down 72°. Three projected reference points calibrate screen scale and offset. A fourth sample checks agreement within two pixels. Changing camera orientation requires updating the basis and tests.
3. Probe from 0.25 to 240 m along the ray, ignoring the player. Track one active request and retain only the newest queued ray. A replacement, Delete or exit discards the old result. Poll discarded requests while ticks are available. The script drops a request after 1.5 seconds of accumulated tick time. Engine cancellation is unverified.
4. Reject missing hits, reported entities, invalid coordinates or normals, slopes over 45°, hits outside the ray tolerance and detected water at or above the surface within 5 cm. A failed water lookup can leave water undetected. Flat roofs and bridges can pass. A green marker alone cannot establish a navigable destination.
5. Reproject the accepted XYZ **after** camera movement on each tick to prevent one-frame lag. Hide it offscreen or on a projection error and keep the coordinates for recovery. Home retains it. A new click clears it even if the replacement fails.

## Reproduce the offline evidence

With Node and an existing `luau-web` 1.5.1 module, run either command from the repository root. The second form accepts an existing entry file outside normal Node resolution.

```sh
node tests/check.mjs
node tests/check.mjs "/path/to/luau-web/src/index.js"
```

All **17 groups passed**. The 3,240 synthetic picks covered four viewport sizes from 4:3 to 32:9, three FOV values in both axis conventions, shifted projections, three heights, three slopes and 15 cursor positions. Maximum simulated error was **0.00071 m** against an independent plane intersection and **0.0740 px** on reprojection. The suite requires less than 0.03 m and 1 px.

Other checks cover input timing, camera recovery, pan and zoom, rapid clicks, stale results across sessions, invalid surfaces, timeouts and native errors. The harness injects both scripts into a mock environment. It cannot confirm VISE module loading, real mouse routing, rendered-frame timing, collision accuracy or performance.

## Native evidence and open questions

- VISE's [UI helper](https://github.com/letilav0/VISE/blob/v1.0.0/scripts/lib/ui_kit_game.luau#L160-L167) shows world-to-screen projection. Check actual HUD alignment at the center and edges during pan and zoom.
- The [shape-test notes](https://github.com/letilav0/VISE/blob/v1.0.0/docs/re-shards/graphics-script-tasks-1.0.2.1.md#L569-L572) and [trainer example](https://github.com/letilav0/VISE/blob/v1.0.0/plugins/vise-menu/src/trainer.cpp#L6012-L6031) informed the calls. The trainer uses a synchronous probe. Confirm the asynchronous status values (1 pending, 2 complete), mask `-1`, flags `4` and output buffers on the target build.
- The [handle helper](https://github.com/letilav0/VISE/blob/v1.0.0/plugins/luau/src/plugin.cpp#L4339-L4359) checks for a nonzero handle. Verify which static surfaces report one. Test shorelines and bridges against the [trainer water lookup](https://github.com/letilav0/VISE/blob/v1.0.0/plugins/vise-menu/src/trainer.cpp#L7934-L7950).

When live testing is authorized, follow the [checklist](README.md#later-in-game-checklist). Record build versions, resolution, frame rate, input mode, panel message, visible drift and relevant `[RTS Mouse]` or `[RTS Terrain]` log entries. Stop on unintended game actions or camera recovery failures.

## Recommended next experiment

For Experiment 03, select **one script-owned soldier** and attempt one move to a marked point. Verify the available VISE movement and navigation calls first. Track arrival, blocked routes, cancellation, timeout and cleanup. Never take control of ambient pedestrians. Measure spawning hitches, script tick cost and streaming limits before scaling to a squad. Keep route success separate from surface selection.
