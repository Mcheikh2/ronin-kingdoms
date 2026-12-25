# Status: Ronin: Kingdoms (G08)

2026-12-25, version 0.1.0. Status: **playable slice**.

## What works

The whole loop: found a valley from a seed, lay roads, build houses and workplaces, grow a village of
individual inhabitants through the seasons, run the production chains and the market, trade with three
neighbouring towns, answer the council, claim the town and city charters (victory) or lose to famine,
revolt or abandonment; title screen, pause menu, settings, three save slots and an autosave, first-game
notes.

Evidence:

* 55 headless tests, 55 passed, 0 failed (`tests/last-run.txt`), including the real main scene driven by
  mouse and key events pushed into its window.
* A windowed capture tour that plays thirteen years of seed 7 through the game's own functions:
  twelve screenshots in `docs/screenshots/`, frame timings in `docs/benchmarks/frame-timing-final.txt`.
* A tick benchmark on synthetic towns of 500, 2,000 and 5,000 inhabitants (`docs/BENCHMARKS.md`).
* A headless example that prints the same state hash run after run (`examples/README.md`).
* A fresh clone, imported and tested as the README says: 55 passed, 0 failed; the game window starts and runs without errors.

Details: `docs/VERIFICATION.md`.

## Known limits

* Balance is tuned against the built-in scripted player, not against human games.
* One simulated day is computed in one frame: in very large towns (2,000 or more inhabitants) each day
  change is a visible hitch.
* No exported binaries (no export templates on the build machine): run from source with Godot 4.5.1.
* Tested on Windows 11 only.

## Release

`builds/ronin-kingdoms/` (in the studio's workspace, outside this repository) holds a source archive of
the release commit, its SHA-256 checksum, the licences and `BUILD.txt` with the exact command.

## Next steps

See `ROADMAP.md`: spread a day over several frames, balance from human games, a clearer chain view in
large towns, Linux and macOS runs, exported builds.
