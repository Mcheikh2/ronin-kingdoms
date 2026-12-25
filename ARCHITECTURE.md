# Architecture

Ronin: Kingdoms is a Godot 4.5.1 project written in GDScript, rendered with the Compatibility renderer
(OpenGL 3.3). It has three layers:

1. **The simulation** (`scripts/sim/`): plain `RefCounted` classes over packed arrays. It knows nothing
   about nodes, drawing or input, so it runs headless for the tests, the scripted player, the benchmark and
   the example.
2. **The views** (`scripts/render/`, `shaders/`): nodes that read the simulation's arrays and draw the valley
   as an embroidered tapestry. They never change the simulation.
3. **The game and its interface** (`scripts/game/`, `scripts/ui/`, `scripts/core/`): the controller turns
   keys, clicks and buttons into the simulation's commands, which are the same functions the tests and the
   scripted player call.

```mermaid
flowchart LR
  subgraph sim [Simulation: RefCounted, packed arrays, no nodes]
    VG[KValleyGen + Ronin WorldKit] --> T[KTerrain]
    T --> S[KSim: state, day step, commands]
    S --- B[KBuildings]
    S --- P[KPeople]
    S --- R[KRoads]
    S --- E[KEconomy]
    S --- W[KWeather]
    S --- PO[KPolitics]
    S --- TR[KTrade]
    S --- PR[KProgression]
    S --> SV[KSaveIO: Ronin Sim snapshots]
  end
  subgraph views [Views: read only]
    G[KGroundView: shader over data texture]
    ST[KStructureView: fields, roads, buildings, border]
    AT[KArtAtlas: baked embroidery]
    L[KLifeView: walkers, smoke, sails, carts]
    O[KOverlayView: ghost, chains, markers]
    FX[KWeatherFx: rain, snow]
  end
  subgraph game [Game and interface]
    K[KGame: clock, camera, input]
    H[KHud, KPanels, KMenus]
    TU[KTutorial]
  end
  S --> G & ST & L & O
  AT --> ST & L & O
  K -- commands --> S
  H -- commands --> K
  A[KAutoplay: scripted player] -- commands --> S
  TST[tests/run_tests.gd] --> S & K
```

## Folders

