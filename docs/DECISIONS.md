# Decisions

Choices made while building Ronin: Kingdoms, with the reason for each. Newest last.

## Simulation

**D-01. One tick is one day; a year is 120 days.** Four seasons of 30 days keep the farming year readable
(sow in spring, grow in summer, harvest in autumn, rest in winter) while a person's life still spans
decades of play. Speeds are 0.6, 1.5 and 4 days a second, so a year takes about 3 minutes 20 seconds at
normal speed and 30 seconds at the fastest.

**D-02. People and buildings are struct-of-arrays in plain `RefCounted` classes.** A node per inhabitant
does not scale in GDScript; packed arrays with free lists do, and they save and hash cheaply. The
simulation never touches nodes, so it runs headless for tests, the autoplayer and the benchmark.

**D-03. Town-wide stores with storage reach, not carried goods.** Goods live in one town pool per good,
limited by the storage capacity of granaries and storehouses (two classes: food and materials) and
reachable only by workplaces within 90 road tiles of a store. Carrying every unit with a porter is the
classic way such games grow slow and opaque; a pool with reach keeps the economy legible and cheap.

**D-04. Money flows through the treasury.** The treasury pays wages and collects the hearth tax (twice a
season), market dues from country folk (income from outside the valley) and export sales; households buy
at market prices from their wages. Construction costs gold and materials. This is the economy's sink and
source; Banished-style games without money cannot show prices.

**D-05. Demand is what households need, prices follow cover.** Each good has a base price; the target
price rises as the days of cover (stock / smoothed daily demand) fall below 30 and falls above, with an
elasticity of 0.55, clamped to 0.7x-3x the base, moving 8% of the way each day. The council can cap
prices. Neighbouring towns have their own prices; caravans buy surplus and sell shortages.

**D-06. Stock limits per good.** The player can set a stock limit; a workshop whose output reached its
limit stops and frees its inputs. Without limits, a large town floods its stores with whatever is
easiest to make.

**D-07. Woodcutters replant; the jobless forage.** Forests regrow around woodcutters, so timber is a
renewable chain. Unemployed adults gather a little food, which keeps a young village from starving while
fields are sown.

**D-08. Famine is not poverty.** The game is lost to famine only when at least 30% of the people are
hungry and the stores hold under 6 days of food for 30 days in a row. Hunger caused by empty purses
(households that cannot pay) lowers contentment and drives families away but does not end the game.

**D-09. Demographics against the boom-bust trap.** Widowed elders living alone move in with a child's
household, freeing their house; couples found a new household when a house is free; whole families
migrate in and out according to contentment and free homes. Families arrive with children up to 12, so
the first weddings come six or seven years in.

**D-10. The village's road network is the green's.** A building works only when it touches a road joined
to the village green. Commutes are measured along roads (up to 90 tiles).

**D-11. Employment is searched along the roads, from the workplace out.** Every fifth day, and on any day
after buildings, roads, homes or workers changed, each workplace with vacancies (food first,
sites next, then crafts and services) hires unemployed adults from the nearest homes. Two shortcuts keep
it fast without changing who is hired: a distance field from the homes that still have someone to hire
lets a workplace with nobody in reach skip its search, and hiring stops when nobody is left. Measured on
the 5,000-inhabitant fixture: a day went from 369 ms to 84 ms (see docs/BENCHMARKS.md); the autoplay test
reaches its city charter on the same day (873) as before the change.

**D-12. Coverage of watch houses and chapels is cached.** It is recomputed only when buildings change or
a watch house or chapel gains or loses its staff.

**D-13. A council of twelve seats.** Farmers 3, craft guilds 3, merchants 1, commons 5. Each faction's
approval follows the contentment of its members and the council's decisions; petitions arrive from the
factions with two or three options whose effects are listed on the card. Unrest at 100 is revolt.

**D-14. Charters are the progression and the victory.** Village to town (110 inhabitants, 10 cottages, a
market, 300 gold, contentment 52, 30 days of food), town to city (360 inhabitants, 24 townhouses,
6 burgher houses, a chapel, 1,200 gold, contentment 60, 60 prosperous days in a row). The city charter is
the victory; the player may play on.

**D-15. Determinism.** Every random draw comes from Ronin Sim's PCG32 streams derived from the valley
seed; stream states are saved. The same seed gives the same valley and history (test_population,
test_autoplay), and a loaded game continues exactly as the original would have (test_save).

**D-16. The autoplayer is part of the game.** `KAutoplay` is a scripted player that uses only the
player's commands. It runs the title screen's living backdrop, the capture tour and the long tests. Its
purse rule spends a large treasury on light taxes and generous wages, as a good player would; without
it a town hoarded gold while families went hungry for want of coins.

## Saves and settings

**D-17. Saves are Ronin Sim snapshots.** Typed sections (`RoninSnapshot`) with a schema version and a
checksum. Loading checks the container, the checksum, the game id, the schema, every section's type and
length and the ranges of indices before anything replaces the running game; a refused save leaves the
running game untouched and says why in one sentence. Writes go through a temporary file and a rename,
and the previous save is kept as `.bak`. An autosave is written at the start of every season.

