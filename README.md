# NEZA: Puro Barrio

An arcade driving game set in the real streets of Ciudad Nezahualcóyotl.
Built with Godot 4.8 for Android phones (arm64, Android 7 or newer).

**Now:** pick up passengers, beat the clock and earn tips with style, in the traffic of the whole
municipality, with seven radio stations of our own. The combi and the cars around it bounce to the beat. Play the whole story: 21 missions in three acts. Drive five vehicles
on every mapped street of Neza, earn the respeto of 60 real colonias, cross 60 real tianguis on their real day,
and collect the postcards of 32 landmarks. Spend what you earn in the workshop, and win the shortcuts of the neighbors. Now and then it rains, and the streets that flood in real life flood here. The settings also have the practice block and a viewer with every model. About 600 real businesses and public places
stand where the map has them, with parody names such as Banco Maya, Xoox and Pemás.

## Controls

| Action | Touch | Gamepad | Keyboard |
|---|---|---|---|
| Steer | Slide your left thumb anywhere on the left side | Left stick or D-pad | A, D or arrows |
| Gas | PÍSALE | Right trigger | W or up |
| Brake, then reverse | FRENO | Left trigger | S or down |
| Drift | DERRAPE while turning | A or right bumper | Space |
| El Sonido (turbo) | SONIDO, when its ring is yellow | B or left bumper | Shift or E |
| Rev the engine and launch | FRENO and PÍSALE together, then let go of FRENO | Both triggers, then let go of the left one | S and W, then let go of S |
| Horn | PITO | X or left stick click | H |
| Next radio station, or off | RADIO | D-pad up | T |
| Map of Neza | MAPA | Back / Select | M |
| Pause | II or the Back button | Start | Esc |

The game starts with a main menu. The round minimap in the upper left corner turns with you: it comes closer before
a turn, shows more of the city on a long straight street, and tells the meters to the next turn. Pink is your
route, yellow dots are passengers, and the turquoise dot is where the story goes on.

A thumb between PÍSALE and DERRAPE presses both. **Ajustes** (main menu or pause) can change the steering
to arrows or tilt, turn off the vibration, and lower the graphics if the game is slow.
New drivers get a few tips on the way, each one only once.

## How to earn money

1. Follow the arrow to someone who waves, and stop in the ring next to them.
2. Drive to their destination before the clock ends, and stop in the ring there.
3. Near misses, drifts, jumps, shortcuts, flying cars and smashed buckets fill the tip. Each trick in a row
   multiplies it, up to 8 times. When the combo ends you also win seconds on the clock.
   Hitting a wall hard loses the tip that is not banked yet. Hitting a car does not.
4. Many passengers have an *antojo*, a dare such as flying off a ramp. It pays double and gives 5 seconds.
5. Tricks charge El Sonido. It makes you much faster, and cars fly farther when you hit them.
6. Trips in a row pay more, get longer and give less time.

Prices, times and points are numbers in [game/data/fares/fares.json](game/data/fares/fares.json), and the
cars are in [game/data/traffic/traffic.json](game/data/traffic/traffic.json).

The plank ramps on the wide avenues are listed by one rule in
[game/data/traffic/ramps.json](game/data/traffic/ramps.json). They are part of the game, not of the real map.

## Story

Act 1, *La concesión*: Doña Cuca's route is about to lose its permit. You are Chispa, and the barrio needs favors.

Act 2, *La banda*: you put a crew together (a mechanic, a sign painter, a rock host), and Movibién pushes back with
gray paint, tow trucks and El Veloz.

Act 3, *El baile*: plank by plank and bulb by bulb, the barrio builds the biggest baile in Neza on Calle Monumento a la
Revolución. What you bring stays on the street from one mission to the next, and the colonias where you have the most
respeto send their flags. At the end your vehicle is on the stage, and you play the cumbia: three lanes, three buttons
(**PITO**, **SONIDO**, **DERRAPE**). The whole left, middle and right of the screen work as buttons. On a keyboard or a
gamepad they are the same buttons as in the street.

- The next person of the story waits in a pink ring. The map marks the place with a star. Stop there to start.
- **Historia** in the pause menu shows all the chapters, what each one still needs, and a button to go straight there.
  Missions you finished can be played again for part of the pay.
- Every mission brings its own vehicle. Some need stars of respeto or money first, so carry passengers in between.
- If it goes wrong, try again right away or later. You never lose anything.
- **Only in test builds:** *Probar ahora* starts a mission that is not open yet, to look at it. Nothing is saved, and you
  get no money, respeto or stars for it. A release build does not have this button.

