# 0002 · Vendored GUT behind a check script

Adopted from the technical assessment on 2026-12-23. Implemented in BR-006 and BR-007, and made stricter in [#35](https://github.com/sthefanoc/bora-racing/issues/35).

## Context

Automated merges need a check that fails when the project is broken. On Godot 4.8 for Linux, each of these still exits with code 0:

- importing a project with a broken script
- a runtime error in a scene
- a GUT test file that does not parse
- a GUT run that finds no tests

`--check-only` is no substitute: it rejects valid scripts that use autoloads.

## Decision

- Commit GUT 9.7.1, a GDScript test framework, with its license in `game/addons/gut/`.
- Run everything through `game/tools/check.sh`: import, load every script and scene, run GUT, smoke-run the main scene and scan the output for errors. CI and developers use the same command.
- Also fail when a test would never run because of its name or folder, when a scene loses nodes while loading, and when the smoke run ends before 120 frames.
  - Update, 2026-12-23: 240 frames since BR-025, to get past the three-second countdown.
- Use `--fixed-fps 60` and test with tolerances, not exact traces.

## Consequences

- Tests need no download, and the GUT version changes only through a PR.
- The repository carries third-party code that we do not edit.
- Never treat a zero exit code from Godot or GUT alone as a pass.
- Scanning output depends on message wording, so recheck the five faults listed in BR-006 when upgrading Godot or GUT.
