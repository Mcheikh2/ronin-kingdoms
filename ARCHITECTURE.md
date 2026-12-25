# Architecture

Ronin: Kingdoms is a Godot 4.5.1 project in GDScript. The simulation is a set of plain `RefCounted` classes
over typed packed arrays; it knows nothing about nodes, drawing or input, runs headless, and is what the
tests, the autoplay and the benchmark drive. The renderer and the UI read the simulation and call the same
command functions the tests call.

```mermaid
flowchart LR
  subgraph sim [Simulation: RefCounted, typed arrays, no nodes]
    VG[KValleyGen\nWorldKit valley] --> T[KTerrain]
    T --> S[KSim\nday step + commands]
    S --> R[KRoads\nroad grid, BFS, AStarGrid2D]
    S --> B[KBuildings\nstruct of arrays]
    S --> P[KPeople\npersons + households]
    S --> E[KEconomy\nstocks, ledger, prices]
    S --> W[KWeather\nseasons, weather, drought, flood]
    S --> PO[KPolitics\nfactions, petitions]
    S --> TR[KTrade\nneighbour towns, caravans]
    S --> PR[KProgression\ncharters, failure]
    S --> SV[KSaveIO\nRoninSnapshot sections]
  end
  subgraph view [Rendering: reads sim state]
    G[GroundView\nshader over data textures]
    ST[StructureView\nroads + buildings, chunked _draw]
    L[LifeView\nwalkers MultiMesh, smoke, weather]
    O[OverlayView\nproduction chains, coverage]
  end
  subgraph ui [UI: linen labels, stitched borders]
    H[HUD, build bar, panels]
    C[Council card]
    M[Main menu, pause, settings]
  end
  S --> G & ST & L & O
  H -- commands --> S
  C -- decide --> S
  A[KAutoplay\nscripted player] -- commands --> S
  TST[tests/run_tests.gd] --> S
```

## Simulation

* **Time.** One tick is one day. A season is 30 days, a year 120 days (spring, summer, autumn, winter). The
  game runs whole days through `RoninClock` (Ronin Sim) at 2, 5 or 12 days a second; the simulation never
  sees frame time.
* **Randomness.** Every random draw comes from `RoninRng` (PCG32) streams derived from the valley seed, or
  from its stateless hashes. Stream states are saved, so a loaded game continues identically.
* **Terrain.** `KValleyGen` builds a valley heightmap from the seed (two ridges, a valley floor that falls
  towards one edge, a side valley, noise) and hands it to Ronin WorldKit's
  `generate_from_elevation`, stopping after the resources stage. WorldKit erodes it, computes climate,
  drainage, rivers, biomes, fertility, timber and stone. Clay is derived from river banks. `KTerrain` keeps
  the result as typed arrays; only forest density changes during play.
* **People.** `KPeople` holds persons and households as struct-of-arrays with free lists. A person has a
  birth day, sex, household, spouse, mother, job, fed and warm levels and satisfaction. A household has a
  home, coins, a pantry (bread, fish, logs, pottery, ale) and its member counts. Births, deaths, marriages,
  elders moving in with their children, immigration and emigration of whole families are decided by
  per-day rules with seeded draws.
* **Buildings.** `KBuildings` is a struct-of-arrays table plus an occupancy grid. A building is a site
  (needs builders and worker-days) or active. Workplaces have job slots; houses have a level (hut,
  cottage, townhouse, burgher house) and one household.
* **Roads and distance.** `KRoads` keeps the road grid, each building's access tile, breadth-first distance
  fields over roads (employment, market reach, storage reach) and an `AStarGrid2D` for walker paths.
* **Economy.** `KEconomy` keeps town stock per good (integers), storage capacity per class, prices and a
  ledger. Production buildings run recipes (fields to granary to mill to bakery to market; forest to
  woodcutter to sawmill to construction; quarry; clay pit to kiln; brewery) at a rate set by staffing,
  terrain richness, season and weather. Households buy at market prices with wages; prices follow supply
  and demand. Every unit that enters or leaves the town goes through the ledger, which is what the
  conservation tests check.
* **Employment.** Every few days vacancies are filled in priority order; each workplace searches outward
  along roads (breadth-first) for the nearest homes with unemployed adults.
* **Weather.** `KWeather` gives each day a season and a weather state from a seeded Markov chain, plus
  droughts (summer), floods (spring) and harsh winters, which change crop growth, fishing, fuel use and the
  picture.
* **Politics.** `KPolitics` keeps four factions (farmers, craft guilds, merchants, commons), their approval
  and council seats, policies (tax, wages, tolls, relief) and a deck of petitions and events with
  conditions and options whose consequences are applied by the same code for the player and the autoplay.
* **Trade.** `KTrade` keeps three neighbouring towns with their own prices and caravans, and the player's
  import and export orders.
* **Progression.** `KProgression` checks the town and city charters' requirements and the failure states
  (famine, unrest, abandonment). The city charter with prosperity is the victory.
* **Saving.** `KSaveIO` writes every array and state into a Ronin Sim `RoninSnapshot` (sections with types,
  a schema version and a checksum), through a temporary file and a rename, keeping the previous save as a
  backup. Loading checks the checksum, the length, the schema version, every section's type and count and
  the ranges of indices before anything replaces the running game.

## Rendering

* **GroundView**: one quad with a canvas shader that reads data textures (ground class, forest density,
  fertility, elevation) and draws linen weave, stitched meadow, cross-stitched trees, water stitches,
  rock hatching and contour lines, with season colours, snow and flood.
* **StructureView**: roads and buildings drawn with `_draw` in chunks of 16 x 16 tiles, redrawn only when
  something in the chunk changes (or the season changes). Buildings are small embroidered elevations with
  stitched outlines.
* **LifeView**: walkers (commuters and carts) as one `MultiMeshInstance2D`, moving along cached road paths;
  chimney smoke, rain and snow drawn in batches.
* **OverlayView**: the production-chain overlay and coverage views.

## UI

Controls are built in code with a theme whose style boxes are a custom `StyleBox` drawing linen and stitched
borders. HUD, build bar, info panel, market and prices, trade, council, charters and population chart,
pause menu (Esc), settings (persisted to `user://settings.cfg`), tutorial notes, game over and victory.

## Tests

`tests/run_tests.gd` is a headless runner (exit code = failures) over suites for production chains and
conservation, population determinism, roads and pathfinding, market prices, seasons and weather, politics
and charters, save and load (round trip and damaged files), audio and an autoplay that builds a village
over several years. `tests/benchmark.gd` measures tick time at 500, 2,000 and 5,000 inhabitants.
