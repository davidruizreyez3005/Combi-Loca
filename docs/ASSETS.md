# Asset sources and licenses

Every asset added to the game gets a row here. Audio files also get a license file next to them.

| Asset | Source | License |
|---|---|---|
| `game/assets/icons/*` | Original, made for this project | Same as the project |
| Default interface font (Open Sans) | Included in Godot | SIL Open Font License 1.1 |
| Godot Engine 4.8 | https://godotengine.org | MIT. The notice must appear in the game credits before a public release. |

| `game/assets/textures/atlas.png` | Original signs and murals, drawn by `tools/art/build_atlas.js` | Same as the project |
| Lettering in the atlas (Lobster, Bangers, Chango) | Google Fonts, in `tools/art/fonts/` with their licenses | SIL Open Font License 1.1 |
| `game/assets/fonts/LilitaOne-Regular.ttf` | Google Fonts, license next to the file | SIL Open Font License 1.1 |
| `game/assets/audio/placeholder_*.wav` | PLACEHOLDERS synthesized by `tools/audio/make_placeholders.py` | Same as the project |
| Vehicles, people, houses, props and landmarks | Original, modeled in code in `game/scripts/` | Same as the project |
| `game/data/world/neza/*`, `tools/osm/extracts/*` | © OpenStreetMap contributors, downloaded 27 December 2026 and baked by `tools/osm/` | Open Database License 1.0 |

All names on the signs are invented or parodies of businesses in the map. The emblems, colors and
lettering are our own, and no real logo was copied. Every parody is one line in
`tools/osm/places.json`, so a name is easy to change or take out. If you ever sell the game, ask a
lawyer about the parodies first, because the rules for parody and trademarks differ by country.

Street photos from [KartaView](https://kartaview.org) (CC BY-SA 4.0, drives 515251, 935663 and 959133
from 2017) were looked at to check palms, lamps, signs and vehicles. No photo is in the game or in
this repository. Google Street View was not used, because its terms do not allow making maps or 3D
content from it.

## Sounds to record

The sounds in the game today are placeholders. A phone recording in a quiet moment is enough to start.

| Sound | What to record | Replaces |
|---|---|---|
| Combi engine | 20 s idling, 20 s at steady medium revs, from outside near the back | `placeholder_engine_loop.wav` |
| Horn | 3 short taps and 1 long press | `placeholder_horn.wav` |
| Tire skid | Optional. Never record this on an open street. | `placeholder_skid_loop.wav` |
| Bump | A hand hitting a car door or a sheet of metal, 5 times | `placeholder_thump.wav` |

Do not record music, radio or voices of people who have not agreed to it.
