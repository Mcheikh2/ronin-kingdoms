# Screenshots

Every picture here is a capture of the running game (Godot 4.5.1, Compatibility renderer, window
1600 x 900, Windows 11, NVIDIA GeForce RTX 5070 Ti), taken on 2026-12-25 by the capture tour in
`scripts/game/capture_tour.gd`. Nothing was drawn or edited afterwards.

All twelve come from one run of this command, started in the project folder:

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="<absolute folder>" --ronin-perf="<absolute file>.txt"
```

On the build machine `godot` was the studio's wrapper (`tools/godot-iso.sh`, which keeps Godot's data
inside the project). The tour wrote into a git-ignored scratch folder; the PNGs were then copied here
unchanged. The frame timings of the same run are in `docs/benchmarks/frame-timing-final.txt`.

How the tour works: it drives the real game through the controller's own functions (the ones the buttons
and keys call). Years pass through `KGame.step_days` with the built-in scripted player (`KAutoplay`) making
the building and council decisions. The tour holds the game clock between its own steps, so every run of
the command reaches the same days and gives the same town; only animated details (walkers, smoke, falling
snow, the title screen's suggested seed) differ between runs. Valley seed 7 ("Buheiseth") is used from
picture 02 on.

| File | What it shows |
|---|---|
| `01-title.png` | The title screen. Behind it the backdrop valley, grown for 250 days by the scripted player. |
| `02-new-valley.png` | A new valley (seed 7) founded through the title screen's button: six families camp on the green, the old road leads in, the first reeve's note asks for a road. Town-tier buildings are greyed out. |
| `03-early-village.png` | Summer of year 2: streets, the first houses, fields, windmills, a granary and fishers by the water. The house tool is chosen; its label gives the cost and says the spot under the pointer can be built. |
| `04-production-chains.png` | The production-chain view (key C), autumn of year 2: threads from each workplace to its store and from the stores to the workshops, as thick as the flow, each workplace tagged with its output per day or its harvest. |
| `05-winter.png` | Winter of year 2: snow on fields and roofs, chimney smoke and falling snow. The treasury is at -1 gold: it may run up to 200 gold into debt before wages stop. |
| `06-market-and-prices.png` | The market and prices ledger (F1): stock, workshop stop limits, price against usual, daily demand and standing trade orders per good; last season's treasury books; the three neighbouring towns' caravans. |
| `07-council-petition.png` | A council petition in spring of year 3 (during a flood): the Merchants' League asks for guards against bandits. Each option lists its effects; the game waits for the answer. |
| `08-charters.png` | The charters ledger (F3) in autumn of year 6: the village is a town; the city charter's seven requirements and how far the town is from each. |
| `09-city-charter.png` | The end of a won game in autumn of year 12: the city charter is granted (462 inhabitants). The player may play on, load a save, found another village or leave. |
| `10-late-town.png` | The city in summer of year 13, during a drought, after playing on: 465 inhabitants, burgher houses, a chapel, watch houses, the market and the trading post. |
| `11-chronicle-charts.png` | The chronicle (F4): stitched charts of people and households, contentment and council support, the treasury, and days of food and people without work over thirteen years, plus this and last year's births, deaths, weddings, arrivals and departures. |
| `12-settings.png` | Settings, opened from the pause menu (Esc): volumes, window mode, resolution, interface size and the first-game notes, kept in `user://settings.cfg`. |
