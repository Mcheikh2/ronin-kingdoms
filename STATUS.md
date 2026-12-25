# Status: Ronin: Kingdoms (G08)

2026-12-25, version 0.1.1. Status: **playable slice**. Independent review: **verified with issues**
(VERIFICATION.md).

## What works

The whole loop: found a valley from a seed, lay roads, build houses and workplaces, grow a village of
individual inhabitants through the seasons, run the production chains and the market, trade with three
neighbouring towns, answer the council, claim the town and city charters (victory) or lose to famine,
revolt or abandonment; title screen, pause menu, settings, three save slots and an autosave, first-game
notes.

Evidence:

* 59 headless tests, 59 passed, 0 failed (`tests/last-run.txt`), including the real main scene driven by
  mouse and key events pushed into its window and resized to 1280 x 720 and 1366 x 768.
* A windowed capture tour that plays thirteen years of seed 7 through the game's own functions:
  twelve screenshots in `docs/screenshots/`, frame timings in `docs/benchmarks/frame-timing-final.txt`.
* A tick benchmark on synthetic towns of 500, 2,000 and 5,000 inhabitants (`docs/BENCHMARKS.md`).
* A headless example that prints the same state hash run after run (`examples/README.md`).
* The independent review: a fresh clone of the builder's last commit imported and passed its 55 tests;
  the benchmark, the example and the tour gave the builder's figures; 13 valleys played 13 years by the
  scripted player with balanced books and no errors; 400 altered saves refused or played without errors.

Details: `VERIFICATION.md` (independent review) and `docs/VERIFICATION.md` (the builder's own checks).

## Fixed by the review (0.1.1)

* A planted `settings.cfg` could load a script and run it at start-up; settings are now checked line by
  line before Godot parses them.
* The tour's winter and late-summer pictures showed autumn trees; the ground now shows the day's season
  after days stepped at once, and the pictures were captured again.
* The title's backdrop valley starved after a few seconds and stood still; it now uses seed 2 and plays on.
* At 1280 x 720 and 1366 x 768 the top bar's ledger and menu buttons were off the screen; the interface
  is now drawn smaller when the bar does not fit.
* README: the real data folder name (`Ronin- Kingdoms`), the treasury's debt and the balance as measured.

## Known limits

* Balance is tuned against the built-in scripted player and is hard on it: of 13 valleys over 13 years,
  2 won the city charter and 3 starved. Human play was not tested.
* One simulated day is computed in one frame: in very large towns (2,000 or more inhabitants) each day
  change is a visible hitch.
* The treasury can go several hundred gold into debt: wages stop only below -200 and a day's wages are
  paid whole.
* No exported binaries (no export templates on the build machine): run from source with Godot 4.5.1.
* Tested on Windows 11 only.

## Release

`builds/ronin-kingdoms/` (in the studio's workspace, outside this repository) holds a source archive of
the release commit, its SHA-256 checksum, the licences and `BUILD.txt` with the exact command.

## Next steps

See `ROADMAP.md`: spread a day over several frames, balance from human games, a clearer chain view in
large towns, Linux and macOS runs, exported builds.