The missions are in [game/data/story](game/data/story), one file for each act: people, places, vehicles, pay and `slack`,
which is how much time there is. The lines are the `STORY_...` rows of the text file. The notes of the dance are in
[baile.json](game/data/story/baile.json), one short text for each bar of the song.

## Radio

The RADIO button goes to the next station and then to silence. Your station is saved. All songs, bands and hosts are invented.

| Station | Host | Music |
|---|---|---|
| La Polvareda 57 | El Compa Bafles | Cumbia for sound systems |
| Banqueta 88 | El Greñas | Rock urbano: blues guitars, harmonica, street stories |
| Azotea Libre 101 | La Chinche | Punk, ska and surf, also with flutes and drums from before the guitars |
| La Barda 104 | MC Tope | Rap |
| Estrobo 92 | La Reina Láser | High energy of the mobile discos |
| Radio Comadre 1210 | Doña Chayo | Boleros and waltzes for the kitchen |
| La del Fuelle 97 | Don Chuy Botines | Norteño: a corrido about how the water came to Neza, a redova and a cumbia |

The stations and their songs are in [game/data/radio/stations.json](game/data/radio/stations.json).

## Respeto, garage, tianguis and postcards

- **Respeto:** every colonia has four stars. Trips, dares, speed and good combos earn points where you pick up and
  where you deliver. Late passengers and wrecked stalls cost points, but a star is never lost. Stars pay 8 % more
  per ride each, 5 % off in the workshop, charge El Sonido faster, and all the stars together open vehicles.
- **Angry neighbors:** wrecked stalls and broken barriers make a colonia angry. First its prices rise and its fares fall, then it
  closes its workshop and its shortcuts to you. Its name turns pink. Passengers you bring home in time calm it down.
  The numbers are in [game/data/respeto/respeto.json](game/data/respeto/respeto.json).
- **Garaje** (pause menu): bicitaxi, mototaxi, taxi, combi and microbús. **Probar gratis** lends you any of them for 2 minutes.
- **Taller** (in the garage): an engine and tires for each vehicle, and speakers, amplifier and mixer for El Sonido, which go along to
  every vehicle. Three levels each. The prices are in [game/data/respeto/workshop.json](game/data/respeto/workshop.json).
- **Shortcuts:** 85 real private streets and walkways have a barrier. With two stars in the colonia it goes up, and the arrow uses
  them. You can also break the barrier, but it costs respeto. The list: [docs/shortcuts.md](docs/shortcuts.md).
- **Saludos:** after a good combo El Rolas greets your passenger or the crew, and that charges El Sonido.
- **Tianguis:** they start on the day your phone says. **Hoy es** in **Ajustes** changes the day. The traffic goes
  around, and you can drive through the middle. The list and what is missing: [docs/tianguis.md](docs/tianguis.md).
- **Postales** (pause menu, **Lugares y postales**): drive to a landmark to earn its postcard and a true fact. Jumping there does not count.

## Rain and floods

Every few minutes it can rain for two or three minutes. The streets get slippery, people open their umbrellas, and
14 real zones fill with 20 to 50 cm of water, as in the city's own risk atlas. **Lluvia** in **Ajustes**
chooses between now and then, always and never. The story missions are always dry.

- Passengers pay 25 % more in the rain, and the clock is a little kinder.
- Water slows you down: the microbús least, the bicitaxi, mototaxi and taxi most. The map shows the flooded streets in blue.
  If a flood appears on your route, the arrow finds a way around and you get the time for it.
- Going fast through the water makes a splash, which is style. Next to people it costs respeto.

The weather is in [game/data/weather/rain.json](game/data/weather/rain.json), and how well a vehicle crosses water is
`wade` in its own file. The zones and what is not sure about them: [docs/floods.md](docs/floods.md).

## The gearbox

The combi shifts by itself, but it feels like an old manual one. Flooring it from a stop makes the engine
cough. Holding brake and gas revs it: let go of the brake while the lights are yellow for a perfect launch.

## How to drift

Hold DERRAPE and turn a little. While you hold it, the wheel sets the angle: steer in for
a deep slide, center for a steady one, steer out to open the line. Hold the wheel hard the
other way to swing into the opposite drift. Let go to grip again.

## Tune the driving

Price, pay, speed, gears (`gears`, `shift_...`, `stall_time`), turbo (`boost_...`), grip, drift (`drift_...`) and bounce of each vehicle
are numbers in its own file in [game/data/vehicles](game/data/vehicles).

