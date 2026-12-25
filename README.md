# Ronin: Kingdoms

A medieval village-to-city builder on a generated river valley, stitched like an embroidered tapestry.

![The city of Buheiseth in its thirteenth summer](docs/screenshots/10-late-town.png)

Six families camp on a village green in a river valley. You lay the roads, raise their houses, sow the
fields, fell the timber and open the market; they marry, have children, take jobs along the roads you
laid, buy bread at market prices from their wages and leave if life is better elsewhere. Seasons change
the work, the council of guilds brings petitions, caravans come to trade. Meet the duke's terms and the
village becomes a town, then a city.

Every inhabitant is simulated as a person (age, family, home, job, food, warmth, contentment) in packed
arrays rather than as a node, so a few hundred people cost a few milliseconds a day. Everything you see
is drawn in code (no image files): linen ground, wool threads, stitched outlines, linen-label interface.
The music and the sound effects are computed at start-up.

* **For players** of Banished-, Pharaoh- or Anno-style city builders who want a small, readable town with
  real people and real prices.
* **For Godot developers** who want a working reference of a data-oriented simulation in GDScript:
  deterministic seeds, fixed ticks, save files that refuse bad input, headless tests and benchmarks.

Code is MIT, original assets CC BY 4.0. Status: **playable slice** (see [Status](#status)).

## Screenshots

| | |
|---|---|
| ![Title screen](docs/screenshots/01-title.png) | ![A new valley](docs/screenshots/02-new-valley.png) |
| Title screen over a living backdrop valley | A new valley: the founders camp on the green |
| ![Early village](docs/screenshots/03-early-village.png) | ![Production chains](docs/screenshots/04-production-chains.png) |
| Year 2: streets, houses, fields and mills | Production chains (C): flows and output per day |
| ![Winter](docs/screenshots/05-winter.png) | ![Market and prices](docs/screenshots/06-market-and-prices.png) |
| Winter: snow on roofs and fields, chimney smoke | Market and prices (F1): stock, prices, trade orders |
| ![Council petition](docs/screenshots/07-council-petition.png) | ![Charters](docs/screenshots/08-charters.png) |
| The council waits for your answer | Charters (F3): the duke's terms for a city |
| ![City charter](docs/screenshots/09-city-charter.png) | ![Chronicle](docs/screenshots/11-chronicle-charts.png) |
| Victory: the city charter | Chronicle (F4): thirteen years in charts |

All pictures are real captures of the game; [docs/screenshots/README.md](docs/screenshots/README.md)
says how each was made.

## How to play

**Goal.** Win the city charter. The village first claims a town charter (110 inhabitants, 10 cottages or
better, a market, 300 gold, contentment 52, 30 days of food in store), then the city charter (360
inhabitants, 24 townhouses or better, 6 burgher houses, a chapel, 1,200 gold, contentment 60, 60 days of
prosperity in a row). The charters ledger (F3) shows how far you are. After the victory you may play on.

**You lose** to famine (30% of the people hungry and under 6 days of food in store for 30 days in a row),
to revolt (unrest reaches 100) or when everyone has left.

**The loop.**

1. Lay roads (R, drag) from the green. A building works only when it touches a road joined to the green.
2. Build houses (H). Families camping on the green move in; a house rises from hut to cottage, townhouse
   and burgher house when its family's needs are met for 30 days, and falls back when they are not.
   Cottages need food, fuel and a market in reach; townhouses (after the town charter) also need
   pottery, two kinds of food or drink and a watch house nearby; burgher houses also need ale, a chapel
   nearby and a contented family. Each rise costs materials and a fee paid by the family.
3. Feed the town: fields (F) grow grain from spring to autumn, the mill grinds flour, the bakery bakes
   bread; fishers (N) fish the river (less in winter). Granaries (G) store food.
4. Build with timber and stone: woodcutters (L) fell and replant forest, the sawmill makes planks,
   the quarry (Q) cuts stone. Storehouses (B) hold materials. After the town charter: clay pits and the
   kiln (pottery), the brewery (ale), watch houses and the chapel.
5. Open the market (M). Households buy from their wages at market prices; prices rise when stores run
   low and fall when they fill. The treasury pays wages and collects the hearth tax.
6. Build a trading post (T) and set standing orders in the market ledger (F1): sell above a level, buy up
   to a level. Caravans from three neighbouring towns trade at their own prices.
7. Answer the council (F2). Sixteen kinds of petitions and events (seed corn, newcomers at the ford, the
   price of bread, wage demands, a toll, bandits, a fever, a guild monopoly...) each offer options whose
   effects are listed on the card. Four factions (Farmers' Guild, Craft Guilds, Merchants' League, The
   Commons) hold twelve seats; their approval follows their members' contentment and your decisions.
8. Watch the seasons: a year is 120 days. Springs can flood, summers can bring drought, winters are cold
   and households burn more logs.

The reeve's notes (seven short steps) guide a first game; they can be hidden at any time or turned off in
Settings. Every valley comes from a seed (a number or any words); the same seed always gives the same
valley.

### Controls

| Key or mouse | Action |
|---|---|
| Left click | Select a building or place the chosen one; with the road tool, press and drag to lay a road |
| Right click | Put the tool down |
| Right or middle drag, WASD, arrow keys | Pan |
| Mouse wheel | Zoom |
| H, F, G, B, L, N, M, Q, T | House, field, granary, storehouse, woodcutter, fisher, market, quarry, trading post (other buildings from the build bar) |
| R | Lay roads (drag) |
| X | Clear (demolish) |
| C | Production chains view |
| V | Soil view (fertility) |
| F1, F2, F3, F4 | Market and prices, council, charters, chronicle |
| Space | Pause and resume |
| 1, 2, 3 | Speed: 0.6, 1.5 or 4 days a second |
| Esc | Put the tool down, close the ledger or clear the selection; otherwise the pause menu |
| F10 | Frame and day timings |

## Install and run

Ronin: Kingdoms is a Godot project run from source. You need **Godot 4.5.1** (the standard build, not
.NET) from [godotengine.org](https://godotengine.org/download/archive/4.5.1-stable/). No other
dependencies: the two Ronin addons it uses are included in `addons/`.

```sh
git clone <this repository> ronin-kingdoms
cd ronin-kingdoms
godot --headless --path . --import    # first time only: imports fonts and builds the class list
godot --path .                        # play
```

`godot` stands for the Godot 4.5.1 executable on your system (for example
`Godot_v4.5.1-stable_win64.exe`). You can also open `project.godot` in the Godot editor and press F5.
There are no exported binaries (see [docs/DECISIONS.md](docs/DECISIONS.md), D-26).

### Tests, benchmark and example

```sh
godot --headless --path . -s res://tests/run_tests.gd                 # 59 tests; exit code = failures
godot --headless --path . -s res://tests/run_tests.gd -- --only=save  # one suite
godot --headless --path . -s res://tests/bench_ticks.gd               # day time at 500 / 2,000 / 5,000 inhabitants
godot --headless --path . -s res://examples/headless_village.gd -- --seed=7 --years=6
```

The last full run is in [tests/last-run.txt](tests/last-run.txt): 59 passed, 0 failed. The suites cover
the valley generator, roads and pathfinding, conservation of goods through the production chains, market
prices, population determinism and family books, hiring of the nearest job seekers along the roads,
seasons, the council, charters, famine, revolt and an empty valley, saves (round trip,
identical continuation, refused damaged, truncated, foreign, newer, wrong-typed and out-of-range files,
atomic writes with a backup), audio (measured numerically), multi-year autoplay to the city charter, and
the interface (the real main scene, driven by mouse and key events pushed into its window and through its
buttons, and resized to 1280 x 720 and 1366 x 768). Results and method of the benchmarks:
[docs/BENCHMARKS.md](docs/BENCHMARKS.md). The independent review's checks and their results are in
[VERIFICATION.md](VERIFICATION.md); its probes are in `tests/review/`.

### Screenshot tour

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="/absolute/folder" --ronin-perf="/absolute/folder/perf.txt"
```

Plays thirteen years of seed 7 through the game's own commands, saves twelve PNGs and writes frame
timings. It opens a window and needs about a minute.

## Configuration and files

Settings are changed in the game (title screen or pause menu, Settings) and kept in
`user://settings.cfg`:

| Section | Key | Values | Default |
|---|---|---|---|
| `audio` | `master`, `music`, `sfx` | 0.0 to 1.0 | 0.8, 0.55, 0.8 |
| `video` | `window_mode` | 0 windowed, 1 fullscreen, 2 exclusive fullscreen | 0 |
| `video` | `resolution` | `Vector2i(w, h)`, one of 1280x720, 1366x768, 1600x900, 1920x1080, 2560x1440 | 1600x900 |
| `video` | `ui_scale` | 0.8 to 1.5; a window too narrow for the top bar at that size gets the largest size that fits (85% at 1280 wide, 90% at 1366, at most 105% at 1600) | 1.0 |
| `game` | `tutorial` | `true` or `false` | `true` |

A missing, damaged or hand-edited file never stops the game: each value is checked and falls back to its
default. A file with anything but such plain lines (sections, `;` comments and `key = value` with a
number, `true`/`false`, a plain string or a `Vector2i`) is ignored before Godot parses it, so it cannot
construct engine objects or load scripts.

Saves are in `user://saves/`: `slot1.rksave` to `slot3.rksave` and `autosave.rksave` (written at the start
of every season), each with a `.bak` copy of the previous save. Loading refuses a damaged, truncated,
foreign or newer file with one sentence saying why, and the running game is left as it was.

`user://` is Godot's data folder for this game:

* Windows: `%APPDATA%\Godot\app_userdata\Ronin- Kingdoms\`
* Linux: `~/.local/share/godot/app_userdata/Ronin- Kingdoms/`
* macOS: `~/Library/Application Support/Godot/app_userdata/Ronin- Kingdoms/`

(Godot replaces the colon of the game's name with a hyphen in the folder name; the Windows folder was
seen on the test machine, the Linux and macOS ones follow Godot's rule and were not checked.)

## Platforms and requirements

* Tested on **Windows 11** only (Godot 4.5.1, NVIDIA GeForce RTX 5070 Ti, AMD Ryzen 9 7900X). Linux and
  macOS should work with the same Godot version but were not tried.
* Graphics: Godot's Compatibility renderer, which needs OpenGL 3.3.
* A window of at least 1280 x 720 is expected; the interface was laid out at 1600 x 900 and is drawn
  smaller in narrower windows (85% at 1280 x 720, seen in a window by the review).
* Memory: the headless benchmark process reported 35-44 MB of static memory (Godot's own count) for
  towns of 500 to 5,000 inhabitants; the windowed game was not measured.

## Status

**Playable slice.** The whole loop (found a valley, build, grow, trade, answer the council, win or lose,
save and load) was played through the interface by the capture tour and the interface tests, and by the
scripted player over thirteen years. What is known to be missing or rough:

* Balance was tuned against the scripted player, not against many human games, and it is hard on that
  player: in the review's run of 13 valleys for 13 years (VERIFICATION.md), 2 won the city charter (seeds
  1 and 7), 8 were still towns after 13 years and 3 starved (seeds 77 and 20261225 in their second
  summer, seed 4242 in the summer of year 7). Whether people do better was not tested.
* One day is computed in one frame. From about 2,000 inhabitants a day takes 20-35 ms on the test
  machine, a visible hitch at each day change; at 5,000 about 60-165 ms (docs/BENCHMARKS.md).
* Goods live in town-wide stores with a storage reach (no carriers walking goods around); walkers are a
  visual sample of real workers.
* The production-chain view gets crowded in a large town; tags are moved apart but threads still cross.
* No exported builds, no localisation (English only), no gamepad, no accessibility options beyond the
  interface size.
* Wages stop only once the treasury is more than 200 gold in debt, and a day's wages are paid whole, so
  the debt goes deeper: the scripted player's valleys reached -227 to -882 gold. This is by design but
  larger than the 200 the threshold suggests.

[ROADMAP.md](ROADMAP.md) lists what comes next.

## How it is built

[ARCHITECTURE.md](ARCHITECTURE.md) describes the simulation (packed arrays, a fixed day step, seeded
random streams), the views and the interface. Choices and their reasons: [docs/DECISIONS.md](docs/DECISIONS.md).
What was checked and how: [docs/VERIFICATION.md](docs/VERIFICATION.md). Problems met with the two Ronin
addons: [docs/UPSTREAM-FEEDBACK.md](docs/UPSTREAM-FEEDBACK.md).

## Contributing

Bug reports, balance notes from real games and pull requests are welcome; see
[CONTRIBUTING.md](CONTRIBUTING.md) and the [code of conduct](CODE_OF_CONDUCT.md). Security issues:
[SECURITY.md](SECURITY.md).

## Licence and credits

* Code: [MIT](LICENSE).
* Original assets (everything drawn in code, the icon, the computed music and sounds): [CC BY 4.0](ASSETS_LICENSE.md),
  listed in [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md).
* Fonts: IM Fell English SC (Igino Marini), Alegreya (The Alegreya Project Authors) and Alegreya Sans
  (The Alegreya Sans Project Authors), SIL Open Font License 1.1, bundled in `assets/fonts/`.
* Ronin WorldKit and Ronin Sim (MIT), vendored in `addons/`; Godot Engine (MIT), not included.

Every dependency, font and asset with its licence and source: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
