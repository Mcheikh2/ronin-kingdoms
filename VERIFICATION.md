# Independent verification: Ronin: Kingdoms (G08)

**Date:** 2026-12-25. **Reviewer:** verify agent, wave 2 (RONIN Labs), not the builder.
**Reviewed:** the builder's last commit `9cdfa609770cd1218495cf4623aa5080486f85ae` (version 0.1.0). The
fixes below were committed on top of it and released as 0.1.1. The builder's own record is
[docs/VERIFICATION.md](docs/VERIFICATION.md); this file is the independent one.

**Verdict: verified with issues.** The builder's claims reproduce: a fresh clone imports and its 55 tests
pass, the benchmark, the example's state hash and the screenshot tour give the builder's figures, and
every screenshot is a real capture of the game. The review found and fixed one security hole (a planted
settings file could run a script at start-up), two pictures that showed the wrong season, a title
backdrop that stopped after a few seconds, a top bar that ran off the screen in the two smallest offered
windows, and three overstated or wrong statements in the documents. It added four tests for claims that
had none. What stays open is listed at the end; the largest is balance: the scripted player starves on 3
of 13 valleys and wins the city charter on only 2 within 13 years.

## Environment

* Windows 11 Pro 10.0.26300, AMD Ryzen 9 7900X (24 logical CPUs), NVIDIA GeForce RTX 5070 Ti, screen at
  about 180 Hz (vsync frame time 5.56 ms).
* Godot 4.5.1-stable (official), always through the studio wrapper `tools/godot-iso.sh`, with
  `RONIN_GODOT_HOME` set to a folder inside the project's git-ignored `scratch/`, so `user://` and the
  editor settings never touched the user's own Godot folders. Below, `godot` stands for that wrapper.
* Python 3.13 with Pillow, only to crop and compare PNGs and to read the fonts' name tables.
* The machine was shared: other agents ran headless Godot benchmarks at the same time (seen in the
  process list), so timings carry that noise.

## 1. Fresh clone, as a newcomer

| Step | Command | Result |
|---|---|---|
| Clone | `git clone . scratch/clone` (commit 9cdfa60) | 251 files |
| Import | `godot --headless --path . --import` | exit 0, about 10 s, no error or warning; `git status` clean afterwards |
| Tests | `godot --headless --path . -s res://tests/run_tests.gd` | **55 passed, 0 failed, 0 skipped in 84.0 s**, exit 0. One `ERROR` line, the settings test's declared ConfigFile parse error |
| Launch | `godot --path . --quit-after 600` | the window opened on the title screen, ran 600 frames and closed, exit 0, no error in the log |

The vendored addons were compared with their upstream folders as they are today (`diff -r`): Ronin
WorldKit (upstream `68ade4f`) and Ronin Sim (upstream `86e1bd7`) are identical to `addons/`, and
`addons/ronin_capture/ronin_capture.gd` is identical to `tools/godot/ronin_capture.gd`.

## 2. Measurements re-run

| What | Command | Builder | Review |
|---|---|---|---|
| Tick benchmark, synthetic towns | `godot --headless --path . -s res://tests/bench_ticks.gd` | mean 4.60 / 24.13 / 60.03 ms a day at about 500 / 2,000 / 5,000 people | mean 3.77 / 25.36 / 69.37 ms, p95 4.89 / 30.21 / 88.90 ms, max 5.11 / 36.82 / 125.93 ms; same fixture (same people, same 1,916 of 2,092 jobs filled) |
| Example | `godot --headless --path . -s res://examples/headless_village.gd -- --seed=7 --years=6`, twice | hash `eb27c0df...` | still version 0.1.0 (the review's fixes do not touch the simulation): the same chronicle and hash `eb27c0df54601737...` twice. Version 0.1.1: the same chronicle, hash `becb1340b4241220...` twice (a save records the game's version; `examples/README.md` says so now) |
| Capture tour | `godot --path . --resolution 1600x900 -- --ronin-shots=<dir> --ronin-perf=<file>` | day 1490, 465 inhabitants, 238 buildings; frame mean 6.00 ms, 345 draw calls | the same day, people, buildings and every HUD figure in all twelve pictures; frame mean 5.98 ms at speed 1 and 5.57 ms at speed 3, 346 / 345 draw calls; 35 s for the whole run |
| Old saves | a 0.1.0 save made in the fresh clone (seed 7, day 200), loaded by 0.1.1 | - | loaded (day 200, 86 people, same gold) and played 60 more days |

