# Benchmarks

Measured on 2026-12-25 on one machine: Windows 11, AMD Ryzen 9 7900X (12 cores, 24 logical CPUs),
NVIDIA GeForce RTX 5070 Ti, Godot 4.5.1-stable (official build). The machine was shared with other
build jobs while these ran, so expect run-to-run differences; two runs of the same code are shown where
they were made. Raw logs are in `docs/benchmarks/`.

## Simulation: one day at 500, 2,000 and 5,000 inhabitants

Command (headless, from the project folder):

```sh
godot --headless --path . -s res://tests/bench_ticks.gd
# options: -- --sizes=500,2000,5000 --days=60
```

**The towns are a synthetic fixture** (`tests/bench_fixture.gd`), built for measurement and not grown by
play: a valley of the size each target needs, a grid of roads, finished houses (about 3.6 inhabitants
each) and workplaces in fixed proportions, families moved in and stores stocked. Each town settles for
20 days, then 60 days are timed one by one with `Time.get_ticks_usec()` around `KSim.step_day()`.
Inhabitant counts move while the days run (births, deaths, arrivals, departures), so the range seen
during the timed days is given. Static memory is Godot's `OS.get_static_memory_usage()` after the run.

Final code (`docs/benchmarks/ticks-final.txt`):

| Target | Map | Houses | Workplaces | Inhabitants while timed | Jobs filled | Day mean | Median | p95 | Max | Static memory |
|---|---|---|---|---|---|---|---|---|---|---|
| 500 | 128 x 88 | 139 | 147 | 518-534 | 211 of 211 | 4.60 ms | 4.25 ms | 7.30 ms | 8.28 ms | 35 MB |
| 2,000 | 192 x 132 | 556 | 584 | 1,875-1,999 | 833 of 842 | 24.13 ms | 24.63 ms | 29.10 ms | 30.58 ms | 38 MB |
| 5,000 | 288 x 200 | 1,389 | 1,456 | 4,329-4,862 | 1,916 of 2,092 | 60.03 ms | 58.90 ms | 76.78 ms | 114.98 ms | 44 MB |

An earlier run of the same simulation code (`docs/benchmarks/ticks-after-optimisation-earlier-run.txt`)
measured 4.84 / 20.61 / 83.59 ms mean for the three sizes, which shows the spread on this shared machine.

Before the employment search was reworked (`docs/benchmarks/ticks-before-optimisation.txt`):
6.25 / 39.59 / 369.44 ms mean (p95 7.76 / 49.17 / 458.15 ms). A profile of the 5,000 town put 58% of
the day in the employment search and another 28% in recomputing watch-house and chapel coverage. The
fix (decision D-11 and D-12 in `docs/DECISIONS.md`) skips searches from workplaces that nobody without
work can reach, stops when nobody is left to hire and caches coverage; it hires the same people (the
autoplay test reaches its city charter on the same day, 873, before and after).

What this means in play: the game runs at most 4 days a second, and one day is computed in one frame.
Up to a few hundred inhabitants a day costs a few milliseconds. At 2,000 inhabitants each day costs
about 20-35 ms, a visible hitch at every day change; at 5,000 about 60-165 ms. The game does not spread
a day over several frames yet (see ROADMAP.md).

## Rendering: frame time of a grown town

Measured by the capture tour (`--ronin-perf=FILE`) at the end of its run, on the town of the late
screenshots: day 1,490, 465 inhabitants, 238 buildings, window 1600 x 900, Compatibility renderer.
At each speed 300 frames are recorded: frame times in Ronin Sim's `RoninBench`, draw calls from
Godot's `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` monitor. With vsync on, the display's refresh rate caps the
frame rate, so the vsync-off probes show the cost of each layer: each probe hides one layer, waits 30
frames, then times 120 frames by the wall clock.

Final code (`docs/benchmarks/frame-timing-final.txt`):

| Measurement | Result |
|---|---|
| Speed 1 (0.6 days a second), vsync on | frame mean 6.00 ms, median 5.56 ms, max 132.54 ms; 345 draw calls |
| Speed 3 (4 days a second), vsync on | frame mean 5.69 ms, median 5.56 ms, max 10.48 ms; 345 draw calls |
| Day step during those frames | 5.82 ms (1 day), 5.43 ms (6 days) |
| Vsync off, everything shown | 3.85 ms a frame |
| Vsync off, without walkers and smoke | 2.00 ms |
| Vsync off, without the interface | 1.87 ms |
| Vsync off, without buildings and roads | 3.40 ms |
| Vsync off, without the valley floor | 3.61 ms |

The maximum at speed 1 (about 130 ms) is a single slow frame among the 300; its cause was not
investigated.

Before the art was baked into an atlas (`docs/benchmarks/frame-timing-before-atlas.txt`, day 1,085,
418 inhabitants, 236 buildings): frame mean 34.72 ms at speed 1 with 2,598 draw calls, 43.69 ms at speed
3 with 3,827 draw calls, 44.10 ms a frame with vsync off. Decision D-20 in `docs/DECISIONS.md` explains
the change.

Probe results move by about one millisecond between runs on this machine; read them as orders of
magnitude, not exact costs.

## Not measured

* Frame time on other GPUs, on integrated graphics, on Linux or macOS: not recorded.
* Frame time with 2,000 or more inhabitants in a town grown by play: not recorded (the fixture is
  headless).
* Save and load times: the test log notes the size of a day-150 save (355,087 bytes); times not recorded.
