# Screenshots

Every picture here is a capture of the running game (Godot 4.5.1, Compatibility renderer, Windows 11,
NVIDIA GeForce RTX 5070 Ti), taken on 2026-12-25. Nothing was drawn or edited afterwards. Pictures 01 to
12 come from the capture tour in `scripts/game/capture_tour.gd` (window 1600 x 900); the `review-` pictures
were taken by the independent review (see the end of this page and [VERIFICATION.md](../../VERIFICATION.md)).

The twelve tour pictures were captured again by the review, after two fixes that change what they show:
the valley floor now shows the season and weather of the day reached at once (before, it eased towards
them for seconds after days stepped at once, so the first `05-winter.png` and `10-late-town.png` showed
autumn trees in winter and in summer), and the title's backdrop valley is now seed 2, on which the
scripted player keeps growing (the earlier seed starved on day 166, so the first `01-title.png` showed a
village stopped by famine, not one grown for 250 days). The town, the days and every figure in pictures
02 to 12 are the same as in the first captures.

All twelve come from one run of this command, started in the project folder:

```sh
godot --path . --resolution 1600x900 -- --ronin-shots="<absolute folder>" --ronin-perf="<absolute file>.txt"
```

On the build machine `godot` was the studio's wrapper (`tools/godot-iso.sh`, which keeps Godot's data
inside the project). The tour wrote into a git-ignored scratch folder; the PNGs were then copied here
unchanged. The frame timings of the builder's run are in `docs/benchmarks/frame-timing-final.txt`; the
review's run measured the same within noise (VERIFICATION.md).

How the tour works: it drives the real game through the controller's own functions (the ones the buttons
and keys call). Years pass through `KGame.step_days` with the built-in scripted player (`KAutoplay`) making
the building and council decisions. The tour holds the game clock between its own steps, so every run of
the command reaches the same days and gives the same town; only animated details (walkers, smoke, falling
snow, the title screen's suggested seed) differ between runs. Valley seed 7 ("Buheiseth") is used from
picture 02 on.

| File | What it shows |
|---|---|
| `01-title.png` | The title screen. Behind it the backdrop valley (seed 2), grown for 250 days by the scripted player. |
| `02-new-valley.png` | A new valley (seed 7) founded through the title screen's button: six families camp on the green, the old road leads in, the first reeve's note asks for a road. Town-tier buildings are greyed out. |
| `03-early-village.png` | Summer of year 2: streets, the first houses, fields, windmills, a granary and fishers by the water. The house tool is chosen; its label gives the cost and says the spot under the pointer can be built. |
| `04-production-chains.png` | The production-chain view (key C), autumn of year 2: threads from each workplace to its store and from the stores to the workshops, as thick as the flow, each workplace tagged with its output per day or its harvest. |
| `05-winter.png` | Winter of year 2: snow on fields, trees and roofs, chimney smoke and falling snow. The treasury is at -1 gold: wages are paid until it is more than 200 gold in debt. |
| `06-market-and-prices.png` | The market and prices ledger (F1): stock, workshop stop limits, price against usual, daily demand and standing trade orders per good; last season's treasury books; the three neighbouring towns' caravans. |
| `07-council-petition.png` | A council petition in spring of year 3 (during a flood): the Merchants' League asks for guards against bandits. Each option lists its effects; the game waits for the answer. |
| `08-charters.png` | The charters ledger (F3) in autumn of year 6: the village is a town; the city charter's seven requirements and how far the town is from each. |
| `09-city-charter.png` | The end of a won game in autumn of year 12: the city charter is granted (462 inhabitants). The player may play on, load a save, found another village or leave. |
| `10-late-town.png` | The city in summer of year 13, during a drought, after playing on: 465 inhabitants, burgher houses, a chapel, watch houses, the market and the trading post. |
| `11-chronicle-charts.png` | The chronicle (F4): stitched charts of people and households, contentment and council support, the treasury, and days of food and people without work over thirteen years, plus this and last year's births, deaths, weddings, arrivals and departures. |
| `12-settings.png` | Settings, opened from the pause menu (Esc): volumes, window mode, resolution, interface size and the first-game notes, kept in `user://settings.cfg`. |

## Review pictures

Taken by the independent review on 2026-12-25 with `tests/review/review_shots.gd`, which boots the real
main scene in a window, drives it through the functions the buttons call and saves the window. Each run
used its own empty Godot data folder (`RONIN_GODOT_HOME`, so `user://` was
`<home>/appdata/Godot/app_userdata/Ronin- Kingdoms/`), prepared as shown, from the project folder:

| File | What it shows | How |
|---|---|---|
| `review-settings-refused.png` | The game started with a planted `settings.cfg` whose volume is `Resource ("user://review-probe/payload.gd")`, a script that prints a line when loaded. The settings screen says "settings file holds objects; defaults used", every value is at its default, and the script did not run (its line is not in the log). Before the review's fix the same file passed the check and the script ran at start-up. 1600 x 900. | `printf '[audio]\nmaster=Resource ("user://review-probe/payload.gd")\n' > "<user>/settings.cfg"`, a `payload.gd` with a `static func _static_init()` that prints, then `godot --path . --resolution 1600x900 -s res://tests/review/review_shots.gd -- --out="<folder>" --what=settings` |
| `review-save-refused-1280x720.png` | The smallest window the settings offer, 1280 x 720, chosen in `settings.cfg`. Seed 7 played 240 days by the scripted player, saved to slot 1; slot 2 holds the first half of that file. Loading slot 2 is refused with one sentence and the running game is left as it was. The whole top bar, with the four ledger buttons and the menu button, fits because the interface is drawn at 85% (before the review's fix it ran 170 px off the right edge). | `printf '[video]\nresolution = Vector2i(1280, 720)\n' > "<user>/settings.cfg"`, then `godot --path . -s res://tests/review/review_shots.gd -- --out="<folder>" --what=save` |
| `review-market-1280x720.png` | The same run a moment later: the market and prices ledger (F1) at 1280 x 720 fits the window. | as above |