| Path | What it holds |
|---|---|
| `scenes/main.tscn` | The only scene: a `KGame` node. Everything else is built in code. |
| `scripts/sim/` | The simulation: data classes, the day's systems (`sys_*.gd`), saves, the scripted player. |
| `scripts/render/` | Map views, the art atlas, the embroidery primitives (`KStitch`) and the palette (`KPal`). |
| `shaders/ground.gdshader` | The valley floor: linen weave, meadow, trees, water, rock, snow, flood, soil view. |
| `scripts/ui/` | Theme and stitched style box, top bar and build bar, ledgers, menus, glyphs, charts. |
| `scripts/game/` | The controller (`KGame`), the first-game notes (`KTutorial`), the capture tour. |
| `scripts/core/` | Autoloads: `Settings` (user://settings.cfg) and `Sfx` (audio), plus `KSynth`, which computes every sound. |
| `addons/ronin_worldkit/` | Ronin WorldKit, vendored: erosion, climate, drainage, rivers, biomes, resources. |
| `addons/ronin_sim/` | Ronin Sim, vendored: fixed-tick clock, PCG32 random streams, snapshots, state hashes, timings. |
| `addons/ronin_capture/` | The studio's screenshot autoload, active only with `--ronin-shots=DIR`. |
| `tests/` | The headless test runner and its suites, the tick benchmark and its synthetic fixture. |
| `examples/` | `headless_village.gd`: grow a village without a window and print its chronicle. |

## Simulation

### Time

One tick is one day. A season is 30 days and a year 120 days (spring, summer, autumn, winter). The game
runs whole days through Ronin Sim's `RoninClock` (one tick a second at scale 1, at most three ticks a frame)
with a time scale of 0.6, 1.5 or 4 days a second. The simulation never sees frame time, so the same
commands give the same town at any speed and on any machine.

### State

`KSim` owns everything that is saved:

* `KTerrain`: one value per tile (height, water, ground class, fertility, forest, stone, clay, river
  distance), row-major. Only the forest changes during play (felling and regrowth).
* `KBuildings`: a struct of arrays with a free list and an occupancy grid (tile to building id). A building
  is a site (needs builders and worker-days) or active. Houses have a level (hut, cottage, townhouse,
  burgher house); workplaces have job slots. Fields keep their sowing, growth and harvest in `fa`/`fb`/`fc`.
* `KPeople`: persons (birth day, sex, household, spouse, mother, job, fed, warm, satisfaction) and
  households (home, coins, a pantry of bread, fish, logs, pottery and ale), each with a free list.
* `KRoads`: the road grid (1 road, 2 bridge), connected components, breadth-first distance fields over
  roads, each building's access tile, and an `AStarGrid2D` for walker paths.
* `KEconomy`: town stock per good in whole units, storage capacity per class (food, materials), prices,
  stock limits, the treasury and a ledger through which every unit and coin passes.
* `KWeather`, `KPolitics`, `KTrade`, `KProgression`: the season's weather and its events, the council,
  the neighbouring towns and the charters.
* The random streams (`RoninRng`, PCG32) derived from the valley seed, with their states.

### The day step

`KSim.step_day()` runs the systems in a fixed order:

1. Weather for the day; at a season's start the treasury's season books close and the hearth tax is
   collected (again at mid-season); floods and droughts are announced.
2. The road network and storage reach are refreshed if roads or buildings changed; watch-house and chapel
   coverage is refreshed only when it could have changed.
3. `KProduction`: construction sites advance with their builders; workplaces run their recipes at a rate
   set by staff, terrain, season and weather, limited by inputs, storage and stock limits.
4. `KMarket`: households buy at market prices from their coins, country folk pay market dues, wages are
   paid.
5. `KPopulation`: households eat, burn logs, break pottery and drink ale; fed and warm levels follow;
   satisfaction follows needs, home and policy; births and deaths; marriages every tenth day; widowed
   elders move in with a child; families arrive and leave by contentment and free homes.
6. `KHousing`: homes for families; houses rise or fall a level by the needs their household met.
7. `KLabour`: every fifth day, and the day after buildings, roads, homes or workers changed, each
   workplace with vacancies (food first, sites next, then crafts and services) hires the unemployed from
   the nearest homes along the roads (up to 90 road tiles).
8. Prices move towards their targets; caravans trade at the trading post; forests regrow.
9. Statistics, the council (modifiers expire, petitions arrive), charters and the end of the game; history
   is sampled every five days for the charts.

### Commands

Every change the player can make is a method of `KSim`: `place`, `build_road`, `road_line`, `demolish`,
`decide`, `set_trade_order`, `set_stock_limit`, `claim_charter` and a few more. The interface, the scripted
player (`KAutoplay`) and the tests call these and nothing else, so a test driven by the scripted player
exercises the same paths as a person playing.

### Randomness and determinism

Every random draw comes from a `RoninRng` stream derived from the valley seed. Stream states are saved.
The same seed and the same commands give the same valley and the same history; a loaded game continues
exactly as the original would have. Engine randomness is used only for things that are never saved
(the wobble of a stitch, the drift of a smoke puff).

### Saves

`KSaveIO` writes every array and state into a Ronin Sim snapshot: named, typed sections, a schema version
(1) and a checksum. A write goes to `<slot>.rksave.tmp` first and is renamed over the slot; the previous
save is kept as `<slot>.rksave.bak`. Loading reads into a fresh `KSim` and checks the container, the
checksum, the game id, the schema version, every section's type and length and the ranges of indices before
the running game is replaced. A refused file leaves the running game untouched and is explained in one
sentence (truncated, not a Ronin: Kingdoms save, made by a newer version, damaged, inconsistent).

## Views

* **`KGroundView`**: one sprite whose texture is a per-tile data image (one texel per tile) and whose
  shader embroiders it: linen weave, stitched meadow, cross-stitched trees, water in running stitches, rock
  hatching, contour lines, season colours, snow, flood and the soil view. The data image is rebuilt only
  when trees change; season and weather are shader parameters that ease towards the day's values over about
  a second, except after a jump of more than three days (days stepped at once), which is shown at once.
* **`KArtAtlas`**: every building at every level, each field stage, road pieces, walkers, smoke puffs,
  markers and the border band are embroidered once, at twice the map's scale, into a `SubViewport`. The map
  then draws each as one textured rectangle. This took a late town from 2,600-3,800 draw calls and
  35-44 ms a frame to about 350 draw calls and 6 ms (docs/BENCHMARKS.md).
* **`KStructureView`**: fields, roads and bridges, buildings and sites, and the map's border, each on its
  own `KDrawLayer`, each redrawn only when the simulation's revision counters say it changed.
* **`KLifeView`**: a sample of real workers walking their real road paths to work, tents of families
  camping on the green, chimney smoke, mill sails and caravan carts. Purely cosmetic; redrawn at most 60
  times a second.
* **`KOverlayView`**: the placement ghost with its reach, the road being laid, the demolish target, the
  selection, markers on stalled workplaces, and the production-chain view (threads from workplaces to
  stores and from stores to workshops, as thick as the flow, with each workplace's output per day; tags
  are moved apart so they do not cover one another).
* **`KWeatherFx`**: rain and snow drawn over the map in screen space from a hash of index and time.

## Interface

The theme is built in code (`KTheme`): linen labels with stitched borders (`KStitchBox`, a custom
`StyleBox`), walnut ink, madder and weld threads, IM Fell English SC for titles, Alegreya Sans for the
interface and Alegreya for prose. Icons are drawn in code (`KGlyph`), charts are stitched (`KChart`).

* `KHud`: top bar (date, weather, people, arrivals and departures, contentment, treasury, days of food,
  storage use), build bar, info label, chronicle ticker, the reeve's notes.
* `KPanels`: market and prices (F1), council (F2), charters (F3), chronicle with charts (F4).
* `KMenus`: title screen, pause menu (Esc), save and load slots, settings, the council's petition card, the
  end of the game. A menu, a petition or the end screen holds the clock.

## Tests, benchmark and capture

* `tests/run_tests.gd` is a headless runner (`SceneTree` script) over eleven suites; the process exit code
  is the number of failed tests. Engine errors are counted as failures unless a test declares them.
* `tests/bench_ticks.gd` times the day step on a synthetic fixture town (`tests/bench_fixture.gd`) of about
  500, 2,000 and 5,000 inhabitants.
* `scripts/game/capture_tour.gd` runs only with `--ronin-shots=DIR`: it drives the real game through the
  controller's commands, holds the clock between its own steps so every run gives the same pictures,
  saves screenshots and measures frame and day timings.
