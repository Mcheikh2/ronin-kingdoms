# Verification

> This is the builder's own record for 0.1.0. The independent review of the same day, its fixes (0.1.1)
> and the figures that changed (59 tests, the example's state hash) are in [../VERIFICATION.md](../VERIFICATION.md).

What was run to check Ronin: Kingdoms 0.1.0, on 2026-12-25, and what each run showed. All runs used
Godot 4.5.1-stable (official) on Windows 11 (AMD Ryzen 9 7900X, NVIDIA GeForce RTX 5070 Ti), through the
studio wrapper `tools/godot-iso.sh`, which gives Godot a private data folder inside the project. Commands
below are written with `godot` for that executable.

## Automated tests

```sh
godot --headless --path . -s res://tests/run_tests.gd > tests/last-run.txt 2>&1
```

Result: **55 passed, 0 failed, 0 skipped in 100.8 s**, exit code 0. Full log: `tests/last-run.txt`
(the one engine `ERROR` line in it is expected: the settings test feeds a damaged file to Godot's
parser and declares that error in advance).

| Suite | Tests | What it proves |
|---|---|---|
| `test_terrain.gd` | 4 | Same seed, same valley; seeds differ; every valley tried is playable (green on dry ground, river, old road, resources); small maps work |
| `test_roads.gd` | 4 | Walkers follow the roads, take the shortest way, lose the way when a road is cut; bridges cost planks |
| `test_economy.gd` | 3 | Two years of play: every unit of every good is accounted for by the ledger, every coin of the treasury is booked; recipes; stock limits stop workshops |
| `test_market.gd` | 6 | Scarcity and demand raise prices, prices move day by day within bounds, council price caps, a town shortage shows in prices, caravans carry surplus away |
| `test_population.gd` | 5 | Same seed and decisions, same people; births, deaths, arrivals and departures add up; homes, families and jobs stay consistent; marriages join two households and never siblings |
| `test_seasons.gd` | 4 | 120-day calendar; winters cold and snowy; fuel and fishing follow the seasons; fields grow in spring and summer and are harvested in autumn |
| `test_politics.gd` | 4 | Petitions wait and apply once; heavy tax costs approval; charters need their requirements; famine ends the game |
| `test_save.gd` | 9 | Round trip is the same game; a loaded game continues identically for two years; truncated, damaged, foreign, newer-version, wrong-typed and out-of-range files are refused with a sentence; writes are atomic and keep a backup |
| `test_audio.gd` | 3 | The synthesised music and nine effects: no clipping, no DC offset, no click at the loop seam or at an effect's ends, 16-bit streams; loudness recorded |
| `test_autoplay.gd` | 3 | The scripted player grows seed 1 for four years ([53, 92, 125, 183] inhabitants), wins the town charter on day 324 and the city charter on day 873, and does the same thing twice |
| `test_ui.gd` | 10 | The real main scene: title screen, founding from the title (number and word seeds), tools, roads, houses, refusals, demolish, speed, pause, ledgers and map views (with production-chain tags that do not overlap), the council card, save and load through the slot screens, the end screens, settings kept and bad settings files ignored, and mouse and key events pushed into the window reaching the map through the interface |

## The game in a window

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="<absolute folder>" --ronin-perf="<absolute file>"
```

The capture tour played seed 7 for thirteen years through the controller's own functions, with the
scripted player deciding, and saved twelve screenshots (`docs/screenshots/`, described in
`docs/screenshots/README.md`). Every PNG was opened and looked at: none is blank, black, half-loaded or a
placeholder. The tour ran on the final game code; frame timings from the same run are in
`docs/benchmarks/frame-timing-final.txt`. Two runs of the tour (before and after the last change to the
chain view) reached the same days with the same town (day 1,490, 465 inhabitants, 238 buildings).

Visual review against the art direction (embroidered tapestry, linen-label interface, stitched borders)
was done on these pictures and on earlier tours; fixes that came out of it include rivers drawn as one
ribbon on diagonals, the atlas that made the town draw in about 6 ms instead of 35-44 ms, a settings
screen that no longer prints a local folder path, and production-chain tags that no longer cover one
another.

## Benchmarks

```sh
godot --headless --path . -s res://tests/bench_ticks.gd
```

Results, method and the synthetic nature of the benchmark towns: `docs/BENCHMARKS.md`; raw output in
`docs/benchmarks/`.

## Example

```sh
godot --headless --path . -s res://examples/headless_village.gd -- --seed=7 --years=6
```

Run twice; the two outputs were identical, state hash included. The output is quoted in
`examples/README.md`.

## Fresh clone

Commit `5d69ad4` was cloned into an empty git-ignored folder (with its own empty Godot data folder) and
used as a newcomer would, following the README:

| Step | Command | Result |
|---|---|---|
| Import | `godot --headless --path . --import` | exit 0 in about 8 s; no tracked file changed |
| Tests | `godot --headless --path . -s res://tests/run_tests.gd` | 55 passed, 0 failed, 0 skipped in 87.7 s, exit 0 |
| Example | `godot --headless --path . -s res://examples/headless_village.gd -- --seed=7 --years=6` | the same state hash as in the working copy (`eb27c0df...`) |
| Play | `godot --path . --resolution 1280x720 --quit-after 300` | the game window ran for 300 frames and closed itself, exit 0, no errors logged |

The commit after it changed only this file, `STATUS.md` and the manifest.

## Not verified

* A person playing with a physical mouse and keyboard. The interface test pushes mouse and key events into
  the window's viewport (the path the operating system's events take inside Godot), and the capture tour
  calls the controller's functions; nobody clicked by hand.
* Listening: the audio was checked by numbers (levels, seams, clicks), not by ear.
* Fullscreen modes, resolutions other than 1600 x 900 and interface sizes other than 100 % on screen
  (their settings are saved and reloaded in the tests, but the layouts were not captured).
* Linux, macOS, other graphics cards, integrated graphics.
* Whether the state hash is the same on other platforms.
* Towns of more than about 500 inhabitants grown by play in a window (the 2,000 and 5,000 benchmarks are
  headless fixtures).
* The CI workflow in `.github/workflows/ci.yml` (never run; no remote).
