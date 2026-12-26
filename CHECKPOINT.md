# Experiment 02 — paused for usage reset

Local branch `checkpoint/experiment-02` starts at verified 01.1 commit `cc3a7ae`. No 02 push, install or game launch. Leave VODKA and RydeME untouched. Wait for the user to resume.

The working prototype uses `scripts/rts_mouse.luau` and `scripts/lib/rts_terrain.luau`. Right-click captures the pointer, calibrates the ray with world-to-screen samples and queues a collision probe. A green diamond marks the projected world hit. Delete clears it. No NPC orders or reachability checks yet.

The 11 existing offline groups and one flat-ground center-click smoke test passed with luau-web 1.5.1. Run `node tests/check.mjs` with an optional path to an existing luau-web entry module. Do not install dependencies. The test runner loads the real script and module against simulated VISE calls. No native gameplay evidence.

## Resume here

1. Expand `tests/terrain.luau` using `tests/world.luau` for off-center slopes, different FOVs and aspect ratios, panning and zooming, stale clicks, clear/exit while pending, invalid hits, water, occluding entities, timeouts and native failures. Check whether marker projection lags during pan and how outstanding probes expire.
2. Review the native assumptions and update the 01.1 README for both required files, controls and limitations. Rerun offline tests and inspect the diff. Remove this temporary handoff from the finished version.
3. When resumed, finish 02 and push the verified result to `diskondire/GTA-VI-RTS` main as requested. Keep everything offline. The next planned experiment is individual soldier selection and movement.
