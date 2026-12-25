# Changelog

All notable changes to Ronin: Kingdoms. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

Nothing yet.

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
