# Upstream feedback

Friction met while using the two vendored RONIN libraries in this game. Each item says what happened, what
this game does about it, and what could change upstream. Neither library was modified here: the copies in
`addons/` are byte-identical to the commits named in THIRD_PARTY_NOTICES.md.

## Ronin WorldKit (commit 904b17c29ad57f73f8889af94e68c55a1c64b337)

1. **Rainfall is calibrated for kilometre-sized cells.** A valley of 128 x 88 cells at 0.1 km per cell
   (`map_width_km = 12.8`) received 3,000 to 4,800 mm of rain a year, which made every slope a river and
   every flat a marsh. The game sets `rainfall_scale = 0.22` (`scripts/sim/valley_gen.gd`).
   *Suggestion:* scale orographic and base rainfall by cell size, or document the expected range of
   `map_width_km` next to `rainfall_scale`.

2. **The river mask is an absolute discharge threshold.** `river_threshold_m3s` marks every cell above a
   fixed flow, so small maps get either no river or a braid of rivulets. The game keeps WorldKit's
   discharge and marks a cell as river when it carries at least 16% of the map's largest discharge (plus
   lakes and the ocean). *Suggestion:* an optional relative threshold (share of the maximum discharge) in
   `WorldKitParams`.

3. **Your own heightmap, stopped after the resources stage, worked as documented.**
   `generate_from_elevation` with `stop_after = &"resources"` gives erosion, climate, drainage, biomes,
   fertility, timber and stone without settlements or roads, which is what a city builder needs. A whole
   valley of 128 x 88 cells takes well under a second. Nothing to change; a worked example of this use in
   the README would still help.

4. **Several switches for an empty map.** The game sets `settlement_count`, `city_count` and
   `town_count` to 0 and `roads_enabled` to false to get a valley without settlements; the parameters do
   not say which of these are needed. *Suggestion:* one switch, or `settlement_count = 0` implying the others.

5. **No seasons.** Climate is a yearly mean. The game derives its own seasons, weather chain, snow,
   droughts and floods (`scripts/sim/weather.gd`). *Suggestion (larger):* monthly temperature and rainfall
   curves from latitude, which games with seasons could share.

6. **Clay is not a resource layer.** The game derives clay from the distance to water and noise patches.
   *Suggestion:* an optional clay or soil-texture layer beside stone and timber.

## Ronin Sim (commit fcf609918b3274d4b13e34d5a46e8ac7baf0325b)

1. **`RoninBench.stats()` names its keys `*_usec` whatever the unit of the samples.** The game pushes
   frame times in milliseconds and reads `mean_usec` as milliseconds (`scripts/game/capture_tour.gd`).
   *Suggestion:* neutral key names (`mean`, `median`, `max`) or a unit argument.

2. **`RoninClock` fitted without change.** Whole days per frame with a per-frame step cap and budget kept
   the simulation independent of the frame rate; nothing to report.

3. **`RoninSnapshot` and `RoninSnapshotWriter` fitted well.** Typed sections, a schema number and a
   checksum made the save loader's refusals precise (truncated, damaged, foreign, newer, wrong-typed).
   One wish: a public way to copy a section unchanged from a snapshot into a writer; the tests call the
   writer's internal `_section()` to rebuild altered saves (`tests/test_save.gd`).

4. **`RoninRng` streams.** One stream per concern (population, social events, weather, politics, trade)
   derived from the seed with a salt kept the history stable when a new random draw was added to one
   system. Nothing to report.