## Put the game on your phone

### Option A: GitHub Actions

1. Sign in to GitHub in your phone's browser and open this repository.
2. Open **Actions**, then the newest **Android** run with a green check.
3. Scroll to **Artifacts** and tap **neza-prueba-apk**. You get a ZIP file. (**neza-debug-apk** is the same
   game with a slower engine that helps to find errors.)
4. Open the ZIP in your Files app and tap `neza-prueba.apk`.
5. If Android asks, allow your browser or Files app to install unknown apps.
6. Tap **Install**, then **Open**.

If you cannot see the artifact, turn on "Desktop site" in the browser menu.

### Option B: Google Colab

1. Open the [build notebook](https://colab.research.google.com/github/davidruizreyez3005/Combi-Loca/blob/claude/relaxed-goodall-ymf9qk/colab/build_debug_apk.ipynb).
2. Choose **Runtime > Run all** and wait for the last cell.
3. Your browser downloads `neza-debug.apk`. Install it as in steps 5 and 6 above.

### "App not installed" or "package conflicts"

Builds from different places are signed with different test keys, and Android refuses to
mix them. Uninstall the old version and install the new one. This deletes your saved game.
To avoid it for GitHub builds, save the test key once, as in [docs/RELEASE.md](docs/RELEASE.md).

## Correct the slang

All game text is in [game/data/i18n/strings.csv](game/data/i18n/strings.csv).
Edit the `es` column. `STORY_...` is the story, `LINE_...` is what passengers say `RADIO_...` are the radio hosts and `DJ_...` are the greetings of El Rolas. To add a line,
continue the numbers, for example `LINE_HELLO_9`.
The story, the radio and the reactions are also spoken. After a correction, tell the developer to record that line again. Lines with `%s` get the name of the destination. Put a sentence in "double quotes" if it has a comma,
and leave codes such as `%d` as they are.

## Build on a Linux computer

```bash
tools/build/setup_toolchain.sh all   # downloads everything into .toolchain/
tools/build/run_tests.sh
tools/build/export_android.sh debug  # writes build/neza-debug.apk
```

Tool versions are pinned in one file: [tools/build/versions.env](tools/build/versions.env).

## Rebuild the map

The baked map is in the repository, so you only need this to change it.

```bash
pip install -r tools/osm/requirements.txt
python3 tools/osm/fetch.py --relation 5606086 --out tools/osm/extracts/neza.osm.gz   # new download, optional
python3 tools/osm/bake.py --extract tools/osm/extracts/neza.osm.gz --relation 5606086 \
    --lat 19.400065 --lon -99.028793 --out game/data/world/neza --report docs/map_report.md
python3 tools/osm/graph.py   # the street network for traffic and passengers, always after baking
python3 tools/osm/tianguis.py   # the street markets, always after graph.py
python3 tools/osm/colonias.py   # the colonias, only when their data changes
python3 tools/osm/floods.py   # the flood zones, always after graph.py
python3 tools/osm/shortcuts.py --extract tools/osm/extracts/neza.osm.gz --relation 5606086 \
    --lat 19.400065 --lon -99.028793 --out game/data/world/neza   # the shortcuts, always after graph.py and colonias.py
```

Baking takes about 2 minutes on 4 processors. Street widths, sidewalks, lot sizes, landmark
positions and what stands in parks are numbers in [tools/osm/styles.json](tools/osm/styles.json).

The parody businesses are in [tools/osm/places.json](tools/osm/places.json). To change a name, a joke or
a color, edit its line and run `node tools/art/build_atlas.js`. The map does not need to be made again.

## Redraw the cover and the icon

`node tools/art/build_splash.js` draws the cover, the start screen and the layers of the icon.
`python3 tools/audio/make_placeholders.py` makes the placeholder sounds again.
`python3 tools/audio/make_voices.py` speaks all the lines again, each character with the voice of `tools/audio/cast.json`, and
`python3 tools/audio/make_radio.py` and `python3 tools/audio/make_stations.py` play and mix the songs. They explain at the top what they need.

## More

- [Design, folders and risks](docs/DESIGN.md)
- [Facts for you to verify](docs/VERIFY.md)
- [What the map has and what is generated](docs/map_report.md)
- [Signed releases](docs/RELEASE.md)
- [Asset sources and licenses](docs/ASSETS.md)

The game shows the same credits and licenses: main menu, **Créditos**.

Map data: © OpenStreetMap contributors, available under the
[Open Database License](https://www.openstreetmap.org/copyright).