A second tour run from commit `07b53e7` (all code fixes in) matched the committed pictures: 0.08% to
0.58% of pixels differ, all in animated details (walkers, smoke, falling snow), and the top bar differs by
at most 99 pixels, so the narrow-window fix does not change a 1600 x 900 window.

## 3. Features exercised

* **Play loop, pause, speed, ledgers, council, save and load, end screens, settings**: by the interface
  tests (the real main scene) and by the tour; the review also drove the real game in a window through
  `tests/review/review_shots.gd`: found seed 7, played 240 days, saved to slot 1, put the first half of
  that file in slot 2 and pressed slot 2's Load button: "This save was refused: The save file is
  truncated (182185 bytes). It may have been cut off while copying." and the running game's state hash
  was unchanged (`docs/screenshots/review-save-refused-1280x720.png`).
* **Damaged, truncated, newer and foreign saves**: `tests/test_save.gd` (9 tests) passes. Beyond it,
  `tests/review/save_fuzz.gd -- --n=400 --seed=1` changed one value of one section of a day-400 save at a
  time and re-sealed the checksum, then played 30 days of every save the loader accepted: of 393 changes
  (7 drew an empty section and were skipped) 110 were refused and 283 accepted, and **none** printed an
  engine or script error, either when loading or in the 30 days after.
* **Long play by the scripted player** (`tests/review/soak.gd`, 13 seeds, 13 years each, books checked
  every year): no engine or script errors, goods and treasury books balanced every year on every seed,
  slowest day 2-33 ms.

| Seed | Valley | Town charter | City charter | End | People at the last year's end | Lowest treasury |
|---|---|---|---|---|---|---|
| 1 | Stousketh | day 324 | day 873 | victory | 351 | -227 |
| 2 | Shaeshae | day 327 | - | - | 536 | -259 |
| 3 | Kidum | day 390 | - | - | 362 | -793 |
| 7 | Buheiseth | day 303 | day 1383 | victory | 444 | -882 |
| 42 | Shioshae | day 450 | - | - | 309 | -728 |
| 99 | Leibrei | day 312 | - | - | 278 | -569 |
| 1234 | Shaerdgraeth | day 312 | - | - | 382 | -563 |
| 4242 | Lounfu | day 342 | - | famine, day 777 | 229 | -546 |
| 77 | Peidrobei | - | - | famine, day 171 | 33 | -90 |
| 20261225 | Duniokau | - | - | famine, day 166 | 32 | -233 |
| -5 | Kriakraum | day 369 | - | - | 625 | -406 |
| 0 | Waemrae | day 495 | - | - | 470 | -508 |
| 9999999999 | Rythea | day 330 | - | - | 342 | -581 |

  Seed 2 was then run for 25 years: no end, about 590 people from year 16 on.

* **Error paths**: settings files that are damaged, of wrong types, out of range, missing or hostile
  (section 5); a load of an empty slot; building where nothing may be built (interface tests).

## 4. Screenshots

All twelve of the builder's pictures were opened at full size. All are real captures of the game and
match their captions in what they show, with two exceptions found by cropping the trees:

* `05-winter.png` (Winter 16, Year 2) and the README's hero picture `10-late-town.png` (Summer 21, Year 13)
  showed **autumn** tree colours. The ground eased its season colours at `delta * 1.5` a frame, and the
  tour steps days much faster than that. `11` and `12`, taken later on the same day, were already green.
* `01-title.png` was described as a backdrop "grown for 250 days"; on the title's seed the scripted player
  starves on day 166 (same seed, same player, deterministic), where `step_days` stops, so the picture
  showed a village stopped by famine.

