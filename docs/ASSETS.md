# Asset sources and licenses

Every asset added to the game gets a row here. Audio files also get a license file next to them.

| Asset | Source | License |
|---|---|---|
| `game/assets/icons/*`, `game/assets/splash/*` | Original. The cover and the layers of the icon are drawn by `tools/art/build_splash.js` | Same as the project |
| Default interface font (Open Sans) | Included in Godot | SIL Open Font License 1.1 |
| Godot Engine 4.8 | https://godotengine.org | MIT. The notice and those of its parts are in the credits of the game, which read them from the engine |
| `game/assets/textures/atlas.png` | Original signs and murals, drawn by `tools/art/build_atlas.js` | Same as the project |
| Lettering in the atlas (Lobster, Bangers, Chango) | Google Fonts, in `tools/art/fonts/` with their licenses | SIL Open Font License 1.1 |
| `game/assets/fonts/LilitaOne-Regular.ttf` | Google Fonts, license next to the file | SIL Open Font License 1.1 |
| `game/assets/audio/placeholder_*.wav` | PLACEHOLDERS synthesized by `tools/audio/make_placeholders.py` | Same as the project |
| `game/assets/audio/radio/*.ogg` | Original music, written note by note in `tools/audio/make_radio.py`. The songs, the bands and the station are invented | Same as the project |
| The songs of the other six stations | Original music and words, in `tools/audio/make_stations.py` and `tools/audio/lyrics.json`. The bands and stations are invented | Same as the project |
| `radio_banqueta_*`, `radio_azotea_*`, `radio_barda_*`, `radio_estrobo_*`, `radio_comadre_*`, `radio_fuelle_*` in `radio/voice/`, and the voices in those songs | Computer voices: mixtures of [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) voices, so they sound like nobody in particular. The mixtures are in `tools/audio/make_voices.py` | Apache License 2.0 |
| The instruments in that music | Samples of the [FluidR3 GM](https://packages.debian.org/fluid-soundfont-gm) sound font by Frank Wen, played with FluidSynth. The sound font itself is not in the game | MIT, text in `docs/licenses/FluidR3_GM.txt` |
| `game/assets/audio/radio/voice/*.ogg` and the shouts in the songs | A computer voice: [Piper](https://github.com/OHF-Voice/piper1-gpl) with the voice [es_MX-ald-medium](https://huggingface.co/rhasspy/piper-voices/tree/main/es/es_MX/ald/medium). It learned from the [recordings of a Mexican speaker](https://huggingface.co/datasets/rmcpantoja/Ald_Mexican_Spanish_speech_dataset), who gave them to the public domain | Recordings: Unlicense (public domain) |
| `game/assets/audio/voices/*.ogg` | The story, passengers, street shouts the greeting for each colonia at the baile (`saludo_*`) and the greetings after a combo (`dj_*`). Computer voices: [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M), voices `ef_dora` and `em_alex` | Apache License 2.0 |
| Vehicles, people, houses, props and landmarks | Original, modeled in code in `game/scripts/` | Same as the project |
| `game/data/world/neza/*`, `tools/osm/extracts/*` | © OpenStreetMap contributors, downloaded 27 December 2026 and baked by `tools/osm/` | Open Database License 1.0 |
| `game/data/world/neza/colonias.json`, `tools/osm/extracts/denue_colonias.csv.gz` | Our own calculation with addresses from INEGI, DENUE 11/2026. INEGI did not make or approve it. | [Términos de Libre Uso de INEGI](https://www.inegi.org.mx/inegi/terminos.html), credit required |
| `game/data/world/neza/tianguis.json`, `tools/osm/tianguis.json` | Days and streets published by the Ayuntamiento de Nezahualcóyotl (SAIMEX 00389/NEZA/IP/2026), read at [Hoy toca tianguis](https://hoytocatianguis.com) | Public facts |
| `game/data/world/neza/floods.json`, `tools/osm/floods.json` | Zones, streets and depths of the [Atlas de Riesgo de Nezahualcóyotl 2023](https://www.neza.gob.mx/docs/ATLAS%20DE%20RIESGO%202023.pdf), section 5.1.2.3.3. The outlines are our own, on OpenStreetMap streets | Public facts, and Open Database License 1.0 for the outlines |

All names on the signs are invented or parodies of businesses in the map. The emblems, colors and
lettering are our own, and no real logo was copied. Every parody is one line in
`tools/osm/places.json`, so a name is easy to change or take out. If you ever sell the game, ask a
lawyer about the parodies first, because the rules for parody and trademarks differ by country.

Street photos from [KartaView](https://kartaview.org) (CC BY-SA 4.0, drives 515251, 935663 and 959133
from 2017) were looked at to check palms, lamps, signs and vehicles. No photo is in the game or in
this repository. Google Street View was not used, because its terms do not allow making maps or 3D
content from it.

Files that `tools/audio/make_voices.py` needs, all from Hugging Face:
`rhasspy/piper-voices` (`es/es_MX/ald/medium/es_MX-ald-medium.onnx` and its `.json`), and
`onnx-community/Kokoro-82M-v1.0-ONNX` (`onnx/model_quantized.onnx` saved as `kokoro.onnx`, `voices/ef_dora.bin`
and `voices/em_alex.bin`). The hosts and singers also need `em_santa`, `pm_santa`, `am_fenrir`, `am_michael`, `af_bella`, `if_sara`, `pf_dora`
and `bf_emma` from the same `voices/` folder.

## Sounds to record

The sound effects in the game today are placeholders, and the voices are computer voices. A phone recording in a quiet moment is enough to start.

| Sound | What to record | Replaces |
|---|---|---|
| Combi engine | 20 s idling, 20 s at steady medium revs and 20 s at high revs, parked, from outside near the back | `placeholder_engine_*_loop.wav` |
| Gear lever, bad start | The lever going into gear, and the engine almost dying | `placeholder_gear.wav`, `placeholder_starve.wav` |
| Smashing | An old crate and a bucket thrown on the floor | `placeholder_smash.wav`, `placeholder_bang.wav` |
| Horn | 3 short taps and 1 long press | `placeholder_horn.wav` |
| Tire skid | Optional. Never record this on an open street. | `placeholder_skid_loop.wav` |
| Bump | A hand hitting a car door or a sheet of metal, 5 times | `placeholder_thump.wav` |

| City hum | 1 minute at a calm corner, with traffic far away | `placeholder_city_loop.wav` |
| Rain | 1 minute from a window, and 1 minute under a tin roof | `placeholder_rain_loop.wav` |
| Thunder | One, from inside the house | `placeholder_thunder.wav` |
| Water | A bucket thrown on the street, and wheels rolling slowly through a puddle | `placeholder_splash.wav`, `placeholder_wade_loop.wav` |
| Birds | 1 minute early in the morning under the trees of a camellón | `placeholder_birds_loop.wav` |
| Dogs | A few barks from a roof, from across the street | `placeholder_dog.wav` |
| Camotes | The steam whistle of the cart. Ask the seller first. | `placeholder_camotes.wav` |
| Ice cream cart | Its bells, 5 seconds. Ask the seller first. | `placeholder_paletas.wav` |
| Plane | One that passes over the north of Neza, 30 seconds, from a quiet roof | `placeholder_plane_loop.wav` |
| Gas truck | The call of the seller. Ask first. | `voices/story_gas_shout_m.ogg` |
| Church bell | A few strokes, from outside | `placeholder_church.wav` |
| Radio host | Best of all: a person from Neza who agrees to it reads the `RADIO_POLVAREDA_...` lines of `strings.csv`, one file per line. The other six stations need a person each, too | `radio/voice/*.ogg` |
| Story | Best with a different person for each character. Read the `STORY_...` lines of `strings.csv`, one file per line. Who says what is in `game/data/story/` | `voices/story_*.ogg` |
| Saludos | One person with a sonidero voice reads the `DJ_...` lines, one file per line | `voices/dj_*.ogg` |
| Passengers | Short shouts such as "¡Aguas!" or "¡Bajan!", by people who agree to it | `voices/*.ogg` |
| Cash, sliding door, tick | Coins on a dashboard, a real combi door that opens and slams | `placeholder_cash.wav`, `placeholder_door.wav`, `placeholder_tick.wav` |

Do not record music, radio or voices of people who have not agreed to it.
