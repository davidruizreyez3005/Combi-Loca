# Design summary

## The game

You drive to save your family's taxi concession in Ciudad Nezahualcóyotl. Pick up a passenger,
beat the clock, drive with style, get paid, improve your ride, and open new colonias.

| System | How it works |
|---|---|
| Fare loop | Pickup, timer, dropoff. Tricks build a combo that multiplies the tip and gives seconds back. Passengers have dares. |
| Gearbox | Shifts by itself with a pause, a clunk and a kick. It coughs at careless starts and rewards a good launch. |
| Chaos | Plank ramps on wide avenues, things to smash at the curb, and cars that tumble away. Nobody is ever hurt. |
| El Sonido | The combo fills a boost meter through your sound system. A big combo triggers a *saludo* to your passenger and crew. |
| Respeto | One reputation value per colonia. It changes fares, discounts, the charge of El Sonido, the shortcuts and which vehicles you can buy. Some missions need stars. |
| Anger | A second value per colonia. Wrecked stalls and barriers raise it, good trips lower it. From 5 on prices rise, from 10 on doors close. Missions do not count. |
| Workshop | Five parts with three levels. Two belong to a vehicle, three to El Sonido. The speakers grow on the roof. |
| Shortcuts | 85 real private streets and walkways with a barrier that friends of the colonia may pass. |
| Missions | Seven in act 1: take someone, keep a cake whole, chase the gas truck, keep the party alive, win passengers from a rival, collect the family, run for papers. Seven in act 2: collect parts, paint signs faster than they turn gray, shake off tow trucks, collect a band, race El Veloz, bring the neighbors to work, and all of it at once. Seven in act 3: build the stage, announce the baile with a loudspeaker, save the generator, carry pozole, push sleeping trucks away, fetch the flags of your colonias, and play the baile. |
| Living city | Tianguis close real streets on set days, rain floods 14 real zones, topes and potholes reward knowing the route. |
| Vehicles | Bicitaxi, mototaxi, old compact taxi, combi, microbús. Each is a data file with its own handling. |

## Story

1. **La concesión** (in the game). Doña Cuca's permit is about to be lost, and a company called Movibién wants the street. The story starts on a borrowed bicitaxi, but your combi is free to use from the first minute.
2. **La banda** (in the game). You build a crew: a mechanic, a sign painter, a rock host and the sonidero. Movibién pushes back with gray paint and tow trucks, and El Veloz changes sides.
3. **El baile** (in the game). Every colonia you helped takes part in the biggest baile in Neza, with your sound system on stage.

## Technical approach

- **World:** a Python tool turns OpenStreetMap data into 250 m chunks in local meters. The baked files are committed.
  The game loads chunks around the player on a background thread. The city is 62.7 km², in 1,362 chunks with a strip of scenery around it
  and two real streets outside: one leads to the Cabeza de Juárez, and 1 km of Periférico joins the north and the south.
- **Walls:** the map says if a building is a school, a shop, a factory, a church or homes, and `wall_kit.gd` draws a facade for each kind.
- **Start:** Android shows its own short screen with our icon, then Godot shows the cover, then the loading screen shows the same cover with a progress bar.
- **Sound:** `city_sound.gd` plays far traffic, birds where there are trees, carts and speaker walls where they stand, and the bells of the Cathedral.
- **Drawing:** Compatibility renderer (OpenGL ES 3). The Mobile renderer (Vulkan) showed a black screen on the
  test phone, a Samsung Galaxy A03s (SM-A037M, PowerVR GE8320, Android 13), and Compatibility worked at 60 FPS. One shared texture atlas per district style,
  MultiMesh for repeated props, simple blocks for far buildings.
- **Light:** the toon shader computes the sun itself, and shadows are flat shapes on the ground. This avoids
  light and shadow passes, which are slow on entry-level phones.
- **Precision:** the city is about 10 km across, so the baker stores positions relative to each chunk.
- **People:** the map says where people stand. A pool of 7 to 16 figures moves to the closest places.
  They have no collision and jump away from the vehicle, so nobody can be hit.
- **Driving:** custom arcade physics with ray-cast wheels, not a full simulation.
- **Street network:** `graph.py` turns the mapped streets into crossings and pieces of street, with one-way streets,
  lanes and traffic lights. Traffic, the arrow, the distances and the passengers all use it.
- **Traffic:** 7, 11 or 16 cars around the player, by graphics quality. They follow lanes, lights and each other without
  a physics body, so they are cheap. On a PC all of them take 0.1 ms per frame. In streets with one lane for both directions
  they make room for each other, they steer around cones or knock them over, and they back up when nobody can move.
  Two that stand nose to nose in a narrow street ease over to the right and creep past each other.
