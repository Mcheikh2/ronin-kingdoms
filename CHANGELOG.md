# Changelog

All notable changes to Ronin: Kingdoms. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

Nothing yet.

## [0.1.1] - 2026-12-25

Fixes from the independent review of 2026-12-25 (VERIFICATION.md). Saves of 0.1.0 load unchanged (the
save format did not change); the example's state hash differs because a save records the game's version.

### Security

* `user://settings.cfg` is now checked line by line before Godot parses it: only blank lines, `;`
  comments, `[section]` headers and `key = value` with a number, `true`/`false`, a plain string or a
  `Vector2i` pass. The earlier word check missed `Object (`, a tab or a comment before the bracket, and
  `Resource ("path")`, with which a planted settings file loaded a script and ran its static initialiser
  at start-up.

### Fixed

* The valley floor shows the season, snow and flood of the day reached at once after a jump of more
  than three days (days stepped at once by the screenshot tour or the debug key); before, it eased for
  seconds from an old season, and the tour's winter and late-summer pictures showed autumn trees. The
  twelve tour pictures were captured again.
* The title's backdrop valley no longer stops: seed 20261225 starved on day 166 under the scripted
  player, a few seconds after the title appeared, and the backdrop then stood still. It is now seed 2,
  and the backdrop plays on past any end of its game.
* In windows narrower than the top bar (1280 and 1366 wide at interface size 100%, or 1600 wide at 125%
  and more) the interface is drawn smaller so the whole bar, with the ledger and menu buttons, stays on
  the screen; before, those buttons were off the right edge.
* README: the data folder is `Ronin- Kingdoms` (Godot replaces the colon); the debt the treasury can
  reach and the balance against the scripted player are described as measured; ARCHITECTURE: at most
  three days a frame.

### Added

* Tests: hiring takes the nearest job seekers along the roads; revolt and an empty valley end the game;
  the top bar fits the smaller windows; the settings check refuses the spaced and commented forms; the
  ground shows the right season after days stepped at once; the title's valley plays on past an end
  (59 tests).
* `tests/review/`: the review's probes (a 13-valley soak of the scripted player, a save fuzzer and the
  review screenshots).

## [0.1.0] - 2026-12-25

First release: a playable slice, run from source with Godot 4.5.1.

### Added

* Valleys generated from a seed (a number or words) with Ronin WorldKit: ridges, a river and a lake,
  forests, fertile soil, stone and clay, an old road to the village green.
* Individual inhabitants and households in packed arrays: ages, families, births, deaths, marriages,
  widowed elders moving in with their children, families arriving and leaving by contentment.
* Houses that rise from hut to cottage, townhouse and burgher house as their families' needs are met.
* Roads with bridges, hiring by distance along the roads, walkers on their real paths.
* Production chains: fields, mill and bakery; fishers; woodcutters (with replanting), sawmill and
  quarry; clay pit and kiln; brewery. Granaries and storehouses with a storage reach. Stock limits.
* Money: wages, the hearth tax, market dues, a market where households buy at prices set by supply and
  demand, three neighbouring towns with caravans and standing trade orders.
* Seasons and weather: a 120-day year, snow, spring floods, summer droughts, harsh winters.
* A council of four factions with twelve seats, sixteen kinds of petitions and events, policies on tax,
  wages and relief, unrest.
* Town and city charters; victory with the city charter (play on afterwards); defeat by famine, revolt
  or abandonment.
* The embroidered-tapestry look: a ground shader, buildings and walkers baked into an atlas, stitched
  interface, charts and glyphs drawn in code; three OFL fonts.
* Music and sound effects synthesised at start-up.
* Title screen over a living valley, pause menu, settings in `user://settings.cfg`, three save slots and
  an autosave with atomic writes and backups, first-game notes, production-chain and soil views, four
  ledgers (market, council, charters, chronicle).
* 55 headless tests, a tick benchmark at 500, 2,000 and 5,000 inhabitants, a capture tour with frame
  timings, a headless example.
