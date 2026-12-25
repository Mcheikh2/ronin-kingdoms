# Contributing to Ronin: Kingdoms

Thank you for helping. Bug reports, notes from real games ("my town starved in year 4 because..."),
balance proposals, fixes and new content are all welcome.

## Before you start

* Install **Godot 4.5.1** (standard build). Other versions may import the project differently.
* From the project folder, import once, then run the tests:

  ```sh
  godot --headless --path . --import
  godot --headless --path . -s res://tests/run_tests.gd
  ```

  All 59 tests should pass. The exit code is the number of failed tests.
* Read [ARCHITECTURE.md](ARCHITECTURE.md) and skim [docs/DECISIONS.md](docs/DECISIONS.md): many things
  that look odd (town-wide stores, the treasury allowed into debt, hiring every fifth day) are deliberate.

## Ground rules of the code

* **The simulation never touches nodes.** Everything under `scripts/sim/` is `RefCounted` over packed
  arrays and must keep running headless. Drawing belongs in `scripts/render/`, widgets in `scripts/ui/`.
* **Every player action is a `KSim` command.** The interface, the scripted player and the tests call the
  same functions. A new action gets a command in `KSim` first, then a button or key.
* **Determinism.** Random draws in the simulation come from the seeded `RoninRng` streams, never from
  `randf()` or `RandomNumberGenerator`. Iterate in a fixed order (ids, not dictionaries whose order may
  change). If you add state, add it to `KSaveIO` and to the state hash, and bump the schema version when
  old saves can no longer be read.
* **Balance lives in `scripts/sim/defs.gd`.** A new building or good should be a row in its tables, not a
  new system.
* **Typed GDScript.** Static types everywhere; no warnings in the editor.
* **Art direction.** Embroidered tapestry: linen ground, the wool colours of `KPal`, stitched outlines
  from `KStitch`. No gradients, glows, photographs or default-theme widgets. Assets are drawn in code;
  if you add a file asset, it must be your own work under CC BY 4.0 (or a compatible licence) and listed in
  `assets/ATTRIBUTION.md` and `THIRD_PARTY_NOTICES.md`.

## Tests

Add a test when you fix a bug or change a rule of the simulation: the suites in `tests/` are plain
`RefCounted` scripts whose `test_*` methods receive the runner (`t.check`, `t.eq`, `t.near`, `t.note`).
Interface tests (`tests/test_ui.gd`) boot the real main scene; they may `await` frames.

When a change affects the day step's cost, run `tests/bench_ticks.gd` before and after and put both
results in the pull request.

When a change is visible, run the capture tour and attach the pictures it changed:

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="/absolute/folder"
```

## Pull requests

* One topic per pull request, with a short description of what changed for the player.
* Include the test output (`59 passed, 0 failed` or the new count).
* Update `CHANGELOG.md` under "Unreleased", and `docs/DECISIONS.md` if you made a design choice.
* By contributing you agree that your code is released under the MIT licence and your artwork or sound
  under CC BY 4.0.

## Reporting bugs

Use the bug report template. The most useful report has the valley seed, the day (shown in the top bar),
what you did and what happened, and, if possible, the save file (`user://saves/`, see the README for the
folder on your system).
