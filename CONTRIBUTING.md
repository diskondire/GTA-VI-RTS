# Contributing to GTA VI RTS

Start from `main` and use a topic branch. Keep each pull request focused on one change. Describe the observed problem, the expected result and how to reproduce it.

## Run the offline checks

Use Node.js with luau-web 1.5.1 and Python 3. Run these commands from the repository root.

```sh
node tests/check.mjs
python -B -m unittest discover -s tests -p "test_*.py"
```

If luau-web is outside the project, pass its entry file as the first argument to `node tests/check.mjs`. The Luau harness simulates native responses. Report offline and in-game results separately. For runtime changes, include strict VISE validation results when available.

## Protect the running game

Keep experiments outside `scripts/`. Preserve entity identity, ownership and cleanup checks. Keep browsing, team ownership and selection separate. Never reload during a battle or pending cleanup. Wait for **Field clear** and exit RTS before changing installed scripts.

For native observations, include the commit, game and VISE versions, location, camera angle and observed outcome. Mention prior visits that may have warmed the streaming cache. Keep raw gameplay logs, screenshots, saves, settings and local installation files private.