After the fixes the tour was run again and every new picture was opened: `01` shows seed 2 grown for 250
days; `05` has snow on fields, trees and roofs; `04` and `08` (autumn) have autumn trees, `10` to `12`
(summer, drought) green trees and a dry meadow. They replaced the old ones in `docs/screenshots/`.

Fresh review pictures, each opened and checked (commands in `docs/screenshots/README.md`):

* `review-settings-refused.png`: the game started with a planted settings file naming a script; the
  settings screen says "settings file holds objects; defaults used" and the script did not run.
* `review-save-refused-1280x720.png`: a truncated save refused at 1280 x 720 (section 3). The first take,
  before the narrow-window fix, showed the top bar's four ledger buttons and menu button off the right
  edge; without the fix the new test measures the bar's end at 1,453 px in a 1,280 px window.
* `review-market-1280x720.png`: the market ledger fits a 1280 x 720 window.

## 5. Security boundaries

* **Settings (fixed).** `Settings.load_settings()` refused a file containing `Object(` or `Resource(` and
  then gave the text to `ConfigFile.parse`. A probe showed the check passed `Object (RefCounted, ...)`,
  `Object<tab>(...)`, `Object;x<newline>(...)` and `Resource ("res://icon.svg")`, and Godot's parser then
  built a `RefCounted` and loaded a `CompressedTexture2D`. With
  `master=Resource ("user://review-probe/payload.gd")` and a payload script with a
  `static func _static_init()` that prints a line, the line was printed: a file placed in the user's data
  folder ran code at start-up. Fixed in `d32abef` by a line check that accepts only the shapes the game
  writes (D-29). Checked three ways: the settings test now feeds seven hostile forms (it fails against
  the old code: four accepted and one parser error), the planted file above is refused when the real game
  starts in a window and the payload's line does not appear, and a hand-edited plain file with comments,
  spaces and Windows line ends still loads.
* **Saves.** Read through Ronin Sim's snapshot reader: header, format version, payload size, checksum,
  section bounds, duplicate and trailing data are checked before any section is used; dictionaries come
  from `bytes_to_var`, which never decodes objects, and their shapes are validated. The fuzz in section 3
  found no crash. As SECURITY.md says, the checksum detects damage, not tampering.
* No network, sockets, `OS.execute` or shell calls anywhere in `scripts/`, `addons/`, `tests/` or
  `examples/` (searched).

## 6. Code, architecture and performance

* The simulation is plain, deterministic GDScript over packed arrays; systems are static functions
  called in a fixed order from `KSim.step_day()`; views read the state and never write it. Tests are
  thorough on the economy's books and on saves. The hiring search (`KLabour.assign`) had no test of its
  central promise; there is one now.
* Hot spots: one simulated day is computed in one frame (60-70 ms at 5,000 people in the synthetic
  fixture, a hitch the README admits); in a grown town of 465 people a frame takes 2.3 ms of work with
  vsync off and draw calls stay near 345 thanks to the art atlas.
* ARCHITECTURE.md said the clock runs "at most two ticks a frame"; `game.gd` sets three. Corrected.

## 7. Licences and open-source files

* Code MIT (`LICENSE`), original assets CC BY 4.0 (`ASSETS_LICENSE.md`), `THIRD_PARTY_NOTICES.md` lists
  the two vendored addons (MIT, licence files present), RoninCapture and the fonts.
* The bundled fonts' own name tables say "This Font Software is licensed under the SIL Open Font
  License" for IM FELL English SC, Alegreya and Alegreya Sans; each family's `OFL-*.txt` is beside the
  fonts. IM FELL English SC carries the Reserved Font Name "IM FELL English SC", which matters only if
  the font is modified; it is bundled unmodified.
* Present: README, LICENSE, ASSETS_LICENSE, CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, CHANGELOG, ROADMAP,
  THIRD_PARTY_NOTICES, issue and pull-request templates, a CI workflow (never run), `.gitignore`,
  `.gitattributes`.

## 8. Design