**D-18. Settings are plain text and checked value by value.** `user://settings.cfg` is read as text; a
file that tries to build engine objects (`Object(`, `Resource(`) is refused before parsing, and every
value is checked for type and range and falls back to its default.

## Rendering and interface

**D-19. Embroidered tapestry, drawn in code.** Linen ground (a canvas shader over data textures), wool
palette (madder, woad, weld, walnut, sage), stitched outlines. No image files except the icon. The
interface uses linen labels with stitched borders (a custom `StyleBox`), IM Fell English SC for titles
and Alegreya / Alegreya Sans for text.

**D-20. Bake the art into an atlas.** Each antialiased line or circle is its own draw command in Godot's
canvas renderer; a late town drew 2,600-3,800 commands a frame (35-44 ms). Buildings, field stages,
walkers, smoke puffs and the border bands are now painted once into a `SubViewport` atlas at twice the
size and drawn as textured rectangles, textured passes before untextured ones so they batch: about 326
draw calls and 6 ms a frame at 1600x900 (docs/BENCHMARKS.md).

**D-21. The walkers and smoke redraw at most 60 times a second.** On high refresh-rate screens the life
layer redrew every frame for no visible gain.

**D-22. Diagonal rivers are one ribbon.** The water field in the ground shader bridges diagonal
neighbours so a river crossing tiles diagonally is drawn as one band instead of beads.

**D-23. Leaving the pause menu brings back what is waiting.** The council's petition and the end screen
both hold the clock; leaving the pause menu over them shows them again instead of stalling the game.

**D-24. The capture tour ignores the pointer and close requests.** During `--ronin-shots` the real mouse
must not light up buttons. Window close requests that the game did not send (six were logged in one
run on the shared build machine; three earlier tours ended early without a word) are now noted in the
log and ignored until the tour ends.

## Keys

**D-25.** WASD or arrows pan, wheel zooms, middle or right drag pans, right click puts a tool down. H house,
F field, G granary, B storehouse, L woodcutter, N fisher, M market, Q quarry, T trading post, R road,
X demolish, C production chains, V soil, F1 market, F2 council, F3 charters, F4 chronicle, Space pause,
1-3 speed, Esc back / pause menu, F10 frame and day timings.

## Release

**D-26. No exported binaries.** Export templates are not installed on the build machine, so the release
is the source tree, run with Godot 4.5.1 (`godot --path .`). `builds/ronin-kingdoms/` holds a source
archive of the release commit.

## Capture and polish

**D-27. The capture tour holds the clock.** While the tour waits for frames, the game clock would add
days by itself, so two runs of the same command reached different days (one run won the city charter
on day 963, the next not at all). With `KGame.tour_hold` set, only the tour's own steps move the
calendar, and every run reaches the same days and the same town; the hold is released for the timing
measurements at the end.

**D-28. Production-chain tags are moved apart.** In a grown village the output tags of neighbouring
workplaces covered one another. When the view is rebuilt (each day, or when buildings change), a tag that would cover one placed
before it moves up or down by whole tag heights (up to three) until it is clear. The interface test
checks that no two tags overlap in a village of a year and more.

## Independent review (2026-12-25)

Decisions taken by the review agent (wave 2) while checking the builder's claims; VERIFICATION.md has the
evidence.

**D-29. Settings are checked line by line, not by words.** The word check (`Object(`, `Resource(`, ...)
was bypassed by `Object (`, a tab or a `;` comment between the name and its bracket, all of which Godot's
parser accepts, and `Resource ("user://x.gd")` loaded a script and ran its `_static_init` when the game
started. Godot offers no ConfigFile mode that refuses objects, so the game now accepts only the shapes it
writes itself (numbers, booleans, plain strings, `Vector2i`) and refuses the whole file otherwise. A
hand-edited file with comments, spaces or Windows line ends still loads.

**D-30. The ground settles after a jump of days.** Play moves at most three days a frame, so a longer jump
only comes from days stepped at once (the tour, the debug key). Then the season, snow and flood are shown
at once instead of eased; normal play keeps the gentle easing. The tour also settles the ground after each
of its steps, because its winter search steps one day a frame and would otherwise outrun the easing.

**D-31. The title's backdrop is seed 2 and plays on.** The scripted player starved on the old seed
(20261225) on day 166. Seed 2 grew for 25 years in the review's soak without an end (about 590 people). If
the backdrop's game ends anyway it plays on, as a player may, so the title never shows a frozen valley.

**D-32. Narrow windows get a smaller interface, not a cut bar.** The top bar needs about 1,480 interface
pixels in a grown village. Rather than redesigning it, the interface is drawn at the largest 5% step that
fits (85% at 1280, 90% at 1366; a chosen 125% or 150% is kept only as far as it fits). The steps keep the
size from changing as figures grow by a digit.

**D-33. Balance and debt are described, not changed.** The soak showed the scripted player winning the
city charter on 2 of 13 valleys in 13 years and starving on 3, and the treasury reaching -882 gold
although wages stop at -200 (a day's wages are paid whole). Changing the balance or the wage rule would
change every determinism figure and the tests' milestones and needs games by people to judge, so the
review corrected the documents and left the numbers as open issues.

