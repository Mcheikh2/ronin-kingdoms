# Third-party notices

Ronin: Kingdoms bundles the works below. Each keeps its own licence; the full licence texts are in the
files named. Everything else in this repository is original: code under MIT ([LICENSE](LICENSE)),
artwork and sound under CC BY 4.0 ([ASSETS_LICENSE.md](ASSETS_LICENSE.md), listed in
[assets/ATTRIBUTION.md](assets/ATTRIBUTION.md)).

## Runtime (not bundled)

| Work | Version | Licence | Notes |
|---|---|---|---|
| Godot Engine | 4.5.1-stable, standard build | MIT (Copyright (c) 2014-present Godot Engine contributors; (c) 2007-2014 Juan Linietsky, Ariel Manzur) | Needed to run the project; not included in this repository or in the source archive. https://godotengine.org/license |

## Vendored code (`addons/`)

| Work | Folder | Source | Licence |
|---|---|---|---|
| Ronin WorldKit | `addons/ronin_worldkit/` | RONIN Labs, `godot-addons/ronin-worldkit`, copied at commit `904b17c29ad57f73f8889af94e68c55a1c64b337`. On 2026-12-25 the folder was compared with upstream commit `61dfa0b` and found identical: the addon code had not changed upstream since. | MIT, Copyright (c) 2026 RONIN Labs; `addons/ronin_worldkit/LICENSE` |
| Ronin Sim | `addons/ronin_sim/` | RONIN Labs, `godot-addons/ronin-sim`, copied at commit `fcf609918b3274d4b13e34d5a46e8ac7baf0325b`. On 2026-12-25 the folder was compared with upstream commit `2321624` and found identical: the addon code had not changed upstream since. | MIT, Copyright (c) 2026 RONIN Labs and the Ronin Sim contributors; `addons/ronin_sim/LICENSE.md` |
| RoninCapture | `addons/ronin_capture/ronin_capture.gd` | RONIN Labs studio tooling (`tools/godot/ronin_capture.gd`), copied unchanged. Active only with `--ronin-shots=DIR`. | The file has no licence header of its own; RONIN Labs, which wrote it, distributes it here under this project's MIT licence ([LICENSE](LICENSE)) |

No changes were made to the vendored addon files. Problems met while using them are written up in
[docs/UPSTREAM-FEEDBACK.md](docs/UPSTREAM-FEEDBACK.md).

## Fonts (`assets/fonts/`)

All three families are under the SIL Open Font License, Version 1.1 (https://openfontlicense.org). The
licence text with each family's copyright line is in the `OFL-*.txt` file beside the font. The fonts were
downloaded from the google/fonts repository on GitHub and are bundled unmodified.

| Font | Files | Copyright | Source | Licence file |
|---|---|---|---|---|
| IM Fell English SC | `IMFeENsc28P.ttf` | Copyright (c) 2010, Igino Marini | google/fonts, `ofl/imfellenglishsc` | `OFL-IMFellEnglishSC.txt` |
| Alegreya (variable weight) | `Alegreya[wght].ttf` | Copyright 2011 The Alegreya Project Authors (https://github.com/huertatipografica/Alegreya) | google/fonts, `ofl/alegreya` | `OFL-Alegreya.txt` |
| Alegreya Sans | `AlegreyaSans-Regular.ttf`, `AlegreyaSans-Medium.ttf`, `AlegreyaSans-Bold.ttf` | Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) | google/fonts, `ofl/alegreyasans` | `OFL-AlegreyaSans.txt` |

## Tools used to build, not bundled

| Tool | Use | Licence |
|---|---|---|
| Godot Engine 4.5.1 (console build) | Running, importing, testing, capturing | MIT |
| Git | Version control | GPL-2.0 |
| Node.js | Small text-editing scripts during development (not part of the game) | MIT |

## Images, sounds and models

None from third parties. There are no downloaded images, sounds, music or models: the game draws all of
its pictures and synthesises all of its sound in code.