- **Dancing:** `stations.json` has the tempo of each song. Your vehicle and the traffic near you bounce to the beat of the radio.
- **Voices:** every character has a voice of their own, invented from a description in `tools/audio/cast.json`.
  The engine takes the accent from its example. An accent classifier ([CommonAccent](https://huggingface.co/Jzuluaga/accent-id-commonaccent_xlsr-es-spanish))
  heard the Caribbean or Argentina in most of the invented samples, so most characters follow a Mexican accent guide
  (`tools/audio/guides`) and only take the sound of their voice from their own sample. On the same lines, before and after, its
  score for Mexico rose clearly for ten characters. The seven who did not need the guide, or got worse with it, speak without it.
  An ear from Neza decides more than this number.
- **Streaming:** chunks up to 320 m away are loaded. A slow phone puts more pieces into each frame, so even at 158 km/h and 20 FPS
  the streets are ready 200 m ahead or more. A test checks this in the heaviest part of the city.
- **Colonias:** OpenStreetMap has no borders for them. `colonias.py` lets the 11 closest addresses of INEGI's business directory
  vote on each square of 25 m. The result covers 83 % of the municipality.
- **Tianguis:** `tianguis.py` matches the published list with the streets. `tianguis.gd` builds only the stalls near the player,
  with details up to 33 m, and closes their streets for the routes of the traffic. On a PC this takes 0.02 ms per frame.
- **Rain:** `floods.py` finds the four streets around each flood zone of the city's risk atlas and checks the area.
  `rain.gd` draws one flat water surface per zone, only when it is near, and tells the street network which streets are deep, so
  traffic and the arrow would rather go around. Clouds and wet streets are only colors of the shared materials.
- **Vehicles:** one JSON file each, with 60 or so numbers. The same physics body changes its shape, weight, wheels, sound and camera.
- **Camera:** from 30 km/h on it climbs, and from 80 km/h it looks over the speakers, so the road ahead is always visible.
- **Resolution:** when the game is slow it tries fewer 3D pixels twice, and keeps them only if the phone really gets faster.
- **Minimap:** the streets within 640 m become one mesh in a worker thread, made again every 140 m. The view is
  80 to 430 m, from the meters to the next turn of the route. Without a route it follows the street straight on.
- **Main menu:** no scene of its own. It opens over the loaded city with a camera that circles the vehicle, while
  the fares, the story and the clock are switched off (`_players` in `main.gd`), so a ride in progress waits.
- **Map screen:** all the streets of `roads.bin` as four meshes, and outlines from `overview.json`.
- **Phone test:** `phone_test.gd` drives through the heaviest places, found with `tools/build/map_audit.gd`, and shows a table.
- **Clock:** the time comes from the legal driving distance, so a shortcut always saves time. A test driver with the
  same controls as you has to deliver a passenger in every build.
- **Passengers** talk in Spanish. In English there are subtitles below.
- **Missions:** `story_game.gd` plays lists of steps from one data file for each act. There are nine kinds of steps: go, gather, race, catch, tricks, paint, announce, shove and dance.
  A step can also have a mood to keep up, a load that breaks, a racer, tow trucks or a caravan of friends.
  The clock comes from the driving distance, like for passengers. The rival and the gas truck are cars of the normal traffic with a route of their own.
  In every build a test driver with the controls of a player has to finish all 21 missions, and to lose some.
- **The baile:** `baile.gd` closes one street and builds the stage, the crowd and the lights there. Routes go around the stage.
  The crowd is one draw call for each kind of person. Night only changes the light colors of the shared materials and lights some windows, so it costs almost nothing.
  The notes follow the position of the song, not the frames, and the game learns how late the sound of a phone is.
- **Shortcuts:** `shortcuts.py` looks for private streets and walkways that join two public streets, save 110 m or more and have
  no wall, pole or house in the way. `shortcuts.gd` puts barriers at the closest ones and tells the arrow when one is worth it.
- **Planes:** `planes.gd` flies one plane at a time along the landing line of the airport. The camera sees only 320 m, so a far plane is
  drawn closer and smaller, which looks the same. They are 2.2 times too large, or a phone would hardly show them.
- **Radio:** `radio.gd` plays seven stations from `game/data/radio/stations.json`. The songs are played by code from notes, so nothing is borrowed.
- **Data files:** vehicles, fares, missions and text live in `game/data/`, so tuning does not need code changes.

## Folders

```
.github/workflows/   APK builds on GitHub
colab/               the same debug build for Google Colab
docs/                design, licenses, release steps, facts to verify
game/                the Godot project
  assets/            models, textures, icons, audio
  data/              text, tuning values, missions, baked map chunks
  scenes/            Godot scenes
  scripts/           GDScript
  tests/             headless tests, not included in the APK
tools/build/         install tools, run tests, export; used by GitHub, Colab and you
tools/osm/           map download and baking tool
```

## Risks

| Risk | Plan |
|---|---|
| The test phone is entry-level, below the mid-range target. It ran 0.7.0 at 46 FPS near the Coyote; the rest of the city is not measured yet. | Tight budgets for triangles, draw calls and shadows. The whole map now loads in pieces, with the same amount of detail on screen as before. The phone test in the pause menu measures the heaviest places. |
| APK size grows with the baked map. The empty APK is 27 MB. | Compact binary chunks: the whole city takes about 24 MB. |
| Public map servers can be overloaded. Overpass returned errors on 27 December 2026. | Several servers, small requests, a local cache, and committed baked data. |
| OpenStreetMap may lack building footprints, heights or street names. | Fill with procedural houses, never with invented streets. List every gap in `VERIFY.md`. |
| The Coyote sculpture is a modern work and its artist's rights may cover a 3D copy. The same can apply to murals and modern buildings. | Get permission or legal advice before a public release. Build it for private testing meanwhile. |
| Real shops and company names appear in map data. | The baker swaps every chain for a parody and never shows the name of a small business. The table is `tools/osm/places.json`. |
| ODbL requires credit and sharing of the derived map database. | Show the credit in the game, and publish the baked data and tool in this repository. |
| Slang or details can feel wrong to people from Neza. | All text is in one file for you to correct. You approve new landmarks. |
| Android rules for apps installed outside Google Play are changing. | Check Google's developer verification rules before sharing the APK widely. |
| Godot 4.8 is new. | The version and checksums are pinned. Fallback is 4.7.2. |