The look holds together: an embroidered-tapestry valley (linen weave, cross-stitched trees, running
stitch water), wool colours that change with the seasons, linen labels with stitched dashed borders,
OFL book faces, charts drawn as stitched lines. It reads as made for this game, not as a template. Small
flaws remain (section 10): lines of the event ticker are cut mid-word, and in the production-chain view
warning markers sit on top of some tags.

## 9. Fixes made by the review

| Commit | Fix | Proof |
|---|---|---|
| `d32abef` | Settings: line check before Godot parses the file (security) | settings test with seven hostile forms; planted file refused in a real launch |
| `9714c28` | Ground: the day's season shown at once after a jump of days; the tour settles the ground | check in the ledger test (fails on the old code with a 0.05 season gap); recaptured pictures |
| `14a8970` | Title: backdrop seed 2, plays on past an end | title test ends the backdrop's game and checks the valley still moves |
| `096c660` | Interface drawn smaller when the top bar does not fit (1280 x 720, 1366 x 768, 125-150% at 1600) | new test at three window sizes and 150% (fails on the old code: bar ends at 1,453 px); review picture at 1280 x 720 |
| `07b53e7` | Tests for hiring by road distance (fails if the search is reversed), revolt and an empty valley | 59 tests |
| `2958a48` | Recaptured pictures, review pictures, README (data folder `Ronin- Kingdoms`, treasury debt, balance as measured), CHANGELOG, DECISIONS D-29 to D-33, review probes in `tests/review/` | - |
| `82780c6` | Version 0.1.1, this file, the manifest, STATUS, `tests/last-run.txt` | - |
| last commit | SECURITY.md (which called a hand-made save that passes every check "a valid game state") and the manifest's open issues now name that limit as section 10 does; documentation only | - |

Final test run (`godot --headless --path . -s res://tests/run_tests.gd > tests/last-run.txt`):
**59 passed, 0 failed, 0 skipped in 99.4 s**, exit 0, no `ERROR` or `WARNING` line (the settings test
no longer reaches Godot's parser).

## 10. Open issues

| Severity | Issue |
|---|---|
| Medium | Balance against the scripted player: in 13 valleys over 13 years, 2 won the city charter, 8 stayed towns and 3 starved, two of them in their second summer. Human play was not tested, so it is unknown whether people fare better. |
| Medium | One simulated day is computed in one frame: 60-70 ms at 5,000 people (synthetic fixture), a hitch at each day change in very large towns (known, in the README). |
| Low | Wages stop only once the treasury is more than 200 gold in debt and a day's wages are paid whole, so the debt reaches -227 to -882 gold in the scripted player's valleys. Now documented; the rule was not changed (D-33). |
| Low | Event ticker lines are clipped at the panel's edge without an ellipsis; long caravan lines lose their gold figure. |
| Low | Interface sizes 125% and 150% are kept only as far as the top bar fits: at 1600 wide both give 105%, while the settings screen shows the size chosen. |
| Low | In the production-chain view, warning and coin markers sit on top of some output tags (known: the view is crowded). |
| Low | A hand-made save that passes every check may hold inconsistent cross-references (for example household member counts, which the next day's count corrects); the fuzz found no crash from single changes. Acceptable for a single-player game, as SECURITY.md says. |
| Untested | Play by a person with a real mouse and keyboard, audio by ear, fullscreen modes, 1920 x 1080 and 2560 x 1440 windows, Linux and macOS, other GPUs, cross-platform determinism of the state hash, the CI workflow. |

## 11. Release artifact

`builds/ronin-kingdoms/` was rebuilt from the review's last commit (its full hash is in `BUILD.txt`):
a `git archive` of the source tree (`ronin-kingdoms-0.1.1-source.zip`) with `LICENSE`,
`ASSETS_LICENSE.md` and `THIRD_PARTY_NOTICES.md` beside it, `SHA256SUMS.txt` and `BUILD.txt` (commit,
date, exact command and the archive's own check: file list, import and tests from the extracted
archive). The 0.1.0 archive of commit 9cdfa60 was deleted as stale. No executables: export templates
are not installed (D-26).
