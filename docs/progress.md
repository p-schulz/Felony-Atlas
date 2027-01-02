# Progress and handoff

Live status of the Godot port. Read this first when you pick up the work on another machine.
Plan: [godot-port-plan.md](godot-port-plan.md). Commands: [building.md](building.md). Original game:
[reference.md](reference.md).

Last updated: 2026-12-22.

## Status by phase

| Phase | State |
|---|---|
| 0 Spike | done. The web export worked too and was dropped with 0.9.0 |
| 1 Content pipeline | done |
| 2 World and rendering | done, compared with the original in software rendering only |
| 3 Core logic in C++ | done |
| 4 Gameplay | done |
| 5 Input and platforms | written; desktop input and touch tested by script, gamepad logic never with a real pad |
| 6 Runtime generation | done. No box selection on a map |
| 7 Release and CI | workflow in place; releases for one platform with tags `android-v*`, `linux-v*` and `windows-v*`, or by the number in `VERSION` (building.md) |

## Decisions (section 13 of the plan)

These were open. They are defaults, not verdicts; change them if you disagree.

1. **Generation at runtime:** on all platforms, next to baked maps.
2. **Smallest Android device:** Android 7, arm64, 3 GB RAM, Vulkan or OpenGL ES 3; 30 frames a second is the target. Not measured.
3. **Web edition:** the three.js version stays in `web/` as light edition. The game is no longer compared with it.
4. **Godot:** 4.8 stable, pinned in CI.
5. **Distribution:** GitHub releases. No store.

## Where the port leaves the plan

- **The generator is C++ (`godot/core/src/gen`) and does more than the original:** it smooths roads. Mappers leave
  straight chords between nodes; roads, tracks and paths longer than 10 m (`MapMaker.SMOOTH`, `smooth_segment` in
  `gen/model.h`, `--smooth` of the bake tool, 0 = off) get a curve through the mapped nodes. Junctions, crossings and
  other mapped nodes stay where they are, the curve leaves the chord by about 1.5 m at most, long straights stay
  straight. Sharp bends become arcs if nothing else uses the node. Corners tighter than the road is wide, and
  chains of segments shorter than the threshold, stay as mapped.
- Tiles are read by a C++ glTF reader and merged into one surface per render pass, instead of `GLTFDocument`.
- Vehicles and people are built in C++ (`godot/core/src/view`), so there is no `vehicles.glb`.
- Textures are arrays with a look table instead of one material each.
- Tests use a small runner of their own (`godot/tests/tests.gd`), not GUT.
- Most interface nodes are created in code.
- Vehicle headlights have a wider V shape than in the original (on request).

## Verified

- Traffic, people and rail in C++ equal the JavaScript: largest difference 5e-10 over 60 s (test town, Monaco, West Oakland).
- Walk grid, collisions and paths: all of 180,000 queries equal on the test town. Stuttgart: 3 of 60,000 vehicle checks differ, at edges.
- Player on foot and in vehicles: 253 of 254 reference runs within 5 cm; one walk is 10 cm off.
- Generator without smoothing against the original, byte for byte: test town, West Oakland, Monaco (300 and 600 m),
  Stuttgart (300, 450 m in left-hand traffic, 500 m), and a bundle with elevation and settings: no difference. Stuttgart 1 km:
  one kerb vertex of 174 files is 0.2 mm off (a rounding tie).
- Generator speed in the development container, 1 km around Stuttgart: 2.3 s, the original in Node 11 s.
- 101 headless checks of the game.
- The real services: search, download, elevation, generating and playing the market square of Tübingen
  (`-- only=live`). Two of the three Overpass servers did not answer that day; the game went on to the third.
- Night away from street lamps is nearly black in both editions. Next to lamps, dark areas are somewhat darker than
  in the original, whose bloom spreads wider.
- Loading the full Stuttgart map takes 0.95 s headless (4 cores, start of the game included), a frame of script and simulation 0.4 ms.

## Beyond the original: sound

- `scripts/game/sound.gd`: engines by vehicle type and gear, tyres, skids, collisions by strength, steps, doors, shots,
  explosions, sirens (two-tone, or a wail in English-speaking countries), trams and trains, the phone, rain, wind, thunder,
  birds and crickets by season and hour. The ear is at the player. Drivers honk when the player blocks them.
- `scripts/game/radio.gd`: five stations and a police band. Every vehicle has its station and the programmes run on while
  nobody listens; police cars are tuned to the police. Own music: `.ogg` or `.mp3` files in `user://radio` (desktop:
  `radio` in the game's data folder) appear as one more station.
- Police chatter: when heat rises the dispatcher says the level, the crime, the vehicle and the heading, and a unit answers;
  then sightings, lost contact, arrest, stand-down. The music gets quieter meanwhile.
- Keys: H horn, I next station (the last step is off), J sound on or off. Gamepad: R3 horn, L3 station. Touch: two buttons
  while driving. Volume and both switches are in the start menu.
- No bus effects and no generated streams; all sounds are plain files.

## Beyond the original: people, ragdolls, weapons, crashes, story

- People (`core/src/view/agent_view.cpp`, meshes in `scripts/traffic/traffic_view.gd`): rounded bodies with knees, elbows,
  feet, neck, nose and hair; builds from slim to broad, short sleeves, skirts, coats, bags, rucksacks, phones; umbrellas in the
  rain. `pose_of()` in `core/src/world/ragdoll.cpp` is the one skeleton for walking, running, sitting, aiming and falling.
- Ragdolls (`core/src/world/ragdoll.cpp`): 13 joints, Verlet, against ground, walls and vehicles. People run over, shot or
  blown up fall from the pose they were in, lie for 24 s and can be thrown again. So does the player when knocked out.
- Crashes (`scripts/game/crash.gd`): impulses with mass, spin and friction. Struck cars slide, turn, hit the next one, knock
  down poles and people. Above 3 m/s a car of the traffic leaves the simulation and stays where it ends up; it is cleared away
  out of sight. Bodies lean in curves and dip when braking.
- Weapons (`scripts/game/weapons.gd`, table `LIST`): fists, bat, pistol, submachine gun, shotgun, assault rifle, Molotov, grenade,
  rocket launcher, flamethrower; first aid and body armour. They lie around the city (orange and green dots on the minimap).
  Pistol and submachine gun work from the wheel. From heat 3 officers shoot.
- Keys: 1 to 9 and 0 choose a weapon, the middle mouse button or ` (left of 1) takes the next one. Gamepad on foot: LB and RB. Touch: Arms.
- Story: `godot/story/story.json` holds characters, factions and 19 missions in three acts with two decisions and two endings;
  `scripts/game/story.gd` plays it, [story.md](story.md) is the readable script (`node tools/story-doc.mjs`). The phone asks who
  is calling and shows the standing with every faction; `min` and `max` in a mission say which standing it needs, odd jobs
  raise or lower it. "Odd jobs" are the jobs of the original. Needs classic mode. Progress is kept; the start menu can forget it.
- `tests/people.tscn` draws a line-up of people, `-- limp=60` as ragdolls, `-- armed=rifle` the player with a weapon.

## Beyond the original: menus

- `scripts/ui/start_menu.gd` draws the main menu and the game menu on a sheet of at least 440 x 270 units (304 wide upright). It began as a
  menu of the 1990s with fat pixels and bevelled steel; since stage 8 of the look plan it is a wet street at night (see below). A page is a list of rows in `_build()`; a new option is one line there.
- Escape, Start or Android's back button open the game menu, and the game stands still meanwhile. Options work at once, except
  Christmas mode. Start used to stop the traffic, which is now only on P.
- Pictures: `tests/shot.tscn -- menu=options out=...`, with `map=test-town` the game menu.
- Pictures of the README (`docs/images`): `tests/gallery.tscn`, options in `tests/gallery.gd`.

## Beyond the original: comic effects

- `scripts/ui/comic.gd`, a child of the Hud. `Sound.play` tells `Bus.heard` about every sound near the player, and the table `WORDS`
  turns some into words where they happen: a new one is one line there. Banners become big words with a caption, "Wasted" and
  "Busted" also print the picture in ink dots (`shaders/comic_ink`) and slow the clock (`Classic.pace()`). Stamps for the heat,
  strokes at high speed, a camera that shakes. Option "Comic effects" (`comic`) turns it all off and brings the plain banners back.
- Font Bangers (SIL OFL, `assets/fonts`). Pictures: `tests/shot.tscn -- map=test-town comic=wasted|busted|words|title|fast out=...`

## Beyond the original: smaller cars and people

- Option "Cars and people" (`size`, percent): `Game.size` shrinks road vehicles and everyone on foot, collisions included; roads,
  buildings, trams and trains keep their size. It works while playing (`Game.resize`). Saved cars are stored at full size.

## Beyond the original: props that give way

- Benches, tables, bins, dumpsters, crates, pallets, barrels, cones, planters, bicycles and racks, food stands, vending machines,
  bollards, hydrants, post boxes, bus shelters, traffic lights: a vehicle pushes them, breaks them or, if it is too slow for a heavy
  one, is stopped (`PROP_KINDS` in `core/src/world/loose.cpp`: mass, speed needed to move it, speed at which it breaks). Blasts work too.
- They are recognised when a map loads, from its feature table; existing maps need no rebuild. `OsmLoose` moves the pieces with a small
  solver of its own on the walk grid, `scripts/game/loose.gd` draws them. Pieces push back on cars and knock people down.
- Trees, walls, fences and hedges stay solid. People walk through pieces. A saved world remembers that a prop is gone, not where its
  pieces lay. Old pieces are cleared away out of sight.
- `OsmMap.fix_props(true)` makes props solid as in the web edition; only the comparison with it uses that.
- Pictures: `tests/gallery.tscn -- map=test-town ram=prop:bench,shelter out=...`

## Beyond the original: real lights

- `scripts/world/city_lights.gd`: a `SpotLight3D` per street lamp and headlight, an `OmniLight3D` per tail light, brake light and siren.
- Setting `lighting`: `full` (Forward+ only) makes all lamps and up to 150 vehicles real; the four lamps next to the player and the
  player's headlights cast shadows. `near` makes four lamps and two vehicles real and paints the others on the ground. Android and the web always use
  `near`: their renderers allow eight lights per mesh, and a tile of the city is one mesh.
- Halos, glare, shop neon and Christmas lights are still painted.

## Beyond the original: two wheels

- `motorcycle`, `bicycle`, `scooter` (e-scooter): specs in `PlayerBody.SPECS` (`lean`, `hold`: the knock in m/s that throws the rider,
  `push`: how much of the speed counts against posts), shapes in `core/src/view/shapes.cpp`, riding poses in `core/src/world/ragdoll.cpp`.
- They are parked on the pavement, one group in 50 m at most (`Main._park_two_wheelers`), the same ones for every start of a city.
  7 % of the cars in the traffic are motorcycles, 9 % of the walkers ride e-scooters (options `motorcycles` and `scooters` of
  `OsmTraffic.setup`; 0 by default, which keeps the comparison with the web edition exact).
- `scripts/player/tumble.gd`: the player as a ragdoll for a moment, then up again. After a hard knock on two wheels, after jumping
  off at speed, and when an e-scooter runs them over: the rider rings first, there is no damage, and 2.5 s of grace follow.
- Riders of the traffic come off as ragdolls when rammed, shot at or robbed of their machine. A knocked-off e-scooter can be taken.
- Bicycles and e-scooters have no radio and do not burn. Semantic view: Cityscapes classes motorcycle, bicycle (also e-scooters) and rider.
- Picture: `tests/gallery.tscn -- map=test-town wheels out=...`

## Beyond the original: contrast and colour

- Options > Graphics > Contrast and colour (page `look`), in a running game with the city visible above it. Contrast and saturation
  work on the finished picture (`tone()` in `shaders/screen.gdshader`), also with Glow off.
- "Sun and shade" (`shade`) takes light from the sky and gives a little more to the sun, by day only. 100 is the original; the default
  is 170, because the colour grade by day adds haze and hid the shadows.

## Beyond the original: worlds that last

- `scripts/game/save_game.gd`. A world is a city (map package), a seed and what happened there, one file in `user://worlds/`:
  head (what the menu shows, with a picture) and state, as plain Variants, compressed. The previous version stays as `.bak`.
- Kept: player and vehicle, money, health, heat, weapons and finds, story and standing (formerly global, `story.cfg`; the first world
  takes it over), time, day, weather, and the differences of the city: parked cars moved, wrecked or taken, posts run over.
- Not kept: the simulated traffic and people, police and gang units, a mission under way (its client calls again).
- Story worlds are saved by hand, in a safe house: see [Saving a story](#saving-a-story). All others are saved every 30 s, on opening the menu, on missions and jobs, on leaving, closing or losing the focus. `#map=` and `#place=` start a
  city without a world, which is not kept. A new thing to keep: `capture()` and `restore()`; use `get` with a default for older files.

## Places, bicycle traffic, street races, German

- **Places** (`scripts/game/places.gd`, `KINDS`): garages, gun shops, food, pharmacies, clothes, safe houses, race starts. They stand at the
  matching shop signs, which `OsmMap.signs()` reads from the finished map, so existing maps need no rebuild. A city without a sign of a kind
  gets a fixed spot instead. Prices are first guesses. State is kept with the world under `places` and `races`.
- Paint or a new jacket ends the police's interest, unless they saw the player within the last two seconds or are near. A bought safe house
  replaces the booth as the place to wake up.
- **Bicycle traffic** (`traffic_sim.cpp`, section "cyclists"): `SimOptions::bicycles` per km of kerb lane, 0 by default, which leaves the web
  parity untouched. Cyclists are vehicles outside the lanes' queues with a sideways offset probed on the ground: the painted cycle lane, a free
  parking lane or the edge of the road. They do not use cycle paths that are separate from the road; those are not in the traffic graph.
- **Street races** (`scripts/game/race.gd`): four starts per city, a fixed course each, rivals in the player's class of vehicle. A rival that
  is wedged for long is put further down the street. No ghosts or time trials.
- **Loading** (`World.load_map`): all cores read the tiles and make the meshes (`OsmMap.load_tile`), then fill the walk grid and the police
  grid in strips; the result does not depend on the order. The web build has no threads and does the same in slices. Maps made in the game
  get their minimap painted once; the picture stays next to the map as `<map>.fmap.minimap.png`.
  `tests/loadtime.tscn` prints the time per step.
- **German** (`lang/de.json`, `scripts/autoload/lang.gd`): the English text is the key. Vehicles in a text are placeholders, `{car}` in English,
  `{der} {den} {dem} {ein} {einen}` in German. The test `german` lists what has no translation. What stays English: the recorded police radio
  and the words on the neon signs.
- **Surfaces** (`tools/paint-textures.py`, `shaders/surface.gdshaderinc`): the world no longer uses the web edition's canvas textures. A C++ painter
  makes 84 layers at 1024 and 512 px (before: 104 at 512 and 256 px, with 3 m of a facade on 256 px; now 6 m on 1024 px) with the height in the
  alpha channel. From the height the shader takes the relief, tells glass from wall and trim and lets water stand in joints. Variety comes from a
  hash of each building in the vertex colour channel `CUSTOM0.a`: facade, wall colour, roof, lit rooms, shop windows where a shop sign hangs. Walls hold
  whole bays, so no window is cut at a corner. Ground blends a clean and a worn layer over the city. Maps did not change, old worlds get the new look.
  Desktop sheets are S3TC compressed: about 120 MB of graphics memory and as much on disk. Phones and browsers use half the size, uncompressed
  (about 105 MB), without relief; Options > Graphics > Textures switches. Not solved: parts of a building that stand inside another one keep their own look.

## Models, animations, paramedics, particles

- Vehicle bodies are sculpted meshes: saloon, hatchback, estate, SUV, coupe, van, bus, truck cab, tram front. `tools/build-models.py` builds them and their
  painted sheets (`assets/models/vehicles.glb`, `assets/textures/bodies*.webp`, `core/src/view/models.inc`). Rail coaches, load beds, tanks and two-wheelers
  are still boxes with the painted atlas, now with rounded edges (`shaders/scaled.gdshaderinc`).
- Wheels roll and steer, bodies dip and lean on springs, indicators blink in tight turns (`AgentView::follow`). It is all derived from where a vehicle is, so the traffic simulation is untouched.
- People: modelled heads, hands with thumbs, round joints. The legs go where the body goes (`Person.course`), so strafing and walking backwards look like it. Idle habits, jumping, kneeling; postures blend.
- Controls: in the standard scheme the direction keys always mean directions on the screen. Touching the screen or a drifting stick no longer switches the scheme.
- `scripts/game/medics.gd`: 25 % of dead pedestrians get an ambulance, 5 s after the death; none for 30 s after an arrival. In 24 tries on the test town 22 arrived within 45 s; the others gave up.
- `scripts/game/particles.gd`, `shaders/particles.gdshader`: smoke, fire, sparks, scraps in one draw call. The shader moves them, the CPU writes each particle once.
- Pictures: `tests/vehicles.tscn`, `tests/people.tscn -- medics=help|carry|drive`, `tests/effects.tscn -- what=blast|burn|ail|skid|molotov`.

## Windows, grass, weather, road wear

- **Windows** (`shaders/rooms.gdshaderinc`): a shader without memory that decides who is at home. Bays belong to flats of uneven width, flats
  have a bedtime, rooms go on and off over the evening (`lx_hour`), stairs light all storeys at once, offices burn by the stretch. Behind the
  glass is a box with a lamp, furniture and curtains, seen in the right perspective. Roller blinds by day as well.
  Every building has its own width of a bay and height of a storey (`map_gd.cpp`), and bays are mirrored at random.
- **Grass** (`OsmMap::verges`): one byte per metre says how far the grass is from where it ends, seen from above, so buildings and paths count.
  The shader turns it to straw and then soil.
- **Lanes** (`OsmMap::tracks`): red falls from the middle of a lane to 0 at 1.6 m; `wx_wear` makes wheel paths, oil, dust and worn paint of it,
  `wx_bed` the ruts, banks and footprints in the snow. Drawn at every load, no longer a picture in the package.
- **Rain and snow**: streaks are thin faces instead of lines, flakes ragged and blurred near the eye; puddles have depth, wind and splashes.
- Pictures: `tests/gallery.tscn` with `stage=`, `busy=`, `eye=`, `doy=`, `hour=`.

## Stairs

- **More roof stairs** (`gen/stairs.cpp`, option `more_stairs`, on in the game): no building is skipped at random any more; the landing may lie anywhere along a wall,
  a flight may begin up to 5 m past its end, and where the wall is too short the stairs turn back, two flights side by side with a well of 1.5 m between them (wider than a cell of
  the walking grid, which would mix their heights otherwise). Stuttgart: 1135 instead of 544. With `more_stairs` 0 the generator matches the web edition byte for byte.
- **Easy to see**: treads get their own coordinates when a tile is loaded (`map_gd.cpp`), so the shader paints a yellow edge, on worlds made earlier too. Mapped steps have pale edges.
- `tests/climb.tscn -- map=stuttgart list` sends a walker up every stair: 1130 of 1135 lead onto the roof; the other five have something in the way at the foot.

## Ridged roofs

- **Old apartment houses** (`gen/buildings.cpp`, `old_roof`, option `ridged_roofs`, on in the game) get red tiled roofs with chimneys, ridge tiles and eaves. Mapped roofs win.
  Without a mapped shape: homes and mixed houses of 60 to 650 m² and up to 6 storeys, not built after 1950 as far as known, in European countries or where the country is unknown;
  four in five of them in rows, about half where they stand alone. Stuttgart: 809 roofs.
- **The ridge follows the street**, by `addr:street` where there is one, else by the nearest street a wall looks at. 89 % lie within 15° of it in Stuttgart; corner houses may take the other
  street, and mapped roofs too deep for it keep their own direction. Free ends are sometimes hipped, ends at a neighbour are always gables.
- Pitched roofs carry no stairs: 735 in Stuttgart instead of 1135 (732 of them climbable), 194 in the small map. With `ridged_roofs` 0 the generator matches the web edition byte for byte.

## Turning camera

- **Setting `camera`**: `above`, `tilt` or `follow` (tilted and turning with the player). F switches it, T tilts as before; the 3D button and D-pad right go through all three. It is kept.
- On foot the mouse turns player and camera together, with the crosshair straight ahead; a free crosshair would turn the view for ever. Keys, stick and touch stay screen directions
  (`main.cam_turn`, also given to `gamepad.gd`, `touch.gd` and the minimap, which turns along with an N). Behind a vehicle the camera swings round by itself, on foot with a stick slowly.
- **Never behind a house** (`main._over_roofs`): the camera rises until the line to the player clears the roofs, up to straight down. 402 places at the foot of tall Stuttgart houses: none hidden.
  Catwalks and roof stairs can still cover the player; crowns of trees open above them. In a browser the mouse is caught by the first click, as browsers want it.

## Achievements and cheats

- 55 achievements, each unlocks a cheat: the whole list is in [achievements.md](achievements.md). `scripts/game/feats.gd` holds both tables, the counts and the switches; the game calls
  `Game.feats.note(id)` where something happens and asks `Game.feats.on(cheat)` where it matters. Kept in `user://achievements.cfg`, for all worlds together.
- The card that slides in (`scripts/ui/toast.gd`) waits its turn and does not cover "Job done" or "Wasted". Menu pages ACHIEVEMENTS and CHEATS; what is still locked says how to get it.
- Super punch goes past the usual limit of a blow (`Feats.launch`): 68 m down a free street in the test, against 3 m.

## Trees

- Nine kinds with trunk, limbs, twigs and leaves: linden, plane, birch, poplar, oak, cherry, spruce, pine and shrubs, three shapes each. `core/src/view/plants.cpp` grows the meshes when a
  map loads, `scripts/world/plants.gd` stands them as instances (blocks of 96 m, a simpler mesh from 130 m on), `shaders/plant.gdshader` colours them, moves them in the wind and lays snow on them.
  The twigs are `assets/textures/leaves.png`, painted by `tools/paint-leaves.py`: data (light, leaf, wood, cut-out), not colours.
- The generator is unchanged. The game leaves out its plain trees and puts the new ones in the same places, so worlds made earlier have them too. The kind follows from needles, height,
  width and place: a street has mostly one kind, a park a mix. The species tag of OpenStreetMap is not in the package and not used.
- **Planters**: a tree on level paving stands in one: wood, brick, rusty steel or concrete, or a round stone bowl; one style per street, some with greenery. `OsmMap::find_planters` picks the places
  when the map loads (old worlds too) and keeps room for footpaths, parked cars, stairs, seats and posts: 1029 of the 1324 paved trees in Stuttgart. They are solid, as the trunk is.
- A crown opens where it would hide the player. LEAVES in the options: green till winter (default), or by season with blossom and autumn colours. Bare in winter, at Christmas and under snow either way (`World.winter()`), but for firs and pines.

## Overhead lines

- `core/src/view/overhead.cpp` plans them from the tracks and the finished map when it loads, so old worlds have them too: 17 ms for Stuttgart (6.6 km of wire, 316 masts) in the debug build.
- By class (`wire_height`): `tram` a single wire at 5.0 m, `light_rail` with a carrying cable at 5.0 m, `rail` at 5.5 m, `narrow_gauge` at 4.8 m. `subway`, `preserved`, `funicular` and `monorail` have none.
- Supports every 28 to 48 m, closer in curves. A mast with an arm beside the track where there is room; otherwise a wire across the street between two masts or house walls. Masts keep off lanes,
  tracks, footpaths, parked cars, stairs, seats and posts. Where nothing fits the wire hangs without support: 14 places in Stuttgart, mostly between switches. On bridges the masts are bolted to the side
  of the deck, on a low deck above the track they stand on it. No wire below houses or below bridges too low for it.
- Masts are solid and do not give way to cars (those beside a bridge have no collision). Wires are only drawn (`shaders/wire.gdshader`: never thinner than a pixel, paler instead).
- The first car has a pantograph up to the wire (`shapes.cpp`). It does not move.

## Slopes beside ramps, canopies

- `core/src/gen/earthworks.cpp`, option `earthworks` (on in the game; with 0 the generator matches the web edition byte for byte). Only for worlds made from now on; both Stuttgart maps are baked anew.
- **Slopes**: one height field (1 m cells) that falls from raised ways at 1:2 and rises at nearly 1:1 from what has to stay free: other ways, houses, squares, water, pitches, car parks. The lower one counts,
  so a slope gets narrower where room is short and the rest of the wall shows above it. Trees, signs and lamps stand on it (`top_surface`), and one can walk and drive on it. Maps with elevation data have
  their own falloff (`add_ground`) and get none. The test town is made by the web generator and keeps its walls.
- **Canopies** (`building=roof`, `carport`): sheet metal with an edge and posts instead of a floating gravel slab, which looked like ground between the platforms. Without a height that suits it, a roof with a
  track below is raised above train and wire (`track_clearance`); in Stuttgart none has one, the tracks run in the gaps.

## Paramedics in a jam

- An ambulance held up for 8 s within 60 m stops, and its crew runs the rest (`Medics.HELD`, `RUN`). Before, about one in
  seven turned back after 45 s, which also failed the test `medics` now and then.

## Waking up

- Without a safe house everyone wakes up where the world began (`Jobs.start`), at the nearest place clear of walls and vehicles
  (`Jobs.clear_spot`). It was the place in front of the phone, which nobody had checked: in Stuttgart it lay in a wall. The
  booth now needs free room in front of it, so it stands elsewhere in some cities.

## Helicopters

- **On roofs** (`scripts/game/helis.gd`): from the top of every roof stair and roof bridge a search walks over the roofs the way the player can (steps up to
  0.8 m, not through anything) until it finds 5.2 m of flat, empty roof under open sky. So every helicopter can be reached on foot. One near the start, up to
  six on a big map, the same ones each time. Maps without such a roof have none.
- **Flying** (`PlayerBody._fly`): with the standard controls the directional keys fly in screen directions and the nose follows the crosshair (or the flight); with
  the original ones they fly along the nose and turn. Space / RT / Up climbs, Shift / LT / Down sinks, 75 m above what is below at most. It lands softly by itself; walls
  and hard landings cost. Leaving it in the air is only possible when it burns.
- **Police**: from heat 4, one at a time. It keeps the player in sight (the heat does not cool) unless there is a roof or bridge overhead, lights them up at night,
  fires in bursts at heat 5, gives up below heat 3. Crosshair on it means it; rockets follow it. Shot down it falls, burns and lies there; the next comes after 60 s or 35 s.
- **Drawing** (`heli_model.gd`): a node each, not part of `OsmAgentView`, which only knows the type and skips it.
- Not measured: how it feels. Speeds, damage and hit chances are first guesses (`SPECS.heli`, `Helis._shoot`).

## Water and boats

- **Water** is known to the ground grid (`WalkGrid::wet`: open, or under a bridge) instead of being a wall. It still is one for traffic, police and everything
  knocked about; the player (`PlayerBody.wades`) goes in and drowns: on foot after 0.6 s, in a sinking vehicle after 2 s. Until then one can get out, if dry land is right
  beside the door. Works without classic mode and in spite of "No damage". Shots and rockets cross water; grenades go off in it, bottles go out.
- **Moorings** (`scripts/game/boats.gd`, `WalkGrid::lakes`): a rowing boat needs 400 m² of water and 4 m from the middle to the shore, a speedboat 2500 m² and 8 m. One boat
  per 1600 m², six per lake, twelve per map, only where one can walk to from the street. The same ones each time. Finding them takes 5 to 12 ms.
- **Moving**: `_drive` with its own steering and `WalkGrid::afloat` for the outline; bridges need room for boat and head. A rowing boat is pulled by single strokes, turns on
  the spot, and oars and rower share one angle (`gait`). Getting out needs land within 2.5 m.
- **Police** go to the shore nearest to the boat, see and shoot across the water, and have no boats. The helicopter does not care.
- **Effects**: two kinds of particle (`DROP`, `FOAM`), splashes for people, vehicles, shots and wrecks, a wake (`shaders/wake.gdshader`), bow spray, bubbles. Wrecks sink.
- Not measured: how the boats feel. Speeds and turning are first guesses (`SPECS.speedboat`, `SPECS.rowboat`).

## Dialog box and portraits

- The ringing phone speaks in the dialog box, once per ring (`Jobs.announce`), with a portrait of its own. The panel at the
  top is left for the objectives of jobs, missions and races.
- The box stands on the bottom edge and grows upward (`DialogBox.place`). Upright on a touch screen it has a strip below the
  buttons (`TouchControls.STRIP`); the map is on the left under the menu button. Low upright screens (tablets, under 762
  interface pixels) put the small buttons on the left in pairs and the map on the right.
- Portraits: `node tools/make-comic.mjs` draws `godot/assets/faces/<key>.png` for every character of `story.json`. The files
  need mipmaps (set in their `.import`). A painted PNG can replace any of them.

## An open world: the fourteen mechanics

The plan with the reasons is in [mechanics-plan.md](mechanics-plan.md); all of it is built. What is worth knowing beyond it:

- Everything new hangs on `Game`: `route`, `witness`, `blocks`, `duty`, `finds`, `stunts`, `holdup`, `trade`, `turf`. `Classic.update` calls
  those that need the classic mode. People of theirs are `Classic.Unit`s among `others`, with a `side_of` that says who they are;
  `Classic.CIVIL` lists the sides that never shoot.
- Duties, rampages and attacks on a business are jobs (`Game.jobs.job.kind`: `duty`, `rampage`, `defend`), so there is one job at a time.
- `Turf` gives real districts to the five factions if a map has five that are large enough. Otherwise ten centres divide it.
  The same city always gives the same owners.
- Police know a place, a car and a jacket (`Classic.known`, `known_car`, `known_jacket`), not the player.
- Numbers that are first guesses: robbery `Holdup.CASH`, business `Trade.PAYS` and `RAID`, buyer `Trade.WORTH`, breath `PlayerBody`, chance of witnesses `Witness.luck`.
- Pictures of a situation: `tests/shot.gd` with `scene=taxi|fire|block|ramp|package|skull|rob|turf|call`.

## The city follows its map (city-plan.md)

- `places.json` in the package (`core/src/gen/pois.cpp`, read by `Atlas`): stations, cameras, banks, sights, stops, shops with hours, and `below`: tunnels.
  Packages without it, so every world made earlier, get made-up places. The two Stuttgart packages were baked again.
- **Rules:** `Cameras` (speed and surveillance), hours in `Places`, real police stations and hospitals. **Rails:** `Ride`; the lever goes to `RailSim` (`drive_train`).
  **News:** `News` collects, `ui/paper.gd` prints; `Rhythm` sets traffic and people by hour; `Animals`.
- **Money:** `Vans`, `Goods` (price per good, district and day), `Fuel` (off by default). **For the player:** `Sights`, `ui/photo.gd` with a tape of 12 s from `OsmAgentView`, `Daily`, a home address when a world is made.
- **Traffic:** `TrafficSim` keeps a level of jam per street (option `jams`, off by default for the parity check) and closes blocks (`close_street`); `Events` uses that. **Power:** `War`, `Crew`, `Endless` (missions from parts, told by `Story`), `Heist`.
- **Climbing:** `PlayerBody._wall`: Jump in front of a wall up to 21 m with a roof on top. **Trailers:** `Trailers`; back up to one to couple, the horn lets go. Vans and lorries take a vehicle behind them on the rope with the horn.
- **Below:** `Below` and `core/src/world/below.cpp`. A field of distances to the wall, made when somebody first goes down. `WalkGrid` hands every question about a height under -40 m to it, so
  walking, bullets and bodies need no code of their own. Towns without tunnels get sewers under the main streets.

## Christmas magic

- `santa()` in `core/src/traffic/agents.h` decides who is one (2 % by id, only in Christmas mode); the view dresses them, `PedBody.is_santa` tells the script.
  `Classic.knockdown` is the one place everybody falls over in, so fists, shots, blasts and bumpers all count.
- `scripts/game/magic.gd`: kept with the world, works while Christmas mode is on. No damage to the player, their vehicle or any sleigh, no drowning; arrest still works.
  Deep water returns the driver to the surface; the vehicle stays down there.
- The sleigh is a "heli" with `service` 9: same flight, own model (`sleigh_model.gd`), bells for a rotor. Called with the work button on foot. No room beside
  the player: it appears in the air with them in it. Left in the air it flies home.
- The present cannon is endless, throws in an arc onto what is aimed at and works from the sleigh. The "all weapons" cheat leaves it out.
- **The costume:** `AgentView::costume` dresses the player like the Santas (`set_costume`, `Magic.update`), on foot and in vehicles, not on duty with the police.
  Libraries from before leave them in the jacket; everything else works.
- **The Christmas round** (`scripts/game/gifts.gd`, a job of the kind "gifts"): the work button in the sleigh. Six deliveries, two more every round, at most twelve.
  `Gifts.house` looks from a lane sideways for a wall with something at least 3 m high behind it: the roof is a chimney, the last free metre before the wall a door.
  A present that comes down within 6 m (door: 4 m) is delivered and does not explode; hovering over the roof or standing on the doorstep counts, too. One clock,
  every delivery adds to it. Without a pointer the cannon aims at the address when it is in range. Rounds in a row are kept as `Duty.best.gifts`.
- The cheat "Twelve months of Christmas" makes `Magic.on()` true without Christmas mode.

## Mission editor and Rosa's lessons

- `Custom` reads and checks missions of players, `ui/mission_pages.gd` is the editor (main menu, Missions). One JSON file each in `user://missions/`, the same
  shape as a mission in `story.json`, at most 200 kB and 30 steps. Files from others are checked field by field; what is unknown or too large is dropped.
  They leave the story's progress and the standing alone.
- Places in a mission are found by rule (distance, kind of shop, "at the player's marker"), so a mission works on every map.
- **Lessons:** missions with `lesson` in `story.json`, given by Rosa one after the other. They stop when the story is well under way. Steps of type `do` wait for something the player does (`Story.DO`).

## Police career

- `Beat` (`scripts/game/beat.gd`): sign up at the counter of a station, start a shift there or with the work button in a police car. Kept with the world.
- Calls: a driver to stop, a stolen car, a thief on foot, an armed one. At the window there are four answers; the driver's tale and papers tell which one is right (`TALES`, `_judge`).
- Merit makes the rank (`RANKS`). Crimes in uniform and wrong answers make complaints; three of them suspend.

## Bigger worlds, streets that load on the way

- Maps made on a PC can have 4 x 4 km, on phones and in the browser 1 x 1 km. A 4 km Stuttgart took 2 minutes and up to 3 GB of memory to build.
- `World._stream`: meshes of tiles within `reach` (900 m, light 450 m) are read by worker threads and dropped again behind the player. The start waits only for the nearest 260 m.
  On large maps fog hides the edge.
- What the game asks about the ground is always there for the whole map: `WalkGrid` with sparse layers (runs of 16 cells where there is something), 1 m cells up to 4 km.
  It is made from the meshes once and kept as `<map>.ground` ([map-package.md](map-package.md)); that is why the first visit takes longer.
- Poles belong to their tile and remember being knocked over (`cuts`). Wheel paths are painted in a window of 512 m that moves along (`_stream_tracks`).
- Per frame nothing may walk through all parked cars: ask `CarSet.near`, `of` or `wrecks`.

## Road tunnels

- Generator option `road_tunnels` (`tunnels.cpp`, on in the game, off in the comparison with the web edition; `bake-map.mjs --tunnels 0`).
  Roads tagged `tunnel` that are connected at both ends stay in the network. The floor lies 5.7 m under the street, with 4.7 m of headroom.
  Ramps are 7 % steep, up to 14 % where the next junction is close. OpenStreetMap has no depths, so these are guesses, and tunnels on
  two levels (Charlottenplatz) meet on one.
- Walls, ceiling, a lamp every 10 m, portals, retaining walls beside the ramps. The ground above a ramp is cut away (`carve_cuts`).
- Traffic knows nothing special: the lanes simply go on, flagged `under`. What works by map position asks for the height too
  (`map.covered(x, y, h)`, `street_route`, `speed_limit`).
- Lanes turn early at junctions inside (`TUNNEL_TURN`), or they would swing through the wall.
- `WalkGrid` has a second floor for them (`bore_low`, `bore_top`); under the street everything else is earth.
- The view (`Tunnels`, `cut.gdshaderinc`): whatever is above the player's level is cut open in a round window. The surface shaders have
  variants for that (`*_open`), so that the usual ones keep their early depth test. They are used for half a second at the start, against stutter.
- Helicopters and cameras do not see into a tunnel, witnesses only on their own level. Police cars follow by the lanes. The radio hisses.
- **Maps from before have none.** Generate them again; the saved world starts anew.

## Buildings as one solid

- Generator option `joined_buildings` (`masonry.cpp`; on in the game, off in the comparison with the web edition; `bake-map.mjs --joined 0`).
- Corners less than 25 cm from a neighbour's corner or wall are put on it first (`weld_outlines`), so that touching houses share one line.
- Every house is a solid: footprint, floor height, roof planes. A wall keeps only the stretches and heights that are not inside another
  solid; of two walls in the same place one stays. Roofs are clipped where something higher stands, or the same roof exists twice.
- Parapets follow the joint outline: none where a flat roof goes on at the same height. Separate houses side by side keep their fire walls.
- No roof equipment inside a neighbour, no shop signs on walls nobody can see.
- Stuttgart, 1 x 1 km: walls standing twice 6,605 m2 before, 3 after; back to back 110,087 and 79; flat roofs twice 4,063 and 13. A quarter less wall in all.
- Canopies are left as they are. **Maps from before keep their double walls** until they are generated again.
- Facades (`surface.gdshaderinc`): the picture of a bay no longer takes in pixels of the one beside it in the texture. In software rendering
  dashed lines remain between the bays, because llvmpipe ignores the gradients given to `textureGrad`.

## Floors, paving, kerbs, signs and ink lines

- **Storeys follow the size of people** (Options > Size). At 50 % a house has twice as many floors, half as high, and as many more bays, shop windows and
  doors. Only the facade changes (`fit`, `many` in `surface.gdshaderinc`, global `lx_size`): the houses keep their height, because
  roofs, stairs and collision are built for it. The counts travel in the texture coordinates in steps of 64 (`map_gd.cpp`).
- **Paving**: stones of herringbone and block paving are about twice as large, tilted, with worn edges (`tools/paint/paint.cpp`).
- **Macro variation**: `macro.png` holds patches, stains, grit and flaking, all evened so that a threshold is a share. Two scales, warm and cool, run-off under
  the eaves and splash dirt at the foot of walls. Road paint (`wx_wear`) ages by area: chips, flakes, dirt, rubber.
- **Kerbstones** along roads, corners, joints and islands, **edging stones** along paths (`adverts.cpp`: `kerb`, `edging`). About 122,000 triangles in
  Stuttgart, 7 % of the map.
- **Advertising**: posters on columns, bus shelters and lit cases on the pavement (they fall over like the rest), billboards on bare walls and flat roofs.
  Twelve posters and eight billboards for firms that do not exist, made by `tools/make-ads.mjs`.
- **Shop signs** (`shop_signs.gd`): a board over the windows with the name from OpenStreetMap, and a blade with a pictogram. 46 lines of business have their own
  fonts, colours and styles (board, light box, neon). The nearest 64 are lettered on one sheet; from 95 m on the pictogram has to do. A sign colours the light
  below it.
- **Outlines** (Options > Graphics, on by default): the object once more, slightly larger, black and inside out. Vehicles, people, animals, street furniture.
  Not houses, roads or trees (`outline*.gdshader`). Costs about one more pass for what it draws.
  Thickness: setting `ink` in percent, shader global `lx_ink`; it scales the width on the screen and the 16 cm limit in the world alike.
- Generator options `curbstones` and `adverts` (on in the game, off in the comparison with the web edition; `bake-map.mjs --curbs 0 --adverts 0`).
  **Maps from before get kerbstones, edging and posters only when they are generated again.** Everything else works at once.

## Facades with depth, and hydrants

- **What stands out from the walls** (`core/src/view/fronts.cpp`): window sills, lintels, ledges, cornices, shutters, rain pipes, air conditioners, flower
  boxes, awnings, door canopies, fins and sun shades of offices, and balconies with bars, boards, glass or a wall around them, some furnished.
  Flats have the most balconies, houses fewer, offices only where the picture has a balcony door.
- The windows are painted and picked by the shader. The C++ side works out the same bays, storeys and dice, and puts solid parts where the pictures
  have them. **Whoever moves a window in `tools/paint/paint.cpp` moves it in `windows()` too.**
- Made while playing, for tiles within 150 m, in a worker thread (`fronts.gd`), so nothing is stored, loading takes no longer and **worlds from before
  have it at once**. When Options > Size changes they are made anew: half as tall people, twice as many balconies.
- Balconies, awnings and air conditioners stay away from other walls, stairs, bridges, billboards and shop signs. They open over the player like tree crowns.
  Nobody can stand on them, and bullets pass through: collision knows the wall only.
- **Hydrants** along the pavements, about one every 75 m of street (generator option `hydrants`; `bake-map.mjs --hydrants 0`). Run over or blown up, one
  spouts 7 m high for 40 s, with mist, a puddle and a hiss (`fountains.gd`). It puts out burning vehicles beside it, and people make way.
  **Older maps have only the hydrants of OpenStreetMap until they are generated again;** those spout as well.

## Undergrowth, fire that spreads, the fire brigade, setts

- **Bushes, ferns, tall grass, wild flowers** (`core/src/view/greens.cpp`, `undergrowth.gd`): worked out from the ground meshes when a tile is loaded, so
  nothing is stored and **worlds from before have them at once**. Parks get bushes in groups along the edges, each group with one colour of blossom; meadows
  more grass and flowers; woods ferns. They keep off paths, stairs, seats, trees and street furniture. Bushes are drawn to 260 m, the small stuff to 95 m, half
  of that on phones. Blossoms go in autumn and winter. The meshes are four more kinds in `plants.cpp`, the twigs four more cells in `tools/paint-leaves.py`.
- Nothing there stops anybody. The player's vehicle flattens it until the next game; fire chars it, and trees.
- **Fire spreads** (`blaze.gd`): cells of 1.5 m, from Molotovs, flamethrowers, explosions and burning wrecks to grass, bushes, trees, wooden things, vehicles
  and house fronts, which it climbs. Paving stops it, rain and snow nearly do. What has burnt does not burn again; at most 44 places at a time (22 on
  phones) and 150 per outbreak. House fronts only burn on the outside: the walls look the same afterwards.
- Water: hydrants, the player's fire engine, and
- **the fire brigade** (`brigade.gd`, built on `medics.gd`): after 7 s of fire an engine comes in 55 of 100 cases (`Brigade.odds`), once per fire and at most
  once a minute. Three people with helmets and hoses put out what is within 60 m and drive home.
- **Footpaths have their own paving**: arcs of small granite setts (`arcs` in `tools/paint/paint.cpp`, material `footpath`). `map_gd.cpp` picks it for
  paved paths when a tile is loaded; the maps still say `path_paved`, as in the web edition.

## Things on the street, people on fire, a camera you can tilt

- **Things on the street** (`core/src/gen/street_objects.cpp`, generator option `street_objects`, `bake-map.mjs --objects 0`): post boxes (yellow, blue in the
  US, red elsewhere), parcel lockers, machines for tickets, parking, cigarettes, drinks, snacks, coffee and dog bags, containers for glass, paper and clothes,
  grit bins, charging stations, signposts, maps and notice boards, clocks, cash machines, taps, phone booths, emergency phones, flagpoles, concrete blocks,
  poster cases, billboards, repair stands, ticket stampers. What is indoors, underground, upstairs or on a wall is left out. Clocks always say the same time.
- Hardly anyone maps street cabinets, so there is one about every 130 m of street besides those on the map.
- All of it can be run over: masses and what it takes are in `PROP_KINDS` (`core/src/world/loose.cpp`). The fronts are drawn by `tools/make-street.mjs`.
- **Older maps have none of this until they are generated again.** The query to OpenStreetMap asks for more now.
- **People who catch fire** (`Classic._torch`) scream and run wherever, for 5 s (`TORCH`), then fall as ragdolls and turn black (`PedBody.burnt`). At most twelve
  at a time. A hit or a vehicle ends it earlier. Now and then they light the grass they fall on.
- **The angle of the tilted camera** goes from 35 to 85 degrees (setting `pitch`, Options > Game > Camera angle): right stick up and down, a finger on the right half of the
  screen, Page Up / Page Down, Alt + wheel. Left and right turn it, also in the tilted view that does not follow. The view that follows waits 1.6 s
  before it swings back. In a tilted view the right stick no longer aims; LT held on foot does, straight ahead. From above it aims as before.
- **Controllers on Android:** the touch buttons go when a controller is used and come back with a touch. Devices that list several
  controllers: whichever is used counts. Hints name the button of the controller.
- While the camera stands in a house, balconies and sills between it and the player are not drawn: the walls never were, from behind.

## The gritty look (look-plan.md, stages 1 to 8)

Options > Graphics > Style: Gritty is the new picture, Clean the one before. Reflections and soft corners have switches of their own.

- **Light and grade:** nights are violet instead of black, lamps have a lower peak and a wider reach, days are dusty, sirens turn and leave a streak.
- **Contact:** a pass of our own reads the depth and darkens corners and the feet of things, also under emission, which the engine's SSAO leaves alone.
- **The street:** slabs, cracks, tar seams, blots, litter; damp patches after rain that mirror lamps, signs and sirens.
- **Signs and fronts:** neon down the front, canopies, letters on roofs, graffiti, fire escapes, roller gates, piers.
- **Objects** (`core/src/gen/scenery.cpp`, generator option `scenery`, `bake-map.mjs --scenery`): fences one can see through (material kind `NET` in
  `surface.gdshaderinc`), pitches by `sport=` with goals, hoops and nets, jersey barriers, planted troughs in the reservations, untidy yards, curved lamps.
  **Older worlds have none of these until they are generated again.** All the other stages show at once.
- **Vehicles:** four angular bodies (`saloon80`, `wagon80`, `coupe70`, `compact70` in `tools/models/shapes.py`, painted by `old_car` in `sheets.py`); every
  second car is one of them. Seats, dashboard and driver are not modelled: `cabin()` in `body.gdshader` follows the view through the glass and
  meets a dozen boxes and ellipsoids. Whether someone sits there is the fraction of the layer (`AgentView.vehicle`). Parked cars are empty.
- **People:** tartan, coarse wool, leather and high-visibility vests join the patterns in `ped.gdshader`.
- **Interface** (`scripts/ui/grit.gd` has colours, fonts, the brush stroke and the side view of weapons): mission card in the upper left with place, distance
  and steps; signs over the car to stop, over the car to steal and over a thief, who also shouts (`Beat.tags`, `Hud.tags`); a ring of answers for talks at the
  window (`ring_box.gd`, any question with `ring` set); a street sign on turning into a street; the weapon in side view with its rounds. With a mouse the speed
  is now in the lower left. Menus: `menu_back.gdshader` moves `menu_street.webp`, a picture taken in the game, behind rain; a stopped game is out of focus instead.

## Rain and snow that stay where they are

The box of drops around the camera changed its size with the zoom, and the fall was speed times clock. So every change of either moved all drops at once: rain
seemed to jump when the player did. Drops now have places in the world, the box only wraps round, and the way fallen is added up from frame to frame.

## Measuring

- **Benchmark** (`benchmark.gd`; Options > Graphics, from the title screen): five views of Stuttgart, 8 s each, the camera turning once round (and once before, so that streets are loaded and shaders made):
  from above, down the street, night and rain, over the roofs, explosions. Frames a second, the slowest hundredth, scripts, drawing thread,
  graphics card, and what held it back. Points are ten times the geometric mean of the frame rates. Kept in `user://benchmarks/`, compared with the last one.
- **Best settings**: `Hardware.guess()` names a preset from the graphics card, cores, memory and screen. `Benchmark.search` measures it in the two
  heaviest views, goes up or down, then adds single settings of the next preset while there is time. Aim: 60 pictures a second, 30 where that is out of reach.
  Nothing changes before the player says so. Rain and snow are not touched. Where the system insists on the screen's rhythm (phones, some Macs) the work of
  processor and graphics card counts, not the time between two pictures. The very first start on a desktop uses the guess alone.
- **Tools** (Options > Graphics > Tools): profiler on the screen (F3: graph, then everything), recording into a CSV table (F4, `user://profiles/`), what every
  setting costs on this machine, and views of the renderer (light alone, overdraw, shadow map ...; Forward+ only).
  The parts of a frame are the `Prof.mark("...")` lines in `Main.advance`; a new system gets one after it. Without anybody looking they cost one comparison each.
- **Command line**: `godot --path godot -- benchmark preset=high out=/tmp/a.json` measures, writes and ends; also `benchmark=tune` and `benchmark=costs`.

## Films

Two films run in the game itself, both played by `scripts/game/cinema.gd`: a list of shots (length, camera path, who
moves, words), black bars, a song. The camera, tile loading, traffic and lamps follow the shot, not the player.

- **Intro** (`intro.gd`, about 23 s): once, before the first day of a new world. Roofs, the street with the best view and
  the most traffic, the phone booth, the player with the name of the world, then up to the game's own camera. The places are
  looked for in whatever town it is; a street without a view is left out. Any key, click or tap skips. Options > Game > Opening.
- **Trailer** (`showreel.gd`, 76 s): title menu > Trailer, desktop only, on the large Stuttgart map. Cut to the bars of the
  game's techno song (128 bpm). Order, lengths and words are in `shots()`. The song is 54 s long: at the underground the cut jumps back to its
  13th bar (`"song"` of a shot, in seconds), which gives a second breakdown (ragdolls) and a second drop (the tank). Settings, achievements and worlds stay as they were.

To record the trailer, on any computer with Godot 4.8 (with ffmpeg it becomes an .mp4):

```bash
tools/record-trailer.sh 1920x1080 60
```

It takes as long as it takes: no frame is dropped. The result is `build/trailer.mp4`. Stills of either film:
`godot --path godot res://tests/film.tscn -- film=trailer every=2 out=/tmp/still`.

## Flat camera, services by country, less glare

- **Camera angle** goes down to 10 degrees (Options, right stick, Page Up / Down, Alt + wheel, a finger). Below 34 degrees the tilted camera moves closer and is tied to the
  player instead of the road ahead (`_flat()` in `main.gd`). `_clear_way()` walks back from the player and stops in front of roofs, walls and hills; nearer than 5 m it rises instead.
  Below ground it never goes under 34 degrees. Vehicles and people are drawn up to 260 m away, not to the horizon. A mouse aimed at the sky aims at the horizon.
- **Liveries.** `tools/build-liveries.py` paints one sheet per country: police saloon, ambulance, cab and body of the fire engine. 14 countries and one for everywhere else;
  neighbours share (`scripts/game/livery.gd`, which also holds the lamps on the roof and the clothes of officers, medics and fire fighters). The country is the one in the map's manifest.
  Only the sheet of the map's country is loaded. Words, stripes and colours follow the country, crests and exact patterns of real services do not: on purpose.
- The scripts still give their people the jacket colours that say who they are; `OsmAgentView.set_livery()` turns them into the clothes. Libraries from before do not know it: then everything looks as it did.
- **Headlights.** In the rain the trailer's head-on shot was a white picture: headlights mirrored in the wet road are hundreds of times brighter than white, and the bloom spread that over everything.
  Now the bloom is capped (`glow_hdr_luminance_cap`), headlights shine about 40 % weaker, hardly mirror, and the halos are smaller. Only seen with Forward+, which is why the film made with the Compatibility renderer did not show it.

## No web build any more

- Dropped with 0.9.0, on request: export preset, library, CI job, publishing to Pages, the smoke test in Chromium and the code only a browser needed. Earlier sections still mention it.
- The three.js prototype in `web/` stays. `tools/bake-map.mjs` and `tools/bake-textures.mjs` use its code, and the tests its map data.

## Map data of our own, invented shops, keys, sizes, lights, graphics

- **Map server** (`server/map-server.mjs`, Node, no packages; set-up in `docs/map-server.md`): the game knows one address (`felony/map_server` in `project.godot`, or the field on the page NEW CITY).
  The server asks Overpass and Nominatim, public or its own, and keeps the answers. Since 1.13 the public servers are the fallback when it does not answer (see *A place on the map*).
  The question lives in `server/queries/<n>.txt`; `t_maker` compares it with what the generator wants. Changed the query in C++? New file, new number in `MapMaker.QUERY`; old games keep theirs.
- The third public server (maps.mail.ru) is no longer asked.
- **Kept answers**: `user://cache/`, 30 days, 200 MB. The same place twice costs one request.
- **16 cities come with the game** (`godot/cities/`, 14 MB, raw OSM extracts of 1 x 1 km without names of mappers or contact data). Built on the player's machine in seconds. `tools/fetch-cities.mjs` makes them.
- **Shop names** (`names.gd`): invented for shops, banks, filling stations, hospitals, stadiums and markets, the same at every visit. Real ones on request. The map packages keep the real names, so old worlds follow the setting.
  Streets, stations, stops, sights and police stations keep their names.
- **Keys** (`keys.gd`): every key and pad button can be changed, whoever had it gets the old one. Digits, Esc, sticks and triggers are fixed. Texts name the key in use. F no longer enters vehicles; it had two jobs.
- **Sizes**: interface 75 to 150 %, text 100 to 200 %.
- **Flashing lights off**: sirens shine steadily, no muzzle flash, dim explosions, slow blinking on the map. This lowers the risk, it is not a medical promise. Shaking camera has its own switch.
- **Graphics page** with LOW to ULTRA. Rain and snow are in none of the sets.

## People, third version

- **One skin instead of 16 parts.** `tools/build-people.py` shapes a body by smooth unions of solids (a distance field) and meshes it, three times: 18,000, 6,200 and 2,800 triangles.
  `OsmAgentView` writes 22 bones per person into a float texture, `shaders/person.gdshaderinc` bends the skin. One draw call per level of detail; the finest up to 11 m (5 m on phones), the middle up to 44 m.
- **Build**: fat, muscles, shoulders, men and women. Women's faces have a smaller chin and jaw and softer cheekbones. All of it in the vertex shader, from one mesh.
- **Faces**: 16 painted ones (`tools/paint-people.py`), 1536 px in all: lids, lashes, brows hair by hair, stubble, freckles, wrinkles, make-up. The iris is drawn in the shader, so people look around and blink.
- **Clothes**: 8 tops, 4 trousers, 4 sleeves with seams, folds, zips, buttons, knitting; skirts, coats, shorts, collars, hoods, backpacks; 7 hair cuts, beards, 5 kinds of hats; woollen hats when snow lies. Patterns still come from the shader.
- **Walking**: heel first, the foot stays where it is while the body passes over it, then rolls over the toes. Strides are longer at a run. Everyone swings their arms and stoops a little differently.
  Between two steps of the simulation (10 per second) the legs now move on as well.
- **Weight**: people lean into a start, a stop and a bend; knees give after a jump.
- **Hands**: fingers that close. Punches left and right, a bat held on the shoulder and swung with both hands, throwing, recoil. Weapons sit in the fist the picture shows.
- **Waiting**: pockets, a look at the watch, hands behind the back, scratching the head.
- A library from before this version draws no people: rebuild it. `tests/shot.tscn scene=people` lines them up.
- Not done: feet do not adapt to stairs and slopes.

## Industry, airports, motorway signs

- **Generator option `works`** (`core/src/gen/works.cpp`, `kit.h` with the basic solids). From OSM: chimneys, cooling towers, silos, tanks, gasometers, water towers, masts, cranes, pipelines, conveyors, substations, wind turbines, quays.
  Around them it adds what nobody maps: containers, quay cranes and barges on port areas, loading docks with trailers at warehouses, a glazed entrance, trolleys and a sign at supermarkets, saw-tooth roofs on factories. Halls get walls of steel sheets.
- **Airports** (`core/src/gen/airport.cpp`): runways with numbers, threshold, touchdown marks, edge, approach and glide path lights; taxiways with yellow lines and blue lights; aprons with stands, airliners and jet bridges; terminals, hangars, control tower, turning radar, windsock.
  Aircraft are scenery: they neither fly nor open. Runway numbers come from the mapped `ref` or the direction.
- **Motorway signs** (`core/src/gen/roadboards.cpp`, option `road_boards`; faces in `scripts/world/road_boards.gd`): announcements at 1000 and 500 m, beacons at 300, 200, 100 m, a board with arrows, a gantry over the lanes and the exit sign at the nose. Text from `destination`, `destination:ref`, `motorway_junction`;
  without them the first named street behind the exit. Colours and the word for exit per country. Only where one road splits into a road and a link. A board that would stand on a road or under a bridge is left out.
- **Guard rails** (`core/src/gen/guardrails.cpp`, option `guard_rails`): steel rails on posts along motorways and at slopes and outer bends of slip roads and fast country roads, ends lowered to the ground; between the carriageways a concrete wall if it is narrower than 3.2 m, else a rail for each side; marker posts every 50 m.
  A rail holds up to 75 km/h, the wall up to 120. First guesses. Pieces of 4 m, torn off one by one. Rails mapped in OSM look the same now. The flower troughs in the median of motorways are gone.
- **Motorways and country roads** (option `highways`): motorways are concrete slabs, 5 m to a lane, with tar in the joints, an asphalt hard shoulder of 2.75 m and wide edge lines. Roads outside of towns (`maxspeed` or `zone:traffic` say so) and slip roads get lighter, cleaner asphalt without the dirt of the city. Slip roads have rails on both sides.
- **Turning lanes** (option `turn_lanes`): where two roads part at an acute angle, the ground between them used to be cut in half, which took a piece out of the lane next to the exit. Now that road widens until the other one has left (`flare_profile`), and the tip between them is asphalt up to 4 m of width (`fork_tip`). Works the same in towns: in the middle of Stuttgart the spots where a lane has no road under its edge went from 745 to about 500, and most of the rest are bends and dead ends. The two Stuttgart maps are baked anew; worlds generated earlier keep the old corners until they are generated again.
- `scripts/world/works.gd`: lamps, smoke and turning parts. Warning lights shine steadily when flashing lights are off.
- **The question to OpenStreetMap has changed: `server/queries/2.txt`.** A map server needs the new file. The 16 cities that come with the game were fetched with the old one: motorway signs yes, chimneys and masts as far as they are mapped as buildings.
- Only worlds made from now on have any of this. `tests/works.osm` is a made-up town with a bit of everything; the airport was looked at with Stuttgart's.

## Stations and a kit for rooms

- **The kit** (`core/src/world/rooms.{h,cpp}`, `core/src/bind/rooms_gd.cpp`, `scripts/world/rooms.gd`): a plan is a list of slabs, floors with an outline, a height and a ceiling. Later slabs of a storey are painted over earlier ones. Where a slab meets nothing there is a wall, where it meets another there is an opening as high as both have in common, so doors, steps, platform edges and lintels are never modelled. Walls have one side: a camera above looks in.
- **What things look like** is in `assets/rooms.json`: looks (tiles, boards, herringbone, slabs, dirt), furniture (boxes and cylinders, what is solid, what gives light) and kinds of rooms (what stands along the walls, down the middle, in a grid). A new kind of room is an entry there, not code.
- **Light**: the lamps are worked out per corner when the rooms are built; the nearest 12 (4 without Forward+) are real spot lights, 4 of them with shadows.
- **Stations** (`scripts/world/metro.gd`): every mapped platform below ground gets a hall with its tracks, a level above with stairs down, and passages to the entrances. Layers lie 8 m apart. A platform takes the layer of the track beside it, because the map often disagrees with itself. Entrances and tracks without a platform get one.
- **Stairs in the street** (`core/src/gen/wells.cpp`): real holes, where a mapped entrance finds 6 x 3 m without road, house, tree or lamp. Below 2.2 m the same step goes on underground. Elsewhere the painted door and the button stay. Maps baked before have only doors.
- **Trains** stop at every platform for nine seconds. Get on with the button, get off at any station.
- **People** wait, stroll, get on, get off, and run when somebody shoots.
- While the player is below, nothing of the city is drawn.
- The plan is made and built on a thread while the map loads (1.5 s for central Stuttgart, 10 stations).

## Shadows of other cars

- Of all vehicles only the player's casts a real shadow now; the others keep the soft one under them, darker than before. **Options > Graphics > Shadows of traffic** brings them back; the set "ultra" has it on.
- Headlights of other cars never cast shadows. 48 of their lights cost 0.1 ms a frame on the processor.
- The larger part were people: their pools span the city, so each lamp with shadows drew everybody. Lamps now leave out who is far away, and hair, beards and collars cast nothing.
- Triangles in shadow passes, busiest street of Stuttgart: by day 1257 k -> 857 k, at night 1673 k -> 982 k. Measured without a graphics card, so not in frames per second.

## Rooms behind doors

- 13 ground floors: market, café, boutique, pharmacy, gun shop, bar, office, police precinct, clinic, bank, warehouse, workshop hall, flat. Each is a floor plan in `godot/assets/rooms.json`: a rectangle cut into rooms, and cut again (`scripts/world/house.gd`). Doors follow by themselves, to the corridor first. The place seeds the dice, so a door always leads to the same rooms.
- A new kind of house is an entry under `houses`; a new kind of room one under `kinds`: floor, wall, lamp, rules for furniture. No code.
- **What it costs:** nothing while nobody is inside. Rooms are made on entry (5-120 ms with software rendering in the way) and freed on leaving. Meanwhile streets, houses, plants and signs are not drawn.
- They lie 46 m under their own door, so map, route and save game stay what they were. A save made inside starts in front of the door.
- The clerk stands behind the counter, guests walk about, office people sit at desks. Shots make them run. A robbery is now that of the clerk one sees.
- **To buy:** offices (9,000-14,000) and warehouses (12,000-22,000) pay like the other firms. A warehouse of one's own within 400 m gives room for as many goods as a truck.
- **Missions:** a new step "get it from inside" (`fetch`), with guards and a case in the furthest room. In the endless jobs as "House Call", and in the mission editor.
- **Options > Rooms behind doors** turns it off; then everything is settled at the door as before. Missions open their door regardless.
- Rooms may be larger than the building around them. Only the door is taken from the map.
- **Surfaces** (`interior.gdshader`, `worn` per look in `rooms.json`: grain, blotches, scratches, relief): grain per board, chipped tiles, dirt in the joints, runs and bare spots on walls, bumps from the height. Lamps inside are dimmer in Forward+, or the bloom washes it out.
- Floors above the ground floor do not exist. Police wait outside.

## Draw distance and levels of detail

- **Options > Graphics:** draw distance (25-150 %, how far the city goes), traffic and things (30-200 %, how far people, vehicles, street furniture and plants are drawn), level of detail (low to ultra). The four presets set them; phones start with medium detail.
- **Vehicles, wheels, people, hair, clothes and bags** have up to four levels, chosen per object and frame by distance (`core/src/view/agent_view.cpp`). The levels are made by `tools/reduce-models.py` (Blender) and packed by `godot/tests/pack_lods.gd` into `assets/models/lods.res` (`docs/building.md`).
- **Street furniture** (benches, bins, lamps, signs, rails) is a mesh of its own per tile now, with levels made while the tile loads. Plants already had levels; they end at the set distance.
- People and vehicles outside the picture, whose shadow is outside too, are no longer sent to the graphics card. Before, everybody behind the camera was drawn in full.
- Triangles, busiest street of Stuttgart, tilted camera: 7,298 k -> 997 k a frame. From above: 1,339 k -> 657 k. Draw calls 410 -> 428 and 332 -> 261. Measured without a graphics card, so not in frames per second.

## Contracts and other made-up work

- The phone offers "Contracts and other work" after the first job: one of each trade, newly made up every time (`scripts/game/endless.gd`, `TRADES`). Every finished one makes the next harder and better paid.
- **Contract:** a named person in a jacket of a given colour, in the street (bonus without police) or in the furthest room of a house with guards, or one to be knocked down with fists or a bat only (bonus). Whoever sees a gun or hears a shot runs.
- **Wrecking:** crates, slot machines, printing presses or barrels, in the street or behind a door. Bat, bullets, fire, explosions and cars all work. Barrels answer. What is broken inside stays broken when one leaves and comes back.
- **Carrying:** papers out of one house and onto a counter in another; parcels to three to five counters against the clock; and the older kinds.
- **Muscle:** the older kinds with people who shoot.
- New steps `hit`, `smash` and `hand_in` (`scripts/game/marks.gd`), all in the mission editor too.
- Close to a target the marker is a slim ring, indoors always.
- Bodyguards are the same as in other missions. The target carries nothing and never shoots back.

## Buttons for values in the menus

- Every value has a button back and one on, always in the same place and as tall as the row; larger on touch screens. Before, the arrows showed on the chosen row only, and a click on the left one went forward.
- Held down, a button goes on by itself. Gauges fill the space between the buttons and can be pulled.

## Tougher vehicles

- Collisions do 40 % of the damage they did (`SOFT`, `DENT` and `bump()` in `scripts/game/classic.gd`), knocks below 5 m/s (18 km/h) none. Your car survives five head-on crashes at 100 km/h, before one, and a dozen at 50.
- One crash counts once. Before, scraping along a wall or being wedged cost damage in every step.
- Unchanged: shots, fire, explosions, trains, the tank, and how much ramming hurts someone who has to be stopped (chases, wanted drivers, armoured vans, "destroy the car").

## Less to draw, and no freeze after the start

- **Stations** are worked out in a thread (`Rooms.Plan.work`) and put up for 1.5 ms per frame (`Below._build`, `Plan.stand`). Before, all of them came in one frame, 2 to 3 s after the start of a city with an underground.
- **Tunnels**: both versions of the street shaders stay loaded (`Materials._kept`). Each way in and out of a tunnel read and compiled them again, 70 ms.
- **Shadows**: about half the triangles. What casts one has a twin that only lights see (`TrafficView._shade`, `shade_*` in the tiles), without the ink lines, which were worked on for every light and never seen. People cast theirs with a plain body of 1400 triangles, 350 from 33 m on, instead of up to 6200.
- **Traffic lights** are only drawn where the camera looks.
- **Distant buildings**: parapets, chimneys, air conditioning, steel stairs and fences are a mesh of their own (`trim`), whose faces are left out once they are narrower than two or three pixels (`thin_out` in `map_gd.cpp`). Walls and roofs were cheap already.
- Triangles in a busy street in Stuttgart, measured at 320 x 180:

  | Camera | Picture before | now | Shadows before | now |
  |---|---|---|---|---|
  | from above | 280 k | 208 k | 383 k | 173 k |
  | flat, 12 degrees | 587 k | 484 k | 497 k | 247 k |
- Longest frame while the stations go up: 34 ms, before 2.0 to 2.8 s.
- Not measured: frames per second, as there is no graphics card here.

## Ragdolls with weight and joints, and reeling

`core/src/world/ragdoll.cpp`, still 13 points and sticks, now at 180 Hz with 4 rounds each.

- **Weight** (`MASS`): each point is as heavy as its part of the body, so a hand no longer pulls a hip along. `THICK`: how far each point stays off the ground. Both follow Options > Size.
- **Joint limits** (`limit`): knees and elbows bend one way only, hips open about 30 degrees outward and 22 back, arms do not go through the back, hands not through the belly, the head stays on. The trunk gives a little. A broken limit is pushed back along its gradient, weighted by mass, so that no push or turn comes from nowhere.
- 3000 simulated falls (shot, hit at 30 and at 60 km/h): poses no person can lie in, before 79 to 99 %, now none. 17 instead of 5 to 8 microseconds per body and frame.
- **Reeling** (`balance`): someone hit may stay on their feet. The body is a pendulum over the supporting foot; when the point where it would come to a stop leaves the feet, a foot goes there. Muscles (`FIRM`) pull the points toward that pose and let go for a moment where it hurt. Out of reach, over an edge, after seven steps or when `feet` runs out, the legs give in and the ragdoll takes over from the very same points.

| Push against the body | Stay up |
|---|---|
| 0.5 m/s | 98 % |
| 1.0 m/s | 90 % |
| 1.5 m/s | 58 % |
| 2.0 m/s | 26 % |
| 5.0 m/s | 0 % |

- **Who reels** (`Classic.stagger`): pedestrians after the first punch (a second one within 7 s puts them down; the bat still needs only one), people nudged by a car below 4 m/s, those just outside of a blast, gang members who survive a hit. Someone hit by a light shot often takes a step or two before they drop (`_limp`); that does not change who gets up, which is nobody.
- A pedestrian keeps their place in the traffic meanwhile (`Walker.hold`) and walks on, faster than before. Replays show it too.
- `tests/people.tscn -- reel=1.0 [feet=0.7]` draws three blows, every column a sixth of a second later. Test: `reel`.

## Ragdoll test site

- Title screen > Ragdoll test site. `scripts/game/sandbox.gd` (`Game.sandbox`), started with `main.start({ "sandbox": true })`:
  no traffic, police, damage, jobs or achievements, nothing saved. In a city nothing of it runs.
- Ground: `maps/test-site.fmap`, made by `tools/make-test-site.mjs` (OSM file) and `tools/bake-map.mjs`; the two command
  lines stand at the top of the first one. Hidden from the list of cities.
- Dummies are `PedBody` like everyone, hit through the same ragdoll and balance; weapons know them as kind `dummy`.
- Tools (weapon keys, then fire): grab, shove (m/s), a car without a driver (km/h), blast, drop from 9 m, then all weapons.
  The duty key puts everyone back.
- Game menu > Test site: `PedBody.tune()` sets gravity, muscles, balance, joint limits and weights for all ragdolls
  (`Ragdoll::tune`); it is reset on leaving. Slow motion, and a skeleton view: joints, weight, and the circle where the
  weight would come to rest (green: the feet are near enough, red: a step is due).
- `PedBody.pull(joint, to)` carries someone by a joint, `bones()` returns the joints.
- Pictures: `tests/shot.tscn -- map=test-site sandbox=shove|car|blast|drop|grab speed=1.6 after=0.5 bones out=...`; test `sandbox`.

## Fist fights, getting up, boxes

- `weapons.gd` `_hit`: standing it is right, left, kick (`Person.move` 1, 2, 7), walking or running a push (6). The bat
  swings either way. `Classic.BLOWS`: how much a blow wears someone out, m/s, height. `Classic.stamina`: 4.2 to 5.8, by id;
  a punch is 1, a kick 1.5, the bat 2 (so the third one is the last), a push nothing. Worn off after `RECOVERS` s.
- Until then everyone who staggers and falls gets up again, also after a nudge by a slow car, the edge of a blast or a
  light shot at someone armed. Police on foot too: the last blow is the crime, those before are a brawl.
- `Ragdoll::rise()`: from the front onto hands and knees, from the back by sitting up; stages in `ragdoll.cpp` (`PRONE`,
  `SUPINE`), pulled there by the same muscles as when reeling, so a blow in between throws them down again.
  `PedBody.rise(map)`, then `step_reel` returns 3 until it returns 1.
- Boxes: `OsmLoose.put_box()`; `LooseSim::meet` lets them stack, `LooseSim::trip` lets bodies fall over and onto anything
  loose (benches in the city too). On foot the player pushes loose things along. Nobody can climb the boxes.
- Test site: a stack, a wall and low ones to trip over, stairs on the square (long and steep), dummies get up by themselves.
- Generator: stairs to a bridge fell with 6 % like a ramp and often ended in a wall. Now 50 % (`STAIRS` in `network.cpp`, with
  the option `earthworks`, so the comparison with the web edition still holds). Only maps made from now on have it.
- The kept ground of a map is recognised by the size of the package too: a map baked anew kept its old heights.
- Pictures: `tests/people.tscn -- moves|rise out=...`.

## Building without GitHub

- `tools/build.py` (libs, test, app, release, status): the same steps as `.github/workflows/build.yml`, on a computer of
  one's own; reads the versions of Godot, godot-cpp and the NDK from there. Commands in `building.md`.
- Every library carries a number of the C++ sources (`godot/core/source_id.py`), so a stale one is found and not shipped.
- `build_profile.json` had no effect so far: godot-cpp takes it from the environment only and says nothing. All 1069 classes
  were compiled for the eleven in use. If a class or method of godot-cpp is missing now, its name (or that of a
  class in its arguments) belongs into that file.
- Linux and Windows are built with Zig, on GitHub too. It leaves out what GCC does when a Linux library is unloaded; `SConstruct`
  adds that, or the program crashes at its end.

## Jewellers and the tutorial town

- Kind of place `jewel` (`places.gd`), at shops mapped as `shop=jewelry`; a city without gets one. Rooms `jeweller` in `rooms.json`.
- The showcases are not furniture but goods that break (`Marks.put_case`, kept apart from those of missions). `Indoors.looted()`: 1 or 2
  pieces of jewellery each into `Goods`, heat from 2.4 up to 4.4. The third one may be too much for the clerk (`Holdup.luck`). At night
  one breaks in: nobody there, alarm at once. After it the shop is shut like after a robbery. Traders buy jewellery and never sell it.
- `maps/musterstadt.fmap` comes from `tools/make-tutorial-map.mjs` (writes OSM data) and `bake-map.mjs`; the commands are at its head.
  The centre is a grid with a lane through every block; `row` deals out single houses of uneven width, and `LOOKS` their kinds.
  A front comes from the kind of house, its storeys and a hash of its number, so the script picks numbers that give the front
  wanted (never the same twice in a row). `building:colour` is not read; only colour names like `red` give the ridged red roofs.
  Shops tagged on a building open towards the next road, shops as points towards the wall nearest to them (the jewellers).
  To change the town, change the script. Title screen > Tutorial town goes on with the world there or makes one.
- Missions with `"map": "musterstadt"` exist only there, steps with `"spot": [x, y]` name a point of the map. Five of them stand between
  Rosa's lessons: underground, motorway, harbour, jeweller, helicopter. New for steps of the type `do`: `below`, `metro`, `boat`, `fly`,
  `height`, `gold`, `fence`. "Go" no longer counts from underground.
- Test `town`: every place the missions name exists, each of them can be started and ended. Nobody has played them yet.

## Construction sites, crossings, car parks and seven more

One switch for all of it: option `sites` (`--sites 0` of the bake tool). An example of each stands in Musterstadt.

- `gen/sites.cpp`: scaffolding with stairs one can climb, shells, diggers; level crossings (`gates` in `objects.json`, `crossings.gd`). Trains
  do not brake for road traffic, trams do. `gen/carpark.cpp`: multi-storey car parks with ramps, for `building=parking` that is a rectangle.
- `gen/town.cpp`: café terraces (at most 260 per map, chairs are seats for the guests, all of it loose), taxi ranks (`amenity=taxi`,
  otherwise at stations), car washes (`amenity=car_wash`, otherwise beside filling stations), allotments, campsites, pools.
- Noise barriers in `gen/guardrails.cpp`: along motorways where houses stand within 80 m, and where mapped (`wall=noise_barrier`).
  Found on the way: edges stored against the traffic had their hard shoulder treated as the median, so rails there were wrong.
- `scripts/game/town.gd`: hiding (`huts`; the heat cools as if unseen, one officer in three looks inside, all of them if they saw the player go
  in), washing (one star, not more often than every 90 s), rides from a rank to the marker, the job, home or a garage.
- `scripts/world/escalator.gd`: the first flight of every platform is a pair of escalators (`Metro.escalators`), the second one stays stairs.
- Bundled cities other than Musterstadt were not baked again, so they have none of this yet. The question to
  OpenStreetMap has changed: a map server needs `server/queries/3.txt`.
- Test `sites`. Not played by anybody.

## Getting in and out

`E` no longer swaps a person for a car within one frame. `Boarding` (`scripts/player/boarding.gd`) takes the player over for
one to three seconds, step by step: round the vehicle to the door, open, sit down, shut. Who pushes a direction meanwhile
calls it off. What follows (crime, engine, the player's car) is settled at the end by `main._get_in`, as before.

- **Somebody in there:** the car leaves the traffic at once and brakes. With a gun in hand the player aims, shouts, opens the
  door, and the driver sits there with their hands up; without one it goes straight to the collar. Then they are pulled out,
  stumble, and run (`Witness.runs`). Nobody dies of it. Interrupted (hit, arrested, changed their mind), the driver gets away.
- **Doors** are cut out of the sculpted bodies in the shader, no new models: `doors.gdshaderinc` drops the piece, the same body
  is drawn once more with only that piece, turned on its hinge. The numbers stand twice, there and in `DOORS` in
  `core/src/view/shapes.cpp`. The code travels in the instance value of the indicator. An open door shows floor, seats and
  dashboard as plain boxes. Buses and trams have leaves that slide.
- **Two wheels:** a leg over the saddle. **Tanks, boats, helicopters:** a jump over the edge; they have no doors.
- **Underground:** the doors open on the side of the platform, one walks in and out. Trams in the street wait with open doors.
  Coaches of long trains have no sculpted body and therefore no opening.
- **The cut** (`scripts/ui/shutter.gd`): a circle closes round the player and opens on the other side, for doors into
  buildings, lifts and sewers. On open stairs it gets darker towards the step where the level changes, and light again behind it.
- Tests go through all of this at once unless they set `Game.boarding.live` or `Game.shutter.live`. Test `boarding`; pictures:
  `tests/steps.tscn` (`do=in|gun|pull|out|shove|metro|alight|cut`).
- **The macOS library in `godot/bin` is older than this.** Until it is built again one gets in as before, at once.

## Vehicle damage

- `Damage` (`scripts/game/damage.gd`) decides what breaks, `CarBody.dents`, `glass` and `torn` (three packed integers in `agents.h`) keep it, `AgentView::vehicle` and `shaders/doors.gdshaderinc` draw it. It is looks only: hit points stay with `Classic`.
- **Dents**: eight places round the body, three levels each. The vertex shader pushes the sheet metal in with noise, the outline pass does the same, the fragment shader gives it edges and scratches the paint. A smashed corner has no headlamp.
- **Panels**: bonnet, both front doors, boot or tailgate, both bumpers. Each is shut, loose or gone. A loose one is cut out of the body and drawn again on its hinge, as with the opening doors; it flutters with speed. A lost one flies off as a body with `only` set and lies in the road for a while.
- **Glass**: the windscreen cracks, then goes; rear and side windows go at once, by crash, bullet or blast.
- Contact points come from `Crash.strike`; for walls and poles, the point of the outline that goes ahead. One crash counts once: only its hardest blow within 0.6 s.
- The garage repairs it, the "mend" cheat does so once the vehicle is whole, the saved game keeps it, the buyer of stolen cars pays up to 30 % less.
- A library from before has none of it; the scripts check for `CarBody.panel`.
- `tests/steps.tscn do=dent dents= glass= torn=` takes pictures all round.

## Explosions, muzzle flashes, snow

- **Explosion**: a short flash instead of a white picture (it was cut off at the ground, too), a wave in the air, a fireball that rises, smoke with ash in it that frays as it thins, clods, embers that stay in the air. New particle kinds `SHOCK` and `EMBER`; still one draw call.
- **Guns**: the muzzle flash is half the size and stays below what the bloom picks up by day.
- **Snow on the ground**: three kinds take turns, namely powder, ridges laid by the wind and an icy crust in plates; blue in the hollows, bare patches where the wind took it. All in `weather.gdshaderinc`.
- **Tracks**: `SnowTracks` (`scripts/world/snow_tracks.gd`). Screen space was the first idea; it forgets what leaves the picture and what a lamp post hides. So it is a map seen from above, 64 m round the player (48 m on phones), a `SubViewport` that is never cleared: only new stamps are drawn (`snow_stamp.gdshader`: shoe, tyre with tread, body, crater), red is how deep, green what was pushed up. The map wraps at its edges, squares are wiped as they come into reach. It costs one small draw per frame and one texture read per pixel of snow.
- Everybody within 34 m leaves them: walkers, police, cyclists, cars, tanks, whoever falls over. They fade in about four minutes, faster while it snows. Not kept in the saved game. One map for all levels, so prints under a bridge also show on it.

## Churches and pyramid roofs

- `core/src/gen/churches.cpp`, option `churches` (off for the comparison with the web edition; `bake-map.mjs --churches 0`). It needs `joined_buildings`.
- **An outline becomes a church.** Most maps know one polygon. `plan_church` measures how wide it is along its length and takes it apart: nave, transept, aisles with a clerestory above 15.5 m of width, a tower at the front (two for a cathedral), a turret on the ridge for a chapel. The front is the end away from the narrow one, else the west. The parts are houses like all others, `masonry.cpp` unites them.
- **On the walls**: what is left to see of them (`WallBit`) gets arched windows with tracery and leaded glass that glows at night, buttresses, flying buttresses over aisles, portals with steps, a rose, friezes, copings, pinnacles, belfries with louvres, clocks, and a cross or a cock on top. Three styles: Gothic, Romanesque, Baroque, from `building:architecture`, else from the id. Brick only in the north.
- **Mapped parts** (`building:part`) keep their shapes and heights and are dressed as well. If they cover less than 60 % of the outline, the rest is built too: the Stiftskirche used to be two towers without a church.
- **Roofs**: onions, domes, cones and spires are real ones now (they were flat-sided pyramids). Pyramids have as many sides as the house. Square houses and towers get one now and then where the map says nothing (`Spec.tent`).
- Stone, brick, slates, copper, doors and glass are drawn by the shader from metres (`masonry()` in `surface.gdshaderinc`); no new textures. They add 1 MB to the 47 MB of Stuttgart.
- Not done: interiors, mosques, synagogues and temples (still plain houses), apses that the outline does not have. Worlds generated earlier keep their old churches until they are made again.
- The three maps that ship with the game are baked anew, so Stuttgart also has the building sites, car parks and so on that came after its last bake.

## Land beyond the edge

- `scripts/world/outskirts.gd` (`World.outskirts`): a ring of 1.9 km around the map, four strips and four corners. The border is measured at load (height, water, streets that leave, how built-up the last 70 m are); a thread makes meshes and instances while the game starts. Nothing is stored in the map package, so every map has it, old ones too.
- Next to the border the land has the height of the ground there, further out an evened-out one plus noise hills (`HILLS`). Streets run on for 760 m, water to the horizon. Suburbs in blocks of 60 m where the city was dense, otherwise fields and woods (`outskirts.gdshader`, `outskirts_things.gdshader`). Trees up to 150 m out are those of the town in their simple shape, the rest are blobs of 48 triangles.
- At most 40 draw calls, frustum-culled per side, hidden when the border is behind the haze, below ground, in rooms and in the semantic view. No shadows. Whatever is closer than 34 m to the camera dissolves, so nothing out there hides the player.
- **The border** (`PlayerBody.keep_in`, 4 m before the end) holds the player on foot, in vehicles, in the air and after a fall; a note says why, at most every 45 s. Without ground right at the edge one stays at one's height instead of falling 60 m.
- Traffic still appears and leaves at the border, as before.
- Pictures: `tests/shot.tscn` with `noland` leaves it out.

## Clothes for the weather

- `World.air()`: degrees C from latitude, day, hour, rain and snow. `AgentView::air` takes it, `AgentView::dress` decides per person, who feels up to 4 degrees more or less than that: hot from 23, mild from 15, cool, cold below 7.
- The decision is kept per person (`felt`) while they are in sight and for a second after, so that nobody changes in view.
- New looks without new meshes or textures: quilted jackets (seams in `person.gdshader`), gloves, tights, scarves, boots, winter colours. Flags in the third number of the texel `LOOKS + 8`.
- The player keeps the colour of their jacket: a T-shirt from 24 degrees, gloves below 4, a scarf below 6, a hat below 2. Services have short sleeves in the heat.
- `tests/people.tscn -- air=-8` and `tests/shot.tscn -- air=-8` fix the temperature.
- Libraries without `set_air` (macOS until they are built again) dress people as before.

## Polish, stage 1: impact

- `scripts/ui/impact.gd` (`Game.impact`): hit-stop and slow motion scale the time that `main._process` hands to `advance()`; the tests call that directly and see neither. The physics is untouched, only its clock.
- Marks come from `Weapons.strike` and `_hit`, arcs from `Classic.hurt_player` when it is told where the blow came from. Damage per frame (fire, drowning) is ignored below 1.5.
- Rumble listens to `Bus.heard`, so every new loud sound can be added to one table. Phones need `permissions/vibrate`.
- Low health: `drain` in `screen.gdshader`, a low-pass filter on the bus "World". Options > Comfort: WEIGHT OF BLOWS, RUMBLE.
- Vigilante and ambulance: every job done adds 15 s to the next ones, at most 90 s.

## Polish, stage 2: sky

- `scripts/world/sky.gd` (`SkyDome`) and `shaders/sky.gdshader`: a ball round the camera, drawn only while the upper edge of the picture is above the horizon. From straight above it costs nothing. At the horizon it is exactly the fog colour, so the city still fades into it.
- Clouds by day of the year, thicker in rain and snow. The moon has the phase of the day; it hangs lower than its light comes from, or nobody would see it.
- Low sun: `Environment.fog_sun_scatter`, and shafts in `screen.gdshader` (18 samples, only while the sun is near the picture).
- Options > Graphics: SKY. Shadows of the clouds are left out for now.

## Polish, stage 3: habits

- `errand()` in `agents.h` gives a person something to do while walking, from the id: phone, cigarette, shopping bags, coffee. The arms are posed in `pose_of` (ragdoll.cpp), the things in the hand drawn by `agent_view.cpp`.
- `PedBody.stop_for(secs, aim, yaw)` holds a walker where they are, turned to something, and lets them go on afterwards. `scripts/game/habits.gd` (`Game.habits`) uses it: a crowd that films, pairs that talk, a look into a shop window. A scare ends it. Older libraries without `stop_for` simply skip all that.
- A near miss over 5 m/s: `dodge()` starts a leap to the side, `OsmTraffic.missed()` tells who, and they shake a fist.
- Wipers and drops live in `body.gdshader`, the elbow out of the window in `agent_view.cpp` (above 21 degrees, dry); those cars have both front windows down, told by an eighth more in CUSTOM.x (`v_down`), breath in `Effects.breath()` (below 5).
- The paper bags have a mesh of their own, the pool "carrier" (older libraries do not know it and draw none).
- Pictures: `people.tscn habits=1`, `shot.tscn scene=people eye=3.4,-0.8,1.5,0.85,45`, `shot.tscn scene=cars` with `weather=storm` or `air=27`.

## Polish, stage 4: interface

- `scripts/ui/signs.gd` (`Signs`): button and key symbols as letters of a font drawn at run time (private use, from U+F0000), so they work in any label, note or dialog. Xbox, PlayStation and Nintendo faces by the controller's name; keys show what is printed on this keyboard. Every font with its own `fallbacks` must list `Signs.font()`, the shop signs and road boards included: they share the files. All of them on one sheet: `tests/signs.tscn`.
- `scripts/ui/wheel.gd` (`hud.wheel`): the button for the next weapon held for 0.22 s opens it, a short press works as before. Mouse, right stick or finger points; the game runs at 12 % meanwhile.
- `scripts/ui/tally.gd` (`Game.tally`): time, hits and damage of a job, and a bonus of 15 % (quick), 10 % (at least 5 shots, 60 % of them hits) and 10 % (no damage). Not for lessons, shifts, races, rampages and turf wars.
- Loading: `StartMenu._draw_load`, the world's own picture or one of `assets/loading`, and `TIPS`. The picture of a world is 480 x 300 now, taken without the edges where the display is; old small ones are still read.
- Pictures: `shot.tscn` with `menu=load`, `menu=worlds`, `wheel=shotgun`, `tally=pad|key`.

## Christmas decorations, winter trees, aerials

- `scripts/world/festive.gd` (`Festive`): cells of 48 m around the view, one planned per frame, a MultiMesh per kind of thing (`festive_meshes.gd`), halos in `festive_glow.gdshader`. Shops, lamps, cafés, benches, parks, garlands over streets and footways from wall to wall, one big tree per square of 150 m. What is knocked down takes its decoration along (`fell`). Only while the Christmas switch is on.
- `OsmMap.add_post()` makes the big tree solid, `near_rail()` keeps it off the tracks. With older libraries it has no collision.
- Bare crowns: `brush()` in `plant.gdshader` draws thin twigs where the leaves were, fewer with the distance.
- Bark (`bark()` in the same shader): ridges, plates of the plane, marks and scars of the birch, bands of the cherry. It closes round the trunk; COLOR.r of the wood says how many units that is (`plants.cpp`).
- `core/src/view/aerials.cpp`: what stands on the roofs, made at run time from the walls of a tile and the walking grid, so existing worlds have it too. Television aerials on the ridges of homes, dishes, cell masts on flat roofs from 11 m, at most one lattice tower per tile from 15 m. Masts and towers are solid, and stay 15 m away from parked helicopters. Shown by `Fronts` up to 420 m. Older libraries show none.
- Pictures: `shot.tscn` with `xmas doy=358 hour=17`, and `roofs` (prints where the masts are).

## Handling

- `PlayerBody._corner()`: the player's vehicle has a budget of grip (`HOLD` times `grip` of `SPECS`, less on wet or snowy roads). What the wheels ask for beyond it widens the curve: about 9 m of radius at 30 km/h, 30 m at 75, 60 m at 115. Before, a car took 6 g.
- `swing`: braking in a curve (foot or hand, from 22 km/h on, fully from 60) unloads the rear, which comes round, up to about 37 degrees. Steering against it or leaving the brake catches it. Riders of two wheels get a third of it. `SWING` is the one number to turn.
- Police, rivals and medics still drive by the old rules: their driving knows its speeds.
- Pictures: `shot.tscn` with `skid=30 secs=1` brakes hard to the left at 30 m/s; `nosky` switches the sky off.

## A better tank, and the trailer's last scene

- **Tank** (`tools/models/tank.py`, `shaders/tank.gdshader`): modelled hull and turret (4,860 and 3,216 triangles) in place of stacked boxes,
  nine rolling wheels a side, track links that run with the distance driven, camouflage from noise, worn edges, mud, rust, lamps, wreck,
  snow and rain like every other vehicle. Two new pools, `body_tank_hull` and `body_tank_turret`. Collision, cannon and handling are as
  before. A library without the pools goes on drawing the boxes. `python3 tools/build-models.py --shapes` rebuilds only the meshes.
- **Trailer, last scene** (`showreel.gd`, `_end`): the old spot had become the foot of a bridge ramp when ramps got their embankments. It
  now plays on a level street, takes its height from the ground, and keeps traffic away. The other scenes were looked through: all level.
- **Pictures of buttons in texts** (`signs.gd`): after a change of the window's size the font still held a handle that the engine had
  freed (`FontFile.clear_cache`). Only its sizes are dropped now, those of outlined text included. The pictures were drawn all the same, but this is what stopped the CI build of 0.14.0 on `main`.

## Sound space and the first start

- **Acoustics** (`scripts/game/acoustics.gd`): buses Outside (vehicles, weather, phone) -> World -> Space -> Master. Reverb by place: tunnel, station, sewer,
  small and large rooms. Indoors the street stays audible behind a low-pass filter; rooms lie 46 m under the map, so what is up there is moved down for the ear.
  Under water everything goes dull, the radio too. Effects that do nothing are switched off.
- **Passing cars:** the pitch shift was there before; it is twice as strong now, and the vehicle that rushes past closest and fastest gets the sound of its air (the recording `roll`).
- **Chase music** (`chase_music.gd`): from two stars on, louder and brighter with each, held back when the police have lost sight. Silent while the car radio plays
  music and in films. Until there are songs in `assets/radio/chase` it borrows those of Warehouse Radio.
- **Switches:** Options > Sound: chase music, all effects, echo, muffled sound, passing cars.
- **First start** (`StartMenu.ask_first`): language, brightness with three cars to judge it by, size of text with a sample, controls. Setting `setup`;
  whoever has settings already is not asked. Leaving the page with Escape counts as an answer.
- Measured at the mixer: the tail of a bang is 10 to 13 dB louder in tunnels and stations, the street 10 dB quieter through a wall. How it sounds, only ears can tell.

## Junctions as one meets them

- OpenStreetMap has a node wherever two centre lines meet. Two streets with separate carriageways make four nodes, turning lanes and gaps in a median more. The
  generator built a junction for each, so patches overlapped, scraps of paving stayed in the middle and corners cut into each other. `core/src/gen/junctions.cpp`
  now puts nodes together when nothing would be left of the street between them (less than 3 m, at most 28 m long, the whole at most 48 m wide), before heights
  and surfaces are made. Generator option `merged_junctions`, on in the game, off in the comparison with the web edition; `bake-map.mjs --junctions 0`.
- **Not touched:** tunnels, bridges, motorways, roundabouts, steep pieces, islands with a street on each side, long pieces with a crossing.
- The swallowed pieces stay in the graph as `inner` edges: they still count as street for trees, lamps and pavements, and say which arm leads to which
  (`Junction::reach`), so nobody turns into a one-way street.
- `solve_merged()` gives the arms their order and corners: round kerbs, a nose where a median ends, a bend from cut to cut elsewhere. Pavements follow round the bend.
- Dead ends of driveways that would hardly stick out of the pavement are left out.
- Measured on Stuttgart, Berlin, Munich and Tuebingen: 1,211 junctions became 885, the time to generate did not change, lanes that lead nowhere fell from 300 to 162.
- **Known:** 10 of 194 merged junctions still have an outline that crosses itself, nearly all at big interchanges. They are filled, but edges can look odd. The lines that cars
  follow leave the asphalt a little more often than before (0.2 to 0.4 % of their points instead of 0.1 to 0.2 %).
- Worlds that exist already keep their old junctions; generate them again to get the new ones. The shipped maps were baked again.

## Where streets, pavements and crossings meet

- Streets, footpaths and crossings are made one by one and knew little of each other. `core/src/gen/pavements.cpp` goes over them once all exist
  (generator option `clean_streets`, on in the game, off in the comparison with the web edition; `bake-map.mjs --clean 0`):
  - **Pavements, paths and kerbs end at the asphalt,** with a new kerb along the cut.
  - **Crossings** are painted on asphalt only. Between two carriageways there is paving to wait on, and the piece from the street to the footpath is paved.
  - **Kerbs are lowered** at crossings, from about 12 cm to 2 cm over 1.3 m.
- `network.cpp`: mapped pavements that would lie on a street step aside, by 3 m at most.
- `generator.cpp`: a change of width takes about five times its size instead of twice (12 m at most, less on short pieces). What is left of a street between two
  junctions (under 5 m) gets their surface, without lines.
- **Roundabouts** are round: the ring follows a circle through the mapped nodes. Guessed pavements go all around the outside or not at all, never into the middle
  or on the islands of the arms. Rings that nobody tagged are found by their shape (`untagged_rings`): a closed loop of one-way streets, nearly a circle, no sharp
  corner, no street through the middle. Who gives way still depends on the tag, as such rings often have traffic lights. Looked at in Karlsruhe: the ring at
  Ludwig-Erhard-Allee (untagged), Maybachstrasse, Fiduciastrasse and Rondellplatz (tagged).
- **Karlsruhe** is one of the cities that come with the game: Oststadt and part of the Suedstadt, 1 x 1 km around 49.0073, 8.4190.
- **Cost:** 0.2 to 0.6 s for all of the Stuttgart map (1.9 km across), of about 30 s.
- **Not done:** the ten self-crossing outlines at big interchanges, guide lines across big junctions, fewer tyre marks on them, lowered kerbs at driveways.

## Trailer: the land behind the town, a lane of its own for the camera

- **The land beyond the map was missing in the opening shot.** It was only shown near the border, as far as the haze reaches. The haze of the gritty look ends at 520 m but lets a
  quarter through, so the bare edge of the town stood against the sky; in a helicopter as well. Now the land is always there when the haze is thin. A shot of a film can also
  ask for clearer air (`"clear"`, `World.clear_air`); the opening does.
- **A taxi drove into the camera** at 11 s: the camera stood in the next lane. It is on the line between the two now, and no traffic vehicle touches the lens in any film.
- **Less glare** where not all headlights are real lights (Compatibility and Mobile renderers): painted beams and headlights are weaker, the road stays readable.
- `tests/film.gd every=0` with `--fixed-fps` renders a range of the film picture by picture, so that a trailer can be made in pieces side by side.

## Police cars that arrive

They stood or crept about half the time. The way was planned for a point: it squeezed past posts, gave up after 30,000 steps, and then
the car drove straight at the player and into the house between them.

- `NavGrid::car_path` (C++): a search for cars. Keeps clear of walls and posts, takes a longer way over a slalom, knows beforehand which
  areas hang together, and leads to the nearest place a car can get to. 0.1 ms, 95 % under 3 ms. `car_clear`, `car_joined` go with it.
  `path` stays as it was: people use it, and the parity check compares it.
- `Classic._drive`: slows down for the next bend, cuts a corner only with room for it, backs up before the wall and not after it, keeps
  a plan for 4 s while it still works. Gangs and other pursuers drive the same way.
- Police cars start facing the way they have to go, and not in streets that are cut off from the player.
- 16 chases of 40 s, before and after: slow or standing 55 % -> 25 % of the time in Stuttgart, 53 % -> 18 % in Musterstadt; about twice as many
  cars get there. **The police are harder to lose now.** If it is too much: number of cars in `Classic.level()`, first distance in `_spawn_unit()`.
- An older library (macOS, until it is built again) knows only the old way; the driving is better there too.

## Festivals

One at a time, a string: `Seasons.ORDER` (newyear, carnival, easter, midsummer, fair, halloween, thanks, xmas), "" on ordinary days.
Setting `event`: `auto` (by the calendar), `none`, or one of them. The page FESTIVALS is in the title menu and in the game menu, and switches at once.

- `scripts/world/seasons.gd`: dates (Easter by Gauss; the fair in Germany, Austria and Switzerland, Thanksgiving in the USA), the day of the year the light
  and the leaves take it for, the weather it likes. A map without a country counts as "anywhere".
- `scripts/world/festive.gd`: what is put up. `THEMES` says which piece goes where; the shapes are in `festive_meshes.gd` and made when first needed. Christmas has its own way through the code, as before.
- `scripts/game/feast.gd`: what there is to do, the rockets, the confetti. Rockets are aimed at a place the camera sees, in front of the first wall.
- Costumes: `Costume` and `costume_of` in `core/src/traffic/agents.h`, drawn in `core/src/view/agent_view.cpp`. **A library from before this (macOS until it is built again) shows everything but the costumes.**
- Pictures: `tests/shot.tscn -- event=halloween hour=18.7`, `tests/people.tscn -- event=carnival`.
- Not placed under roofs any more: the big tree of a square, and whatever stands there now.
- Quitting right after a world was loaded crashed: the land behind the town was still being made. It waits now.

## The clock

Options > Game. `day_minutes`: how long a day takes in minutes (24: a second is a minute, as before; 0: the clock stands still). `real_time`: hour and weekday of the computer.

- `World.set_clock`, `system_hour`, `pass_time`. With `real_time` nothing else turns the clock: `set_hour` and `animate_to` do nothing, bus and taxi take no time, sleeping only ends the day (one option instead of two).
- The sun goes by the hour shown, as before, which is solar time: in summer time sunset in the game is about an hour early compared with the window.
- The number of the day keeps counting by itself; it goes up at midnight and by sleeping. A new date does not begin a festival while playing, only at the next start.
- Films and the benchmark have their own clock.

## Counting missions

`Story.count` goes up with every "Mission complete": story, lessons, contracts, own missions. The menu used to show `told()`, the 19 of the main story alone, so it stayed at 0 for whoever began with Rosa's lessons. `told()` is still what the achievement asks.
`Game.jobs.done` holds everything that was paid; what is left without the missions is shown as odd jobs. Older worlds are recounted when they are loaded (`recount`): story and lessons by name, contracts by `Endless.level`. Own missions played before are lost to it.

## What a car turns round

`x`, `y` of a vehicle is its middle, and the middle used to follow the curve: the tail swung out like a forklift's. Now the speed in `PlayerBody._drive` is that of the rear axle.
It rolls where it points, and the nose swings round it (`pivot()`: how far behind the middle, `rear` in `SPECS` where it is not half the wheelbase). Tanks and boats still turn round the middle, and so does a car in the air.
The camera holds on to the same axle, or it would look like the old way all the same. Police and other scripted drivers use the same code. Traffic in C++ has always had a front and a rear point. `rolls = false` is for the comparison with the web edition.

## Tyres, clouds, feet

- `scripts/game/skids.gd`: strips of rubber from wheel to wheel position, written once and faded in `skid.gdshader`. The player's when the car slides, on the handbrake and when braking hard; the police leave them when they brake hard. Less in the wet, none in snow, earth on lawns. Smoke and the sound `skid.wav` were there before; long slides smoke more now.
- Cloud shadows: `sunlit()` in `shaders/light.gdshaderinc`, called by `SKY_LIGHT`, so every surface with sky light has them. It dims `ALBEDO`, which only the engine's own lights see, and gives the sky's share back. Needs `ALBEDO` set before `SKY_LIGHT`. Same drift and cover as the sky, not the same clouds. None at night, with a low sun, under a closed sky or underground. The setting `cloud_shadows` is off on phones and in the two lower presets.
- Feet: `AgentView::plant` in C++ asks the walk grid for the height under each foot, lowers the hips to the lower one, bends the knees and tilts the shoes on slopes (not on steps, those are level). Near people only. **A library from before this has flat feet and nothing else wrong.**

## Another try

A mission that fails asks once whether to go on: from the last checkpoint, from the beginning, or not at all. `Story._point` keeps a copy of the job before each step, but not in the air, on a train, underground, or while the rest still needs a car won earlier (`deliver`) or gold. `retry` puts the player there, healthy and not wanted, with at least the ammunition of that moment. Odd jobs, races and shifts do not ask. Nothing of it is kept in the save.

## Crash reports

`scripts/game/black_box.gd`. While the game runs there is `user://running.json`, renewed every 15 s; ending properly removes it. If it is still there at the next start, the last log and what the file says become a text in `user://reports/` (five are kept) and the menu offers to open a filled-in issue on GitHub (`felony/report_page`), copy it or read it. **Nothing is sent by the game.** Home folder, user and computer name are taken out.
A crash in C++ has its backtrace in the log, with addresses instead of names in exported games, and the GDScript lines below it. Ending the game with the task manager counts as well. Phones: going to the background removes the file, because the system ends such apps without a word.
Options > Graphics > Tools > Report a problem does the same for a game that still runs. Not while testing, filming or measuring (any argument after `--`).

## Controllers in menus

Godot 4.8 has no controller button for `ui_accept` and `ui_cancel`, so menus ask `Keys.yes()` and `Keys.no()` (A and B, or swapped by the setting `swap_ab`).
Menu, city map, photo mode and benchmark use them. By position: the lower button is A, whatever is printed on it. New screens should do the same.

## Multiplayer

Stages 0 and 1 of [multiplayer-plan.md](multiplayer-plan.md) are built: opening a session through Steam, joining, seeing each other on foot and in vehicles, ramming, chat, list of players. Steam is the only way in; Android has no multiplayer.

- `scripts/net/wire.gd` is Steam, `packets.gd` every message, `session.gd` who is here and what they may do (`Game.session`, null when alone), `others.gd` the other players on this screen. `scripts/ui/chat.gd` is the chat.
- `python3 tools/build.py steam` fetches GodotSteam 4.24 into `godot/addons/godotsteam` (not in the repository). Without it everything else works and the menu says why. App ID: `felony/steam_app` in `project.godot`, 0 for Valve's test number.
- **One city.** The host's traffic runs in circles round every player. `OsmFeed` (C++, `net_feed.cpp`) packs what is within 250 m of a guest ten times a second, near things more often than far ones; the guest's `OsmTraffic` is a mirror that thinks nothing and shows it. `OsmGhosts` holds what belongs to another player: their police, gangs, burning people.
- **`shared.gd`** carries what happens: taken out of the traffic, fallen, shot, burst, burnt, broken. Whoever shoots decides whether it hit, the owner takes the damage off. The host checks and passes on.
- **`squad.gd`**: the host's list decides who is with whom. Down is not out for 20 s if a mate is within reach. **`together.gd`**: the job runs on the leader's machine, the others get step, places and time.
- **Friendly or open** is chosen before the session. Friendly is the default: players cannot hurt each other.
- **Old libraries** (macOS until they are built again) say so in the menu and do everything else as before.
- Measured: a guest's picture of the traffic is 0.8 m off on average, at 60 ms delay and 5 % loss.
- The tests `net` and `company` do without Steam. `company` starts two whole games (`tests/two.tscn`) with 60 ms delay each way and 5 % loss.
- Parked vehicles are known by where the city put them, not by counting: a slow computer may find fewer berths for boats.
- **Not verified:** real Steam. It takes two computers with two accounts that are friends. Both need the plugin and the same version of the game.

## Pictures for the shop

`tools/make-store-art.py` takes them (`godot/tests/art.gd`, staged like the trailer) and puts the name on; results and sizes in [store](store/README.md). By the way: the bat is round now, and ramps are boards instead of a black hole (their plain material got no light from the sky).

## Horns, sirens, drinks

- **Horn** (`Habits.honked`, called by `Sound.horn`, so trams and impatient drivers count too): whoever is in the way within 26 m hurries out of it, half of the others within 18 m look, after the third time in 8 s some shake a fist.
- **Sirens** (`TrafficSim::give_way`, C++): vehicles ahead move to the kerb as far as there is room (`bike_lat` knows about parked cars) and stop, the inner lane moves the other way, oncoming traffic slows down, crossing traffic waits at its line. After 9 s they lose patience and drive on. A siren that stands counts as none. Works for police, ambulances, fire engines and the player's own.
- **Drinks** (`Tipsy`): bars, pubs, clubs, restaurants, cafés. Two minutes from the last glass, up to four glasses. Walking and steering drift, the picture doubles (`screen.gdshader`), running ends on the ground now and then. Options > shaking camera off keeps the picture still. Sleep, hospital and cell sober up. Bars that are not for sale are a new kind of place, `bar`, placed last so that nothing else moved.

## The long story and the scanner

- `docs/story-script.md` is the script for people, `godot/story/story.json` what the game plays, `docs/story.md` its printout (`node tools/story-doc.mjs`). 60 missions, about 640 spoken lines, English and German.
- `cast.gd`: people of the story in person (steps `meet`, `ride`, `scan`), their talks as films (`cinema.gd`); with police about or without room for a camera the same lines go to the dialog box. A passenger walks to the car; if that takes too long, they get in anyway.
- `scanner.gd`: the survey view (key `scan`, C; picture: `survey` in `screen.gdshader`). `FROM` says which mission hands out what. After "Deleted" everything is gone and cameras ignore Mika; "Campaign Trail" brings it back; the ending `ending_law` takes it away for good. Not in multiplayer, everything at once in the sandbox.
- Steps: `hack` (n control boxes, view on, use key), `scan` (somebody among passers-by), `blind: true` (no arrow, only directions), `wave: true` (lights ahead turn green), `kit: ["signals"]` lends a power for one step.
- C++: `OsmTraffic.force_signals` and `junctions`. Libraries without them only lack the traffic lights; macOS and Android need a rebuild for those.
- The key of the semantic view is F5 now, C is the survey view.
- Not played by a person yet: lengths, difficulty, distances.

## Developer mode and the first other era

- **Developer mode** (Options > Graphics > Tools, `Settings.dev`, off): whatever is not finished asks for it before it shows. Eras and multiplayer do so (`_company()` in `start_menu.gd`). Multiplayer comes out once it has worked over real Steam and the game has its own App ID.
- **Eras**: a file `eras/<id>.json`, read by `Era`. The shape is made by the generator (`core/src/gen/era.cpp`: storeys on top, pipes, light strips, screens, bridges between houses above 12 m) and kept in its own package, whose name ends with the id. The skin is put on in `World.load_map()`. Table of the keys: [eras-plan.md](eras-plan.md).
- **2089** is the first one. Cars float half a metre up when somebody is in them and sit on the ground otherwise; the wheels lie flat as rotors. Bicycles, motorcycles, trams and the tank stay as they are.
- **Today is untouched.** 600 m of Karlsruhe and New York come out of the generator byte for byte as before; surfaces and daylight have a test.
- What hangs on walls in `era.cpp` has no back and no outline: with the camera inside a house one looks out through its walls, and pipes would stand in the way.
- Stuttgart's map data is in `cities/` now, because the ready-made package cannot be turned into another time.
- Open: the story still speaks of phones and petrol, the sounds are today's, low hover cars drive like cars with wheels. Frame rate in 2089 was not measured on a real graphics card.

## Not verified: needs a real machine

Everything so far ran in a container without a graphics card. In this order:

0. **Cost of the gritty look.** Contact shadows, mirrors on wet streets and the view into cars were only seen in software rendering. If the frame rate drops:
   Options > Graphics > Soft corners, Reflections, Style, in this order.
   **Cost of the older surfaces.** Up to six texture reads per pixel instead of one or two. Options > Graphics > Textures > Plain takes the relief off.
   The sculpted bodies have about 3,000 triangles each, and big smoke covers a lot of the screen; neither was measured on a GPU.
1. **Frame rate and look on a real GPU**, Forward+ on `stuttgart`, day, night, rain and snow. Night first: with all lamps real it costs the most
   (Options > Graphics > Lamps > Nearest is the way out). Compare side by side with
   `web/play.html` (serve `web/` with any static server). The colour grade of the Compatibility renderer was
   matched by eye in software rendering.
   Drive through a tunnel as well: does the picture stutter at the portal?
2. **Balance of the open world:** what things pay and cost, how fast heat rises in a robbery, how often roadblocks come. Then the older ones: crash strength and spin, how far bodies fly, weapon damage, mission difficulty and time limits. All
   numbers are first guesses (`crash.gd`, `weapons.gd` `LIST`, `story.json`). Then mouse aim, turning circle, camera. The numbers equal the original; only a person can say more.
3. **Gamepad:** `godot/scripts/player/gamepad.gd` was only checked for its logic. **On Android** (handhelds such as the AYN Thor) as well: are sticks, triggers and
   D-pad where they should be? Godot maps them, nobody has held one yet.
4. **A phone:** install the APK, look at frame rate, memory, touch layout, the back button, the time to build a 600 m map.
5. **Windows and macOS builds** were exported, never seen on a screen. CI starts the Windows one without a window. macOS builds are not notarised, so the first start needs a right click and Open.

## Known gaps

- Ragdolls do not collide with other bodies, and only hands with their own trunk.
- No selection of a rectangle on a map; places are squares around a point.
- Engines, voices and music are synthesised; no one with ears has judged the mix yet. Real recordings can replace any file (`docs/building.md`). What is missing, where, and where to get it: `docs/audio-plan.md`, as a table with links and texts to speak: `docs/audio-cues.xlsx`. `Sound` plays `<name>_2`, `_3` ... at random, drops the synthetic version once there is a recording, and loops loops by itself.
- The macOS library in `godot/bin/` is built on a Mac and committed with the Mac release; CI has nothing for macOS any more (`docs/build-and-release.md`).

## For the next session

Everything is on the branch `claude/blissful-mendel-yly3xq`. Start with:

```bash
godot --headless --path godot res://tests/tests.tscn
```

It should end with `0 failed`. Then open the editor, press F5 and go through the list above.

## Second trailer: the story

(Changed since, see "The story trailer, partly drawn".) `story_trailer.gd`, 88 s, 21 shots, on the large Stuttgart map. Title menu > Trailer now asks which one: the city (`showreel.gd`) or the story.

- **First half**, to the synthesizers of the night station (104 bpm): the city that runs on a map, Mika, the scanner over people instead of parcels, a street that is deleted (the lamps go
  out), the ambulance that does not come, Viktor, Thal, and Mika's number. **Second half**, to the guitars of the rock station (168 bpm): Mira calls, then lights, barrier, engines and
  eraser one after the other, Krall on the telephone, one street through four seasons, an explosion, the crew, the question, the name over New Year's Eve. Rosa has the last word.
- Every line somebody says is a line of the story, word for word (`t_film` checks that), so recorded voices will fit here too. Until then they are subtitles.
- Order and lengths (in bars) are in `shots()`. New in `Cinema`: `song` may change the song or stop it, `survey` shows the scanner's picture, `signs` hangs its signs in it, `black` leaves nothing but the words.
- To record: `tools/record-trailer.sh 1920x1080 60 story.mp4 story`. Stills: `res://tests/film.tscn -- film=story every=1 out=/tmp/still`.
- **Found on the way:** with the Compatibility and Mobile renderers the lamps the scanner had switched off got their painted light back at once. They stay dark now.

## Smooth cars, doors, wipers, snow on the roofs

- **Jitter of cars.** Four causes: positions went in straight lines between the ten steps a second of the traffic (now a curve, `Body::course` in `agents.h`, `AgentView::vehicle`);
  the test for "turned round" did not know that +180 and -180 degrees are the same, so a car heading west jumped a frame; the nose dived with another spring the moment a road was not
  exactly level; and the rails of the trailers followed every bump of the ground (`Rail.put` takes the mean of 10 m). Lane shifts also end softly.
  In the shots measured again: pitch steps from up to 3.5 to under 0.2 degrees a frame, the jumps of up to 27 cm are gone.
- **Doors in rooms** (`House._hang`): hung after the furniture. A door opens into the room, not the corridor, on whichever of four ways hits no wall, no other door, no way through and nobody
  at a desk; if none is free there is only the frame. The frame no longer shares a plane with the wall.
- **Wipers** (`body.gdshader`): also in snow. Who drives has clear glass all round, with a little snow at the foot of the windscreen; parked cars stay covered. New shader global `wx_fall`.
- **Pitched roofs** (`overhang()` in `buildings.cpp`): reach 0.55 m over gables and up to 0.7 m over the eaves, never above the ridge or over a neighbour, with a board as edge. In snow
  (`billow()` in `surface.gdshaderinc`) they rise by 24 cm under a soft cushion with a rounded lip; the tiles show faintly, with thin patches, melt streaks and soot.
  Only for packages with `roofs` in the manifest: cities built before keep their old roofs until they are built again. The three maps that ship with pitched roofs are baked anew.

## Lifts up tall buildings

- `gen/lifts.cpp` (generator option `lifts`, on in the game, off in the comparison with the web edition; `bake-map.mjs --lifts 0`): on buildings with a flat roof from 12 m up, a **service lift**:
  mast, ties, cage at the foot, a sill over the parapet, a light on top. Where stairs lead up already only from 30 m on. It stands away from the street if it can, never before the door of a
  shop. Shells on building sites get a yellow **hoist**. A third kind, `cradle`, is a **work platform** on two ropes from beams on the roof. About 80 of them in the small Stuttgart, 27 in Musterstadt.
- `scripts/game/lifts.gd` moves them. E at the foot or on the roof; the cabin comes by itself when somebody waits, sets off when the door is shut and lets one out at the end. Up and down keys turn it round, or
  steer the platform. By day somebody works on platforms and hoists. A shift on a platform: six dirty panes, 15 each, 60 on top if it is quick.
- `objects.json`: `lifts` (kind, x, y, h, top, yaw away from the wall, roof, in), and an entry of kind `lift` in `stairs`, so that planters, lawns, helicopters and hidden packages know the way up. Balconies keep
  off. Cities built before have none until they are built again.
- Saved on the way up, one starts again at the foot.
- Test `sites`. In multiplayer (developer mode) everybody sees their own cabins; others seem to float up the wall.

## The same number, built again

`RENEW` in the root: `1.0.0 2 linux windows` replaces what the releases of 1.0.0 for these two hold, once, when it reaches `main` (`docs/building.md`). Tried with a stand-in for `gh`, not yet for real.

## Tyre tracks on grass

`scripts/game/ruts.gd`, `shaders/rut.gdshader`: strips like those of the rubber (`Skids`), but for wheels that merely roll. Dry grass is pressed flat for 5 minutes; rain, slipping wheels and weight
turn it into mud with the pattern of the tyre, for up to 8. What the wheels have picked up comes off on the road within 13 to 22 m. All cars within 60 m, bicycles and the tank; one draw call of at most
5000 strips (1600 on phones), the oldest goes first. Not in snow, there it is `SnowTracks`. Needs no new library and no new map. Test `again`.

## The first start, with pictures

After language, brightness and text come two more pages: **camera** (from above, tilted, turning) and **controls** (mouse, turn). Each choice is a card with a picture of the game, a name and a sentence.
The camera's three pictures show the same car at the same moment; the menu draws its heading and north on top. The controls' two cards share one picture, with the player's own keys drawn on it.
Phones get the camera only, as there is nothing to choose for the fingers; with a controller the page says that it is for keyboard and mouse. Nobody who answered before is asked again:
Options > Game > Compare in pictures shows the same pages. Row kind `cards` in `StartMenu`; pictures in `assets/guide`, made by `tests/shot.tscn` with `guide=` (the call stands above `_guide`). Test `first`.

## Faces, hair and hands

- **Bones**: 28 instead of 22. Each hand has an index finger with its own end and a thumb, so people point, hold a trigger and make a fist. `OsmAgentView.people_row()` says how wide the texture of people is.
  Libraries built before this draw **no people**: build macOS and Android again (`docs/building.md`).
- **Meshes** (`tools/build-people.py`): a new head (lids, wings of the nose, lips, ears; no strong cheekbones or jaws), fingers with joints and nails, a neater collar. `body_hero` (58,000 triangles) is
  drawn for the player and the story within 11 m and for others within 5 m (5 and 2 m on phones); everyone else has the 22,000 or less.
- **Hair**: strands carved into the mesh, new cuts `swept`, `slick`, `afro`, `bangs`, `rim`, also moustache, long beard, glasses, headphones, flat cap, hard hat, head scarf. Scarves round the neck are gone.
- **Faces** (`tools/paint-people.py`): shadows with an edge and ink creases, less of it on women; 16 more cells for the story. Passers-by differ in jaw, nose, length and cheeks (looks row 11).
- **Expressions** (looks row 12; `jaw`, `smile`, `brow` of `Skeleton`): mouths move when people talk, phone and shout, brows go down when they aim or fight.
- **The story** has looks: `looks` of a character in `story.json`, in the words of the lists in `Cast` (face, cut, hair, skin, eyes, top, legs, cap, has, under, neck, fat).
- **Poses**: two hands at a pistol, finger at the trigger, support hand at a rifle, a phone at the ear rather than in it, breathing shoulders, looser hands when walking.
- Portraits: `tests/people.tscn` with `close=cast` or `close=-1,30120`, also `face=`, `aim=`, `fov=`, `up=`, `round=1`, `strip=1`.

## Sculpted people: Blender, folds, threads

- **Heads and hands** are sculpted by `tools/sculpt-people.py` (Blender as a Python module, no window): eyeballs in sockets with lids and a fold above, nose with wings, a rim and a shell of the ear, pads, tendons, knuckles, lines of the
  palm. 480,000 triangles, reduced by Blender to 13,000 for a head (most of them at eyes, nose and mouth); what got lost is baked into `people_bumps.webp`. `body_hero` has about 39,000 triangles instead of 58,000.
- **Folds**: the same tool lays a shirt and trousers, a little too large, over the body as a cloth simulation (30 frames, held at neck, belt, cuffs and ankles) and bakes how they fall. Bare skin has none, wool and fleece less.
- **Threads** (`tools/weave-fabrics.py`): jersey, chunky knit, twill, plain weave, herringbone, fleece, ripstop and leather, modelled yarn by yarn, as an array of normal maps with depth. Which piece is made of what: `stuff` in
  `person.gdshader`. Patterns (stripes, tartan) go round the body now, not through it like the grain through wood.
- **Bones**: 31 instead of 28. The belly bends between pelvis and ribs, the pelvis goes a little with the thighs (sitting people have a round back), the lower half of a forearm turns half as far as the hand, the collarbone rises with
  the arm. **Libraries built before this draw people wrong**: build macOS and Android again (`docs/building.md`).
- **Chin and throat** no longer meet: half of a nod happens in the neck and takes the head forward, the head sits 13 mm higher, the collar 6 mm lower, the end of the body's neck stays inside. Who looks aside tips the head a little.
- The fine form is only on `body_hero` (near the camera, player and story first); threads are on all levels and fade with distance.

## Barbershops

- **Doors**: every hairdresser of the map (`shop=hairdresser`, sign `HAIR`) can be a place now, up to 16 a city and at least one; a striped pole climbs beside each of their signs (`shaders/barber_pole.gdshader`).
- **Inside** (`barber`, `washing` in `assets/rooms.json`): chairs before mirrors, basins behind, somebody in a chair and somebody behind it with scissors.
- **At the counter**: 12 cuts, 8 colours, 4 beards. `Places.hair` keeps them with the save; `Cast.looks` hands them to the library as the looks of person -1, so no new library is needed. Below 1 degree the beanie goes on top.
  A cut or a colour counts like new clothes for the police, once in a chase; a beard does not.
- **Names** (`Names.PUNS`, `HAIR`): 40 German and 32 English puns. A hairdresser never carries a family name, one without a name on the map gets a pun too, and no pun comes twice in a city before all were used.
  With real names switched on they keep their own, which are often no better.
- Pictures: `tests/shot.tscn` with `scene=inside house=barber`, and `hair=long,b98f55,beard` for the player.
- `part.gdshader` (hair, hats, wheels) now converts the light of the sky in the OpenGL renderer as all others do: in the shade such parts were nearly black there. Forward+ is unchanged.

## Fewer triangles

- **Measured** with `godot/tests/triangles.tscn`: the views of the benchmark held still, every group of nodes taken out once; what is missing then is what it costs, ink lines and shadows included. `out=` takes pictures instead.
- Small map of Stuttgart, preset "high", thousands of triangles, picture + shadows:

  | View | before | now | |
  |---|---|---|---|
  | from above | 351 + 367 | 197 + 299 | -31 % |
  | down the street | 1,569 + 527 | 983 + 291 | -39 % |
  | night and rain | 1,777 + 509 | 1,162 + 275 | -37 % |
  | over the roofs | 1,690 + 788 | 1,009 + 480 | -40 % |
  | down the street at Christmas | 1,972 + 568 | 1,177 + 317 | -41 % |
- Draw calls: 260, 780, 770, 1,020 and 820; before 260, 720, 720, 950 and 740. More of them, as the blocks are smaller.
- **Land beyond the map**: squares of 480 m instead of quarters, and plain trees from 560 m on.
- **Facades**: sills, pipes, flower boxes, steps of fire escapes and garden chairs are a mesh of their own (`small` in `fronts.cpp`), drawn up to 75 m, with shadows up to 25 m. Needs the new library; with an older one everything stays in one.
- **Decoration of the seasons**: simpler shapes from 48 m on (`FestiveMeshes.one(kind, true)`: a few wide twigs for many slim ones), none of the trifles beyond 100 m.
- **Shadows of people**: bodies of 1,000 and 300 triangles instead of 2,800 and 1,400.
- **Light below lamps, shop signs**: by blocks of the city, so what is behind the camera is left out; cones need a quarter of the triangles, nobody can tell. **Speed cameras** end at 300 m, tail lights are plain boxes from 11 m on.
- **Hair, hats, collars, bodies**: `tools/reduce-models.py` lets Blender take out what cannot be seen: a quarter is left of hair, 1 to 2 mm off at worst where it was checked; half of the body for close by. `people.res` is half as large. At the same number of
  triangles Blender stays three to five times closer to the shape than Godot's own reduction, which made the levels before. Seams of the paint are kept, so bus, cab and tank have simpler levels at last.
- `body_hero`, trees and furniture of rooms are as they were.
- Not measured: frames per second, as there is no graphics card here.

## Car alarms

- About every second parked car or van has one (`godot/scripts/game/alarms.gd`), always the same ones. Another vehicle runs into it (from 1 m/s on) or somebody opens its door: ten seconds of horn and headlamps, indicators and tail lamps.
  It goes on while the thief drives. Whoever got in once has the key. Off in case of a wreck.
- The lamps are `CarBody.hazard`; with an older library it only beeps. Without "flashing lights" in the options they stay lit instead.
- The car alarm of the scanner is the same now, and works on every parked car.
- The sound is the horn that was there, a little higher or lower per car.

## Rain and snow in the light

- **At night** drops and flakes are as bright as the light of the sky makes them, no longer brighter than the houses behind them. By day nothing changed.
- **Lamps, headlights, tail lights, sirens and explosions** light them (`shaders/drops_light.gdshaderinc`): once per drop, in the vertex shader, with the colour, cone and falloff of the light itself. Brighter against the light than with it. No shadows: a lamp also shines on drops behind a wall.
  `CityLights.around` picks the nearest lights within 70 m, 32 at most (12 with the light renderer); the furthest fade, so none pops in.
- **Between them** fall 60,000 more drops or 40,000 more flakes, smaller, and seen only where a lamp shines. They are drawn at night only and not with the light renderer (`_sparks` in `world.gd`).
- Shape, speed and number of the drops that were there are the same.
- Not measured: what it costs on a graphics card.

## Vehicles from close by

- **Shape**: `Shape.fine` lofts every body as a net of 28,000 triangles per half with rounded edges; `tools/models/refine.py` lets Blender thin it out to where it bends. As many triangles as before, but 0.9 mm off the fine shape instead of 1.9
  on average, and 4 mm instead of 27 in the worst hundredth (estate). Normals come from the fine shape.
- **Seams of the paint** are cut into the mesh as lines. Before they ran in steps along the triangles, through headlamps and tail lamps.
- **Relief** (`bodies_relief.webp`): gaps between panels, lamps, grilles, handles, seals and number plates stand out or lie deeper; drawn with the same strokes as the paint (`mm=` in `sheets.py`). Only with "fine" textures.
- **Wheels**: five pairs of spokes, a brake disc with its calliper, rounder tyres. **Wheel arches** have an edge and no holes.
- **Triangles** close by: cars 3,022 to 4,682 (before 3,024 to 5,276), chrome bumpers and mirrors of the old cars a third of what they were. Wheels 944 and 790 (before 602 and 646).
  A modern car with its wheels has about 20 % more than before, an old one about 3 % less.
- **For the distance** the bodies keep the rows and columns of the net that matter most (`refine.coarse`): taking out edges tore them apart below 400 triangles. About 1,300, 700 and 340; the farthest has 60 to 100 more than before.
- The tank is as it was.

## The scanner in the hand

Version 1.1.0.

- **Open it** with Backspace or F1, Select on a controller, or the App button on the touch screen; the key can be changed. The game waits, except in a session. `godot/scripts/ui/handset.gd`; upright on most screens, sideways on low ones.
- **Pages**: city map, missions, messages, contacts, newspaper, survey view, quick settings, cheats, skills. Map and newspaper are the ones that were there; closing them leads back into the hand.
- **Missions**: the job that runs with its steps so far, a button to its place on the map, calls that wait, what standing is missing for others, and what is done. Every mission has a `brief` in `story.json`, two sentences that give nothing away. `summary` stays what the script needs, spoilers included.
- **Messages** (`game/inbox.gd`): whatever is said in the dialog box or in a scene, 40 lines per person, kept with the world. Worlds from before start with none.
- **Contacts**: whoever has called or been heard, with a `card` from `story.json`, and the five factions' opinions.
- **Quick settings** apply to this city only and are kept with it. **Season** is new (`World.set_season`): it moves the date, so sun, leaves, clothes, birds and the weather's habits follow. Choosing one ends a festival. Not in a session: the others would have another season.
- **South of the equator** leaves, birds and snow now follow the southern year. They used to have Stuttgart's.
- **Skills** is a placeholder: what the scanner can do already, and four empty fields marked "later".
- Tested: pages in three window sizes, saving, German. Not tested: a real controller and a real phone.

## What pulls at what

- `tools/mechanics-graph.html`, one file, opens in any browser: 22 core mechanics, the tensions between them and what feeds what, by strength. A click shows one of them alone; "loose ends" lists what has few links or costs only.
- The data are two lists at the top of its script. The strengths are a judgement, not a measurement. Skills are in it as a proposal, switched off at first.

## MercatorOS, and four styles to choose from

- What runs on the scanner has a name: **MercatorOS**, by Datum, version 15.95. Gerardus Mercator was the first to call a book of maps an atlas; it came out in 1595. The name and a sign (`Handset.mark`) stand on the first page and on the city map. After "campaign trail", when Mira has built a new scanner, it reads "own build, not on the Atlas".
- Long words on the tiles of the first page shrink instead of being cut off.
- `docs/ui-styles.html`: drafts. Four styles (Meridian, Sector, Telemetry, Sheet) for main menu, options, MercatorOS and the display while playing. Fonts in it are under the SIL Open Font License. All four were built afterwards, see below.

## Five themes

- Options > Theme, and page 2 of the first start: **Street** (the look so far), **Meridian** (hairlines, no boxes), **Sector** (cut corners, petrol and amber, tiles), **Telemetry** (windows, fixed-width letters, numbered choices), **Map sheet** (ink on light paper). The menu changes at once, so the page is its own preview. The setting is `theme`.
- A theme covers main menu, all pages behind it, MercatorOS, the city map and the display while playing: objective, money, heat, health, weapon, small map, dialog, choices, weapon wheel, tally, chat, touch buttons. The small map is round in Street and Meridian and square in the others.
- In a window of at least 850 x 500 the first page of MercatorOS is laid out as a whole, with a map that shows where you are. Smaller windows and Street keep the tiles below each other.
- `scripts/ui/look.gd` holds colours, letters, shapes and casing. Controls that draw themselves ask it; labels and boxes are dressed once (`Look.ink`, `Look.clothe`) and change with the rest. `Grit` is the fixed look of films, trailers and key signs and does not change with the theme.
- Meridian, Telemetry and Map sheet use small letters. The menu texts are stored in capitals, so `Look.say` finds the small ones; German nouns, names and exceptions are in `lang/case.json`. **A new menu text with a German noun needs that noun there**, or it comes out in lower case.
- Comic pop-ups and achievement cards keep their own look in every theme.
- Left out of the drafts: the tabs of Sector and the list of sections beside the options. The menu keeps its pages.
- The front page now fits all its entries at 720 lines. "Quit" was one scroll away before.
- New letters: Barlow Condensed, JetBrains Mono, Archivo, all SIL Open Font License, texts in `assets/fonts/ui`. Preview pictures: `assets/guide/theme_*.webp`.
- Test: `only=themes`.

## Dark deco: the story on comic pages

- Three drafts were made (`tools/deco-drafts.mjs`). Built is "Blood Sky" for the pictures, with boxes, colours and lettering of "Two Inks": red `#c81814`, bone `#f2ead8`, ink `#07060a`; League Gothic for titles and comic words, Barlow Condensed for text.
- `scripts/ui/pages.gd` (`ComicPages`) is our own engine, no Dialogic. It takes lines as the story has them and lays out pages by itself: calm grids, slanted rows, torn edges in missions that go wrong. An upright window gets rows, three at most. Nothing is baked: boxes follow language and text size.
- On pages: the opening call, every talk in person, answers to a choice, the ending of a mission, a title page for every act and one for each ending. **Not** on pages: lines while driving or fighting, side jobs, own missions, anything with police behind you or in a session. Those stay in the dialog box.
- Options > Story scenes: comic, film (the talks as before), dialog box. Who had switched films off gets the dialog box.
- Any key or a tap: the next panel, then the next page. Escape, B or "Skip": all of it. The city stands still and silent meanwhile. The panels appear at reading speed.
- Rain, smoke, neon and lightning move over still pictures (`shaders/comic_air.gdshader`). Lightning and flicker obey the switch for flashing lights.
- `story/comic.json` says for each of the 60 missions where it plays, which mood and which object, and holds the narration: a red box at the start of calls and talks, three on every act's title page. A new story mission needs an entry there and German texts.
- `node tools/make-comic.mjs [part of a name]` draws all pictures (`assets/comic`) and the portraits (`assets/faces`) from `tools/deco-people.mjs` and `tools/deco-places.mjs`. It replaces `make-faces.mjs`.
- Restyled with it: comic words, wasted, busted, mission titles, achievement cards.
- Not restyled: city, menus, themes, films and trailers.
- Test: `only=pages`. Not tested: a real phone, a real controller.
- `VERSION` is 1.2.0: merging releases Android, Linux and Windows. macOS is built locally.

## Noir, and a prologue

- A sixth theme, **Noir**: Map sheet in negative. Black ground, bone letters, red for what matters, the inks of the comic. The street behind the main menu is printed in red. It shares every shape with Map sheet: `Look.kind` is "sheet" for both, `Look.id` tells them apart. Ask `kind` for shapes and `id` for light or dark.
- A **prologue** on seven comic pages (ten on an upright screen), the same for every city: the Atlas, the streets missing from it, Mika's job, Rosa, Kessler, Dex, Inspector Brandt, the ringing phone. It comes before the opening film of a new world, which then shows that phone in the player's own town.
- Options > Game > Opening: comic and film, comic, film, none. It was a switch for the film; off stays off. Read it again: main menu > Trailer > Prologue.
- Laid out by hand in `story/comic.json` under `prologue`; `ComicPages._prologue` builds it. Its music is that of the opening film.
- Test: `only=themes,pages`.

## Vehicles that backed up for ever

- Whoever drives to a goal behind them (armoured van, police, rivals) backs up to turn round. With a wall or a car behind, they kept trying for ever. Now they pull forward with the wheel turned and try again (`Classic._drive`).
- 180 armoured vans in the test town: 6 never left before, none now. The test `money` failed in CI now and then because of it.

## The comic, drawn like a cartoon

- People: flat colours, one tone of shadow (`shade`), an ink line around everything (`inked`). New faces, bodies in profile, backs in colour instead of black cut-outs. The black figure with a red edge is left for lightning and for people nobody may recognise.
- Places: `quad` airbrushes every large plane towards the light of the place (`SUN`). Skies are gradients with long soft clouds in red, violet, blue or dawn (`SKIES`, `OF`); red has the most of them. Towers have ribs, a lit side and few windows.
- The people far away wear colours and have faces, Mika the orange jacket (`s-self`).
- 24 fps while pages are open (`ComicPages.FPS`), never more than the setting; the menu on top keeps its own pace. Rain falls at about a third of its speed.
- Two in profile keep a little distance.
- Draw all of it again: `node tools/make-comic.mjs`. Test: `only=pages`.

## Straight lines, and a comic that does not glide

- People are cut from straight lines: `sharp` in `tools/deco-people.mjs` leaves a fifth of every rounding while a person is drawn. Heads look a little to the left, so there is a jaw to see; men have wide ones, thick necks and broad shoulders. The game mirrors a face so that it looks at whoever it talks to.
- A neck stands in its collar: it is drawn over the back of the clothes and under shirt, lapels and collar, with the shadow of the jaw on it. A collar from the side narrows into the lapel; one of even width looks like a scarf.
- Nothing glides: `ComicPages.held` keeps every pose, eight a second. Panels, words, rain, smoke, neon and grain follow it; people and cameras change theirs less often. Lightning does not wait.
- Developer mode, Options > Graphics > Tools > **Comic picture**: brightness, contrast, saturation, warmth, dark corners, grain, speed of the rain, poses a second, frame limit, with a page of the prologue behind it. **F6** while a sequence runs opens the same beside its page; F6 or Escape closes it and the sequence goes on. `Settings.COMIC` has the defaults, `comic_grade.gdshader` the picture; it is only drawn if something differs. Words are left alone.
- Test: `only=pages,german`.
- `VERSION` is 1.2.1: merging releases Android, Linux and Windows. macOS is built locally.

## Out of the dark

- A comic sequence begins and ends in black (`Veil`, `veil.gdshader`): the city sinks for 1.3 s, 0.4 s of nothing, then the first picture comes up for 2.4 s, its lights first and red as embers. The end is the same backwards: 2 s down, 1.6 s for the city.
- The city stands still until it can be seen again. Words begin when the picture can be made out. Skipping fades as well; skipping twice does not. One sequence after another stays in the dark between them. The settings page has no fade.
- Test: `only=pages`.

## Tutorial, story, sandbox

- **New game** asks for one of three: the tutorial (Musterstadt and its lessons), the story in a city of your choice, or a sandbox without a story. `Game.mode` is `learn`, `story` or `free`, kept in the head of the world; worlds from before have none and keep everything.
- A story is played without cheats until one of its ends was seen once, in any world (`Feats.told`, kept with the achievements). A sandbox has the cheats of the achievements you have, and a scanner that can do everything from the start.
- Whoever finished the lessons is spared them in later stories.
- Test: `only=modes`.

## Dry stone

- Pavements have deep, dark joints, tilted slabs, pits and grit (`tools/paint`), and next to no shine when dry (`dull` in `surface.gdshaderinc`: roughness 0.9 and up). Relief shows from the height one usually looks from. Wet ground is unchanged.

## Edges one can trust

- **Handrails stop people.** The grid knows steel stairs only as cells of a metre, so `WalkGrid::railing` follows the line they were planned along. Open where roof or street go on level. Holds on 99 of 100 flights.
- **Underground entrances** block a vehicle up to the height of their parapet, not up to the sky. Shapes near a hole in the ground stand on its edge now; they had no ground and blocked at every height.
- A shallow tunnel no longer stops what drives on the ground above it.
- **Footpaths come down soon** from a bridge: 12 % instead of 6 % (`FOOTPATH` in `network.cpp`), except where they cross a street, or its two carriageways would drift apart. Raised path edges over 45 cm: about half as many in the small Stuttgart.
- **Fences of building sites** step back to the kerb and stay off streets that run through the site.
- The last two need a new map. The shipped ones are new; worlds already made keep theirs.
- Checked along every lane of the small Stuttgart, the tutorial town and half of the large Stuttgart, old map against new: nothing new stands on a road. What is left: kerb corners of 15 cm at some junctions, and a 27 cm step between two carriageways of one ramp.
- Looked for and not found in Stuttgart and Musterstadt: colliders without anything drawn at them, water under grass, trains or cars reaching through the ground.
- Test: `only=edges`. The macOS libraries have to be built again: the C++ has changed.

## Doubts

- The story additions ([story-additions.md](story-additions.md)) are in: about 60 lines, a decision about Walter Blank, a tape from 1998, a second variant for both endings.
- **Lines may have a condition**: `[who, text, when]`, `when` being `n>5`, `n<6`, `flag`, `!flag`, several with commas (`Story.holds`). `Story.live` leaves out what is not said in this run; it works for calls, talks, rides, answers and ends.
- **Friction** (`Story.friction`) is that n: refusals and everything delivered on paper, less a third of the streets erased. Most of it follows from the missions done, so older worlds have it as well. Only `noes` and `tidied` are saved. About 5 for who does what is needed, 14 to 17 for who does it all by hand. It is never shown before the last question.
- The eraser asks for three seconds. No answer is a no, and counts once per mission.
- The scanner shows how sure it is once Emil has turned up, `Felony 61 %  ± 4`, up to `± 40`, where the number starts to jump. Mika has a sign too.
- Between missions 32 and 48 the city corrects what was right (`Story.ODDITIES`), in the dialog box and the newspaper.
- A ride with `"whole": true` ends when everything is said, if need be with the engine off.
- On the comic pages of a talk, whoever is not there is drawn where they always are: Rosa does not leave her chair before the end.
- Touch: buttons under a question make room for it. On upright phones they used to lie on top of the answers.
- Test: `only=doubts,story,pages,german`.
- `VERSION` is 1.3.0: merging releases Android, Linux and Windows. macOS is built locally.

## The story trailer, partly drawn

- **People are drawn, the city is played.** Seven of the 22 shots are comic pages now, 29 of 90 seconds: Mika, Thal, Viktor, the 212, Mira's call, Krall, Rosa with the tape. Lights, barriers, eraser, chase, roofs, seasons and the drive at midnight stay in 3D.
- New in 3D: the names come back near the end. `± 4` becomes `± 40`, and the numbers begin to jump. "Are you sure?" has got its second sentence. Walter Blank and the endings are not in it.
- A shot with `page` is drawn (`Cinema`): `panels` as in the prologue of `comic.json`, `cuts` with the second at which each appears (below 0: there already), `torn` for the other layout. `ComicPages.put_up / at / put_down` do it, on the film's clock, with larger letters and without buttons.
- `large` makes the signs of a shot larger.
- **Found on the way:** a comic picture asked for while another was being waited for crashed Godot. `ComicPages.pic` no longer asks twice. The page behind the menu could have hit that too; pages one reads wait in the dark for their pictures and could not.
- `t_film` checks the lines on the pages against the script as well, and that every picture is there.
- `VERSION` is 1.3.1: merging releases Android, Linux and Windows.

## Rail tunnels

Tracks used to end where OpenStreetMap says `tunnel=yes`, in Stuttgart in the middle of the road. Now they go down.

- Generator option `rail_tunnels` (`plan_rail_tunnels` in `network.cpp`, `Work::track` in `tunnels.cpp`; on in the game, off in the comparison with the web edition; `bake-map.mjs --railtunnels 0`).
- A tunnel stays if it comes to daylight somewhere on the map. Tunnels without a portal are left out.
- A ramp needs room: from the portal to the first thing that crosses the track, or to where the track runs in a carriageway, at least 65 m. The grade follows from that, 4 to 12 %. The floor lies 7.1 m below the street, deeper under another tunnel. OpenStreetMap has no depths, so these are guesses.
- Without room the portal is shut: the track above ends at a buffer stop, the tunnel at a wall. Tunnels whose other end is missing on the map end at a wall as well, and trains turn up and vanish there, in the dark.
- Parallel tracks share one bore and one cut. Each looks sideways for its neighbour and parts the space in the middle; only the outer sides get walls. At switches the same rule holds.
- The ramps are fair-faced concrete, drawn by the shader (`concrete_smooth`, `concrete_foot`): a smooth beam with a coping, a ribbed wall set back under it, a walkway at the foot that goes on into the tunnel, slanted corners at the portal, a steel railing for those above (`trough`, `gate`, `railing` in `tunnels.cpp`). Walls and fences mapped along a ramp are left out, or they would stand on top. Road tunnels keep their old walls.
- Ramps cut the ground, pavements and roads open. No inferred pavement runs beside them. Masts stand on the street above the walls; in the tunnel the wire hangs from the ceiling.
- Trains, signals and barriers compare heights: a train below a level crossing does not close it. Stops underground are passed without stopping, as there are no platforms yet.
- Open: the underground stations (`metro.gd`) are on a level of their own and not joined to these tunnels.

Existing worlds keep their old tracks; a new world has the tunnels.

- `VERSION` is 1.4.0: merging releases Android, Linux and Windows. The macOS libraries have to be built again, the scripts ask the map for `rail_tunnels()`.

## Steps after animated clips

A trial, side by side with the poses by formula. On by default; Options > Game > Animated movements turns it off.

- **Clips**: walk (two of them), jog and idle from the Universal Animation Library by Quaternius (CC0). They are animated by hand, not motion capture. `tools/build-motions.py` puts them on our 13 joints and proportions and writes
  `core/src/world/motions.inc` (32 moments a clip, 43 kB, part of the library: nothing to load). The download itself is not in the repository; the command line stands in the tool.
- **Only the lowest layer**: `pose_of` in `ragdoll.cpp` takes hips, back, feet and arms from `moment()`. Aiming, phones, bags, umbrellas, blows, glances and ragdolls go on top as before. Everyone has their own share of the two walks and
  their own swing of the arms. Sideways and backwards the legs are turned, as before.
- **Feet stay put**: the strides are scaled so that a standing foot goes back as fast as the body goes ahead. A cycle is 1.37 m walking and 3.3 m running. By formula a run at 5 m/s took 276 steps a minute, now 182.
  Whoever counts `gait` asks `PedBody.stride(pace, motion)`. The jog bounces 45 % as high as in the original.
- **Waiting**: arms and back breathe after the clip at 60 %, weight and habits are ours.
- **The leap** (`Person.vault`, `PlayerBody._vault`): a jump at more than 2.6 m/s, or running off an edge, is a leap off one foot; the leg that was coming forward leads. It is timed by where the ground is and comes down on the front foot,
  from which the run goes on. Falls of more than 1.7 s and jumps from standing keep the old pose. This one is ours, not a clip.
- **Skirts and tails** lie over a raised thigh now (`embody` in `person.gdshaderinc`), and nobody wears a skirt under a long coat that shows through it. Knees used to look through them, at a run most of all.
- **Test site**: four walkers behind the start, green after the clips, grey by formula (`Person.motion` 2 and 1); Game menu > Test site > Walkers.
- Pictures: `tests/shot.tscn -- map=test-site scene=motions eye=34,0,17.35,17.35,18.5 id=8 face=0` (eight phases a row: walk by formula, by clip, run by formula, by clip, leap); as a film `tests/motions.tscn`. Test `sandbox`.
- Not done: players of a shared session see others jump in the old pose. Swimming, sitting and fighting are still by formula.
- `VERSION` is 1.5.0: merging releases Android, Linux and Windows. The macOS libraries have to be built again, the scripts ask for `PedBody.stride`.

## Heads and hands after scans

Our own heads were made of smooth solids. Eyes and ears were fine, mouths looked pinched. Now a scanned head and a scanned hand lie under everyone.

- **Source**: Human Base Meshes by Blender Studio (bundle 1.4.1), head and hand by Dan Ulrich. CC0 according to its README and to the data of each asset; the file also holds a stray licence text of the Rain rig (CC BY), which is about other meshes.
  `tools/take-scans.py` takes the two out, `tools/sculpt/scan_head.npz` and `scan_hand.npz` (270 kB) are in the repository.
- **The head** (`scanned_head` in `tools/sculpt-people.py`): some 100 pairs of points and a thin plate spline between them. Lids go onto the almond the faces are painted with, brows, nose, lips and chin to where paint and shader expect them,
  skull and neck onto the old form. So hair, hats, glasses, beards, painted faces, blinking and expressions stay as they were. The eyeballs are ours. Nose narrower than in the scan, chin further ahead: women looked wrong otherwise.
- **The hand** (`scanned_hand`): each finger is laid along the line our bones bend it on (`finger_line`), so grips and weights stay. The scan has neither nails nor lines at this size; folds, wrinkles, lines and nails are cut in (`wrinkles`).
- **The mouth opens** along the line between the lips and no longer as a box (`apart` in `person.gdshaderinc`). The scan's lips are not joined, so there is a sheet behind them on which the shader paints the teeth.
- **Women**: the chin goes back less (7 mm instead of 12), the old value was made for the old chin.
- **Paint**: the line beside the nose moved with the nose and is fainter, as is the one below the eye: the shape has them now.
- Triangles as before (13,000 a head, 4,200 a hand close by). The two simplest bodies (`body_mid`, `body_far`), for the distance, still come from the smooth solids alone.
- To rebuild: `python3 tools/sculpt-people.py head hand`, then the four lines at the top of `tools/reduce-models.py`; `lods.res` does not change.
- Not done: everyone shares one skull and one hand, told apart by the shader, paint and hair, as before.

## No more comparison with the web edition

The game went its own way long ago. Dropped: the comparison of generator, traffic and walk grid with the JavaScript original in CI (`tools/parity-*.mjs`, `sim_runner`, `grid_runner`) and the replays of recorded player runs (tests `drive`
and half of `small`). Chapters above that speak of parity describe how it was. What is lost: nothing notices any more when traffic, generator or steering change by accident as long as the game tests pass.

## The ink look, a trial

- Options > Graphics > **Ink look**: off, in films (the default), while playing too. The trailers never use it. First stage of `docs/ink-and-assets-plan.md`.
- `shaders/ink.gdshaderinc`, part of the picture pass (`screen.gdshader`), so it costs no second copy of the screen: grain is averaged away (16 samples a pixel), brightness cut into black, two tones and light, with other limits by night. Red keeps its own three tones, lamps turn amber, other colours keep a third of themselves.
- The edges waver and are redrawn eight times a second, twice with flashing lights off. The strokes lie on the ground: `Main._inks` passes on the camera every frame, and there are twice as many each time the ground is half as far away.
- `wx_inked` tells the other shaders: ground, floors and boards lose most of their pattern, the sky is black over red with long clouds, the city fades into that red (`World.inked`).
- In films people keep each pose for a twelfth of a stride (`AgentView::held`); where they are, vehicles and the camera do not jump. That is in the C++ core. Older libraries work without it.
- **Settings**: Options > Graphics > **Adjust the ink look**, or F6 while playing (again: back). The city stays visible beside the page and is drawn in ink as long as it is open. Brightness, contrast and saturation of the drawing (those under Look come on top), where black, shade and bare paper begin, half tones, light in black, road and pavement, five palettes, the spot colour instead of red and how much of it, other colours, strokes, shaky hand. `Settings.INKED`, `Main.INKS`, `Main.ACCENTS`. They were four sliders in developer mode before.
- **What moves**: a fourth choice. The city stays as it is; people, vehicles, animals, loose things, street furniture and effects are drawn. Whatever can be knocked over counts as moving from the start, so it does not change its look when hit. Trees, houses and furniture indoors do not count. Films and comic pages stay ink as a whole.
  - Shaders in `Materials.MOVING` write 1 into the stencil buffer and come after the city, so houses hide the marks. Furniture baked into the city's tiles gets a pass without colour (`mark_city.gdshader`). One sheet over the whole picture inks what is marked (`ink_things.gdshader`, `World.pen`), below rain, smoke and glows, which draw themselves.
  - The sheet comes before tone mapping, `ink.gdshaderinc` wants the finished picture: the curve is applied and undone in the shader. Compatibility hands over a finished picture without glow, and one that is only exposed with it. A new tone mapper in `World` has to be copied there.
  - `Main.LIGHTER` lowers the limits for black and keeps more of the own colours, or people are black holes beside a city in full colour. F6 adjusts this one too.
  - Costs a second copy of the screen and a second pass over furniture near by, only while on. How much on a real graphics card or phone is not known. Seen in still pictures on all three renderers.
- **Half tones**: every tone has a soft step in its middle, so black is not one hole and two surfaces in one tone still differ. 0 % is the old look.
- **Road and pavement** (`wx_ink_ground`, `surface.gdshaderinc`): what one walks and drives on is pulled apart before it is cut into tones, by the average of its texture: the darker, the further down, roads once more. The lightest stone stops short of white.
- **The break in the strokes** at a distance is gone. Where the strokes doubled in size, the fine ones lay a quarter beside the coarse ones and had another thickness. Now every other stroke thins out and the rest thickens, and nothing changes at the seam.
- Pictures: `tests/shot.tscn -- inked=always`, with `scene=meet scenes=film mission=true_north line=3` for a talk.
- Seen in still pictures only: how it moves, what it costs on a real graphics card and on a phone is not known. Dark cars at night are hard to tell from the road.
- Test: `only=ink`.

## More movements

- 25 clips from both of Quaternius' libraries (CC0): talking, arms folded, yes, no, on the phone, leaning, dancing, kneeling, sitting (down, up, still, talking), jab, cross, throw, hits to chest and head, pick up, gather, use, reload, open, eat, roll, climb.
  `tools/build-motions.py` takes both files now and also reads which way the palms face and how far the fingers are bent. 110 kB in the library, nothing to load.
- **One layer more** in `pose_of` (`ragdoll.cpp`): the pose as before, then the clip over it. Who stands gives the whole body or keeps their own legs (`arms_only`), who walks gives the arms. What a hand holds stays in it.
- **Scripts** say `Deed.play(ped, Deed.DANCE)` or `Deed.me(Deed.USE)` (`scripts/player/deeds.gd`), and that is all: the clip ends by itself. The numbers are `Clip` in `motions.h`; the order has to be the same.
- **By themselves**: two who stopped for a chat take turns, the listener nods, shakes their head or folds their arms. Phones, folded arms, benches. Hips meet the seat at 0.54 m, whatever the clip's chair was.
- **The player**: punches and throws after clips, the blow in the middle of the clip, where the game has it. Timing and reach are as before. Flinches when hit. Doors, lifts, food, finds and safes get a hand. A fresh magazine goes into pistol and submachine gun when it is quiet; it is for show and never delays a shot.
- **Rolls off** a landing at a run from more than 2.2 m. It looks better and hurts as much. The last metre of a climb goes over the edge, a hand and one foot first.
- **Bars**: some lean on the counter, every other guest dances when they have nothing to do.
- **Sessions**: the others see it, as `act` above 100.
- Options > Game > Animated movements (was: Animated steps) switches all of it. Test site: Movements, and the dummies show everything.
- Pictures: `tests/people.tscn -- deeds=5,11` (eight phases a row; walk: over walking legs), `tests/shot.tscn -- scene=inside house=bar serve eye=...`. Tests: `only=deeds`.
- The libraries have to be built again, macOS by hand.

## Shapes of heads

- Six shapes: narrow, broad, round, long, soft, old. Everyone wears two of them in different strength, chosen by their number, so the same person always looks the same. The cast has theirs in `story.json` ("skull"), the player's is a little broad.
- **Not offsets per point but fields** (`tools/shape-heads.py`, `assets/models/skulls.res`, 125 kB): a lattice round the head says how far space moves there. The shader bends head, hair, beard, hats, glasses and headphones with the same field (`shaders/skull.gdshaderinc`), so hair cannot end up in a broad skull, and all levels of detail need no data of their own. No new meshes, no new draw calls; two to eight more texture reads per point of a head.
- Sources: targets of MakeHuman (CC0; only the data, none of the program's code) and the man and the woman of Blender Studio's Human Base Meshes (CC0). Nothing moves more than about 15 mm; eyes and throat stay nearly where they were.
- Women: narrow, round, long or soft, less of it, never broad. No shape for children, on purpose.
- Costumes that cover the head, and Santa, keep the plain shape: their parts are made for it.
- Fixed on the way: short hair came out on top of caps. Under a hat it lies flat now.
- **The library changed**: a row per person has 108 texels, `set_cast` takes 20 numbers. With an older one everybody keeps the plain head.
- Pictures: `tests/people.tscn -- close=skulls many=7 gap=0.36 up=1.60 fov=19 state=0 [women] [cut=0..11] [cap=0..8] [extras=bits]`, the plain one first; `close=cast`.
- To rebuild: `shape-heads.py`, then `tests/pack_heads.gd`, see the top of the tool.
- Tests: `only=clothes`.

## Dark deco for the interface

- Theme Noir had stepped corners, a fan and rays for a while. The user wanted its clean edges back: it has the shapes of the map sheet again, and only the headlines in League Gothic and the red stroke on a chosen row are its own. Districts and acts get a plain frame while it is worn. `Look.deco`, `Look.fan` and `Look.rays` remain for comic cards and wanted bills.
- Ink runs off a new page of the menu in 0.26 s, to the left on the way back (`shaders/ink_wipe.gdshader`, `StartMenu._wipe`). Input does not wait for it. Off with "Comic effects" and with flashing lights off.
- Districts are named on a slab with steps instead of loose letters, in every theme; acts get a larger one with rays when they do not begin on comic pages (`Comic.card`). Without comic effects the old letters stay.
- Wanted: from three stars on, bills with the player's face are pasted to house walls 14 to 48 m ahead (`Posters`, one texture for all, 24 at most). They need a flat piece of wall away from shop doors, and come off after the chase where nobody looks. At four stars one is slapped onto the screen for 3.4 s. The face is that of the comic, not what a barber made of it.
- Explosions, fire, smoke, sparks and muzzle flashes are shapes with an edge in the ink look: bone, red, black, twelve pictures a second (`drawn()` in `shaders/particles.gdshader`). Same particles, same numbers. Without the ink look nothing changes.
- Pictures: `tests/shot.tscn -- theme=noir menu=main`, `bills near`, `card="Name|below" [act]`; `tests/effects.tscn -- inked`.
- Seen in still pictures on the simple renderer. Not known: the wipe in motion, and how many bills one notices at speed.
- Tests: `only=deco,ink`.

## From film to page

- A comic page no longer comes out of the dark but out of the city: its picture turns to ink in 1.3 s, dark places and corners first, rests a moment and shrinks to the first panel. At the end it grows out of the last panel over everything, and the ink runs off while one plays on. `ComicPages` TURN, LAND, BACK; `Main._inks` turns.
- The first panel stays alive: the city is still drawn behind the page, and the panel is a hole that shows it (`shaders/comic_city.gdshader`, a copy of the screen before the page). No second camera, so it needs no exception for weak devices. Rings and arrows are left out of it.
- An act's name is written over the city. An answer in the middle of a talk gets a panel of its own for it.
- The slow fade from and to black stays for the prologue, for the last page of the story and for whoever switches the ink look off. Never both.
- Films turn too: the city runs into ink when one begins in the middle of the game, and out of it on the way back to the player's camera. One that comes out of the dark is ink from its first picture.
- Camera: talks as films begin near the ground, past a railing outdoors or through a window frame indoors; close shots indoors have the shade of blinds on them. Shots take `front` ("blinds", "rail", "window") and `slats` (`Cinema`), drawn in the ink look only.
- Opening film: begins behind blinds that open, the street from a dog's height, the phone booth from below, and a new shot from the foot of the tallest house around. The trailers stay as they are.
- Fixed on the way: the trial had used the shader global `lx_ink`, which already was the thickness of the outlines. With the ink look off there were none. The test `ink` now looks for names used twice.
- Pictures: `tests/shot.tscn -- inked=films turn=<folder> mission=return_to_sender`, or `act=2`, or `intro=<folder>`.
- Seen in still pictures, step by step, on the simple renderer. Not known: how it feels, and what it costs on a phone.
- Tests: `only=ink,pages`.

## Weapons and things in hands

Weapons were three to six boxes each. Now there is a mesh for every one of them, and for what else people carry.

- `tools/build-props.py` makes all 31: eleven from Poly Haven (CC0), reduced from up to 27,500 triangles to 1,200 at most, the rest modelled in the script from outlines, lathe parts and tubes. No real maker's name on any of them
- One sheet for all: colour at 2048, and normals, roughness and metal at 1024. Our own parts have a strip of worn metal in every material, and every bevelled edge lies on it
- One mesh in the hand, on the ground, in the air, on the wall of the gun shop and in the weapon wheel. The picture in the wheel is drawn by the same script
- About 250 triangles in the distance, as a second list of corners in the same mesh. The engine changes over by itself. Not in the hands of others: those are drawn in bulk, always the near one. On walls and shelves it works since the furniture came; before that the second list was lost when things were put together
- `Weapons.REST`: where the left hand lies, per weapon. Whoever aims a long gun turns the left shoulder ahead, the stock is at the right one
- Police and gangs have their guns in their hands. So far they shot with their fingers. Gangs hold what they drop later. Other players hold theirs where their hands are
- The fire brigade has a nozzle, some demonstrators a megaphone, road works a drill and a hammer. Phones have a screen, coffee has a lid, umbrellas have ribs, and whoever drinks has a bottle
- New: the crowbar (faster than the bat, weaker) and the pipe wrench (slower, stronger), $40 and $60. And ammunition boxes on the ground: one find's worth for everything that takes rounds
- Furniture in `rooms.json` may have `things`: meshes that lie or hang on it. The gun wall, the ammunition shelf and the workbench have some
- 3 MB were allowed. It is 1.9 MB

`godot --path . res://tests/people.tscn -- close=31001,31002 many=2 arms=rifle,wrench` shows who holds what how.

## Furniture

Sofas, chairs and beds were made of boxes, like the shelves. Shelves still are. What one sinks into has a shape now.

- `tools/build-furniture.py` makes 49 meshes: 36 after models from Poly Haven (CC0), the rest modelled in the script. 1,500 triangles at most, about 300 in the distance. 2.3 MB of 6 allowed, and no new textures
- Only the shapes are theirs. Every triangle gets one of the looks in `rooms.json`, so wood, leather and scratches are those of the walls next to it. New looks: `timber`, `fabric`, `hide`, `enamel`, `brass`, `iron`, `leaf`, `clay`
- A piece in `rooms.json` may have `mesh`: `[[name, x, y, z, turned by, tint], ...]`, beside `parts` or instead of them. `solid`, `staff` and `serve` are what they were
- `prop` in a room may be a list, as before, and `"same": true` picks one for the whole room, colour included. Otherwise a bar looks like a sample card
- Two to three kinds of sofa, armchair, table, bed, desk, plant and television. Old rooms get the steel desk and the telephone on the wall, the bank gets cameras
- Barbers' customers sit in the chair, not in front of it
- Where a door is in the way, a piece now moves on along the wall. Before, it was left out, and some flats had a living room with a table and nothing else
- Desks in big offices stand 2.6 m apart. A person needs 0.54 m and the walking grid has 0.4 m cells, so a passage narrower than 0.95 m is a matter of luck. Some rooms could not be reached because of that
- A house takes about 5 ms longer to build

`godot --path . res://tests/pieces.tscn` shows the pieces side by side, `-- raw` the meshes by themselves.

## When something hides the player

- Options > Game > **When something hides you**. "It opens" (the default): houses, roofs, bridges, canopies and what hangs on them get a round window around the player, as tree crowns always had. "Camera moves": it rises until it sees over the roof, and comes closer when it looks over the shoulder. That is what the turning camera did before; the tilted one does it now too.
- **Radius of the opening**: 50 to 250 %, for trees as well. At 100 % it is 3.4 to 9 m, wider the higher the camera is. That is the widest it gets: at the edge of a roof it is as small as the player and grows with the distance they would have to walk to be seen again (`Peek.depth`, eight directions).
- Moving is no help below a roof or in the view from above. There the window opens in both cases. Indoors, in tunnels and in the underground everything is as it was.
- `scripts/game/peek.gd` looks along the line from the player to the camera in the height grid. It opens once the player's middle is hidden, stays while a shoulder is, and for 0.45 s more, so that a row of houses does not flicker. The camera waits 0.7 s before it comes down again.
- The window is `peek_away()` in `shaders/cut.gdshaderinc`: a cone from the camera to the player. What is behind them or lower than their chest stays, so of a wall a stump remains. Shadows stay too. The surfaces use their second shader, the one for tunnels, only while something is open.
- Vehicles and people never open. Behind a bus one is hidden, for as long as the bus is there.
- Pictures: `tests/shot.tscn -- map=musterstadt tilt hidden=wall:3 pitch=25 set=peek:shift` (or `hidden=roof`; the number picks the place). Test: `only=peek`.
- Seen in still pictures. How it feels at speed, and what it costs on a phone, is not known.
- `VERSION` is 1.7.0: merging releases Android, Linux and Windows. The C++ library is unchanged.

## Difficulty and statistics

- Options > Game > **Difficulty**: easy, normal, hard, or three sliders of one's own. Damage to you (10 to 200 %), police (30 to 200 %: what a crime adds to the stars, and how long they stay), time for jobs (50 to 300 %).
- `Game.hard(what)` and `Game.secs(n)` are the only places that read them. In a shared session both give 1, so that everybody plays the same.
- Time counts for jobs that start after the change: odd jobs, missions, shifts, rampages. Races have rivals instead.
- Pause menu > **Statistics** for the world one is in: distances by means of transport, top speed, money in and out, the record that used to be at the end of Status, time wanted, longest chase, crimes by kind.
- **The city map shows the crimes** where they happened: C, Y on a controller, or the button with three dots. The latest 1500.
- `scripts/game/record.gd` counts, `Game.money` has a setter for it. A second crime of a kind within 25 m and 12 s is the same crime, otherwise a magazine would be thirty shootings. Saved with the world; worlds from before start at zero.
- Pictures: `tests/shot.tscn -- map=musterstadt deeds plan` and `deeds menu=stats`. Test: `only=record`.

## Colours for every eye, and a taxi by scanner

- Options > Seeing and reading > **Colours you see**: no red, no green, no blue, with a strength. `shaders/eyes.gdshader` works out what such an eye loses (Machado et al. 2009) and moves it to channels it has. A last layer over picture, map and menus (`Settings._see()`); with "all" it does not exist and costs nothing.
- It is one filter for everything, not a palette chosen by hand. Red against brown gets much easier, orange against brown a little harder. Nobody with such eyes has tried it yet.
- **Call a taxi**: scanner > Contacts. The same goals as at a rank (marker, job, home, garage), ten dollars more, from anywhere on foot. Not with two stars, not indoors or below ground.

## Skills and upgrades

- **Skills**: driving, on foot, shooting, scanning, five levels each. One gets better by doing it; there is nothing to choose or buy. Scanner > Skills, the page that had been kept free.
- `scripts/game/skills.gd`: `LIST` says what a level changes, `STEPS` how many points it takes (100, 300, 700, 1500, 3000), `edge(skill, what)` is asked where it matters: grip in corners and dents of one's own car, running, falls, breath, fists, spread and pause of guns, reach and charging of the scanner. At level 0 everything is 1, as it was.
- Points: 30 m of driving, 8 m of running, 4 for a hit, 5 for a blow, 25 for a cell of the scanner. The last level of driving is 90 km away. Guessed, not played.
- **Upgrades** at the garage for cars, vans, buses, lorries and motorcycles: engine (+13 % pull, +6 % top speed a stage), tyres (+9 % grip, the third set does not go flat on spike strips), armour (-18 % damage). Three stages, each twice the price of the one before, from 400, 600 and 800.
- `scripts/game/tuning.gd` keeps them as metadata on the `CarBody`, so the C++ library did not change. They stay with the vehicle, in a garage space and in the saved world, and are gone when it is.
- Pictures: `tests/shot.tscn -- map=musterstadt skilled app=skills`. Test: `only=skills`.

## Parts for guns, people with a grudge, a round through the city

- **Parts for guns**: gun shops sell them for whatever is in the hand. Silencer (pistol, submachine gun, rifle), large magazine (half as many rounds again in every box), sight (a quarter further, spread down to 60 %). They stay on that kind of gun and are saved. `Weapons.PARTS`, `fit`, `fits`; silencer and sight can be seen on the gun (`_dress`).
- A silenced shot carries 11 m instead of 40, does not wake gangs and is a crime only if an officer sees it. Hitting somebody is still one: then it depends on who stood near, as ever.
- **Rivals** (`scripts/game/rivals.gd`): five fixed people of the story file, one of each faction: Kite, Anvil, Apex, Lot, Moth. Once six people of a faction are down their one writes, and comes a few minutes later, on foot, with company, while nothing else is going on.
- Their portraits: `node tools/make-comic.mjs faces/kite` and so on. They are on no comic page.
- Hurt enough they run. Nobody stops them: they are back later with a bandage, more health, a better gun and one more helper. Caught: money, and they come once more. Caught twice: even, and the faction thinks better of the player. If the player goes down, they take a tenth of the money (500 at most) and keep it until caught.
- Where things stand with them: scanner > Contacts > the person. The newspaper writes about it.
- **City challenge** (`scripts/game/tour.gd`): scanner > Missions. Up to six stops, first the one nearest the middle, then always the one furthest from the others, in the order of the shortest way. Same city, same size of map: same round for everybody. Stuttgart by car, Karlsruhe by bicycle, Tübingen on foot; other cities get one of the three.
- Gold, silver and bronze follow from the length of the way and a speed: guessed, nobody has driven it. Each medal pays once. Best times are kept outside the worlds (`user://tours.json`) and can be copied as a line of text. There is no online table.
- Pictures: `tests/shot.tscn -- map=stuttgart app=missions to=tour`, `tests/people.tscn -- close=rivals`. Test: `only=rivals`.

## Balance editor

- `node tools/balance.mjs`: a page for every number that decides how the game plays, on this computer only. How to use it: [balance.md](balance.md), why it is like this: [balance-plan.md](balance-plan.md).
- The numbers moved from 30 scripts to `godot/balance/*.json`. Compared before and after: none changed. `scripts/game/balance.gd` hands them out and, when run from the project, takes over changes once a second.
- `scripts/game/measure.gd` writes down in developer mode what a sitting was like, for the editor to lay over its calculations.
- What it showed at once: the bank pays more than twice as much a minute as anything else, taxis least. A last safe house is 13 minutes of work away. Nothing of that has been changed.
- Tests: `only=balance,measure`.

## Story editor

- The same server, `/story`: missions, talks, cutscenes and German in one place. How to use it: [story-editor.md](story-editor.md).
- New in the game for it: comic pages laid out by hand (`laid` in `comic.json`). None are in the story yet, all missions still use the automatic ones.
- In a game run from the project, new texts are there within a second, and the editor can ask for a scene or a mission.
- Tests: `only=pages,rehearsal,german`.

## Underground entrances where they really are

- Stairs and escalators of a station (`level=-1;0`) that nobody tagged as a tunnel used to lie flat on the pavement, with the way down beside them. They are gone. The way down is now at their place, in their direction, up to 9 m long and 3.4 m wide, several side by side as one hole. For all cities.
- Without mapped stairs, or without room for them, the entrance looks for a free spot nearby, as before.
- Passages below ground (`level=-1`) are no longer drawn on the street either.
- Both Stuttgart maps are baked anew. Worlds made in the game before keep their old stairs.
- A change in the C++ generator: new cities get it with new libraries. `core/src/gen/wells.cpp`. Test: `only=edges`.

## Houses as the map describes them

- Every building tag on the list in [building-tags.md](building-tags.md) is read: colours, materials, age, twelve more roof shapes, doors, styles, arcades, columns, listed houses, parts with courtyards. The page also says where it stops.
- New geometry: arches on piers and colonnades with a ceiling and a wall behind them, passages with sides, columns, porticoes, front doors with steps and canopies, garage doors, cornices with dentils, pediments, pilasters.
- New textures: timber framing, ashlar, boards, modern front, stucco, a rusticated ground floor, plain brick, glass and metal fronts; pantiles, slate, sheet metal and grass for roofs. The sheet of fine textures is full: 72 of 72 layers.
- Colours are 28 fixed ones, the same list in `walls.cpp` and `materials.gd`. A colour is its own material, so it costs draw calls, not textures.
- Arcades are floors of their own for the walk grid. Piers and columns are solid.
- Musterstadt has a town hall with an arcade, a museum with a portico, and four new kinds of houses. Both Stuttgart maps and Musterstadt are baked anew. Stuttgart changes least: hardly anything is tagged there.
- **The question to OpenStreetMap has changed:** a map server needs `server/queries/4.txt`.
- Fixed on the way: the generator could crash in cities with entrances to an underground (Munich did). It kept pointers into a list that was still growing.
- Worlds made before keep their look. A change in the C++ generator and in the reader of maps: needs new libraries.
- Pictures: `tests/shot.tscn -- file=… cam=x,y,h,x,y,h`. Test: `only=houses`, a street with one house per tag (`tests/overpass-houses.json`).

## Saving a story

- A story world no longer saves itself: not every 30 s, not on opening the menu, on leaving, on closing or when the app goes to the background. `SaveGame.write()` refuses unless the player asked for it (`by_hand`, `hindered`).
- **Only in a safe house**, with "Save the game" or by sleeping there. Not on a mission, an odd job, a race or a shift, not while a rival is around, not with a star. A caravan has a bed, but saves nothing.
- **A safe house from the start.** With an address it is that address, as before. Without one it is the closest building to the start: `Places._front_near` looks outwards in the height grid for a wall with at least 4 m of house behind it that one can walk up to. Where no house is within 160 m, home is the start itself. Stories begun earlier get one too.
- Leaving asks first and says how many minutes are not saved. "Save a copy" is gone from the menu of a running story; the title still copies what was saved last.
- Tutorial, sandbox and worlds from before there were modes save themselves as they did. Achievements are kept outside the worlds and are stored at once, in a story too.
- On a phone the system may end an app in the background. In a story everything since the last visit home is gone then.
- Test: `only=nights`.

## What rain and snow cost

- **Slivers.** Rain has a second layer of 60,000 drops that show in the light of lamps only. A hidden one had just its head moved out of the picture, not its tail, and so became an invisible sliver about 500 pixels long. In a storm that was some five screens full of nothing in every frame, on dark afternoons as well. Now all four corners go (`rain.gdshader`).
- **Beside the picture.** About nine in ten drops are. They no longer ask up to 32 lamps for their light.
- **Not sent.** `World._drops` cuts each layer into 8 parts, `_pour` shows as many as the weather needs: 4 in rain, 8 in a storm. Without a lamp around, the second layer is not drawn at all.
- Drops alone, software rendering, Compatibility: storm 190 to 17 ms a frame, rain 92 to 9, blizzard 9 to 4. Trust the ratios, not the milliseconds. Not measured on a graphics card, and not with Forward+.
- Same picture before and after, compared for rain, storm, snow and blizzard by night and by noon: at most 4 of 255 levels, on a few pixels.
- The drops were made a quarter thinner afterwards (`width`), for the look: most are thinner than a pixel anyway and get fainter instead, so it saves next to nothing.
- Not worth it: a shorter range (the rain would end within the picture).
- Test: `only=drops`.

## Clouds, wet streets, rings on the water

- **Three more kinds of weather**: overcast, overcast and wet, overcast and snowy. In the options, on the phone and on the weather key. Choosing one chooses the ground too: dry, wet or white. In the cycle the ground is what the weather before left behind.
- **Clouds** (`Weather.cloud`) take the sun away, in rain and snow as well, which used to let a good part of it through. Lamps stay off at noon when it is only overcast.
- **Only the sun dries and thaws**, the more the higher it stands. At night, under clouds and in fog the ground stays as it is. Rain still washes snow away. Trees stay bare while snow lies.
- **Long rain.** Puddles grow up to 22 %, as before. After that they join to a thin sheet (`wx_soak`): nearly all of a road, about half of what lies beside it. It takes two and a half minutes in heavy rain, five and a half in rain.
- **Asphalt stays asphalt.** The grain stands out of the sheet and breaks the light, only real puddles are smooth. Those are darker now and carry less of the sky.
- **Rings** of drops on everything flat and wet, smaller and easier to see than before. Close to the view only.
- Saved worlds from before know no clouds and take them from their weather. `STATES` gives the numbers sent to other players, so new kinds go to its end.
- **Ink lines around trees** (`outline_plant.gdshader`), with OUTLINES on: the crown once more in black, a little larger and a metre further away. Within 130 m, thinner with the distance. Bare trees get none and are not drawn twice, firs and pines keep theirs. Shrubs and flowers have none. What a tree and its line share is in `plant.gdshaderinc`.
- Test: `only=weather,plants`.

## Faces in ink, and walking sideways

- **Faces in the ink look** (films, what moves, always) are a draft in pencil, drawn in `person.gdshader`, as the filter left nothing of the painted ones: lids, brows with a corner, the foot of the nose, a mouth. Within a few metres also the lines one starts with: the middle, the height of the brows, the planes of the cheeks. Thin, but never less than a pixel, so they get finer with the resolution. From afar lids and mouth are left, very close the painted face stays. Brows and mouth differ from person to person, eyes close, mouths open.
- The ink has to know these lines, else it washes them out. They come in two colours nothing else in the city has, and `ink_sign` makes pencil of them, a dark one and a faint one. Skin in ink has a floor under its tone and its light, so that no face is lost in the black.
- **Walking sideways in turn mode**: with Ctrl held (`strafe`, can be changed) they keep looking where they look, W, A, S and D walk ahead, left, back and right. Shift runs. Not while swimming.
- **Controller**: LT held does the same, also in the view from above with the mouse mode chosen, where it did nothing before. In a tilted view with the mouse mode it looks where the camera does, as before.
- **Bared teeth**: whoever shoots, punches, kicks, swings or throws something shows them, the player included, in every look, and for 0.4 s after a shot or a punch. The sign is the brow of the pose (`snarl` in `person.gdshaderinc`), so the C++ core stays as it is. In ink the teeth have a third colour for `ink_sign`.
- Police, gangs, the crew and passers-by who hit back now move when they do it (`Weapons.act`): recoil, left and right punches. Before, they shot and hit standing still.
- **Ink on what moves, in Compatibility with glow** (Android, and the recordings made here): people and vehicles were nearly black. With glow on the engine keeps the picture at a fraction of its brightness and makes up for it only where a shader reads the screen texture by its own name, not as a parameter.
- **Muzzle smoke in ink** is small now. The wisp after a shot is a fifth opaque and grows to 1.7 m; in ink all smoke is solid, so it hid the street and whoever stood in it (`WISP` in `effects.gd`). Without ink it is as before.
- **Trailers in ink**: `tools/record-trailer.sh 1920x1080 60 ink.mp4 city ink` (or `story ink`) draws what moves in ink. The trailers in the menu stay as they were.
- Test: `only=strafe,teeth,ink`.

## Questions, answered by controller

- The boxes with choices (shops, safe houses, garages, the phone, trains, the next mission) now go by controller: **D-pad or left stick** to choose, **A** to take it, **B** to leave. A and B swap with the setting. Held, a direction goes on. The box names the buttons instead of the numbers while a controller is in use.
- Before, LB and RB chose and Y took it, which nothing on the screen said. In a vehicle not even that, so the garage only ever sold the first thing on its list. LB, RB and Y still work.
- **Nothing else happens meanwhile.** The D-pad does not zoom or open the map, A does not jump, B is not the brake, and the button that answered does nothing more until it is let go (`_spent`). Nobody walks while the stick chooses. The pedals of a standing vehicle still work.
- **A question that comes by itself** is not answered by accident: what was held before counts for nothing, nor does a button within 0.3 s. Somebody who walks keeps walking until the stick was let go once. Somebody who drives answers with the D-pad and Y only, as A is the handbrake there.
- `leave` in `Story.asking` says which answer changes nothing. Choices of the story have none, they have to be made. At the phone B hangs up.
- **The ring at a stopped car** keeps the right stick, and takes the D-pad and A as well. It listened to the first controller only, now to the one in use.
- `Gamepad.answer` decides, `Gamepad.ask` feeds it the real buttons. Test: `only=answers`. Not tested: a real controller.

## Nocturne, stage 1: the paint

- A second era, `eras/nocturne.json`, in the place of 1926. Plan and pictures: [deco-plan.md](deco-plan.md). Behind developer mode like 2089. No C++ was touched.
- **Painted, not built** (`shaders/paint.gdshaderinc`, key `paint`): a wall has one of two tones, whichever way it looks, and gives off its colour itself. Towards the light it is blue, mauve or steel by the number of the house, pale at the foot and dark towards the sky, with ribs and a line along corners and eaves. Away from it: nearly black. Lamps and headlights still fall on it.
- **Windows**: of the facade's picture only its glass is used, as two slots per bay, so sills and balconies still fit. Lit in clusters, three times as many on the dark side. Shop windows stay as they were.
- **Sky**: three colours in long strokes. No stars, no sun, no clouds with an edge. What is far takes on some of it and stays darker.
- **Settings**: F6 while playing there, or Options > Graphics > Tools > Paint. Brightness (10 %, really dark), saturation, window light, sky in the distance. The exposure of the hour is taken out, so 10 % is 10 % at noon and at night. F6 elsewhere still opens the ink look.
- A third of the houses grow, as in 2089. Steps, towers and roofs are stage 2. Nocturne cities made now will not have them and have to be made again then.
- For any other city the paint is one comparison per pixel. Frame rate in Nocturne not measured on a real graphics card.
- Test: `only=eras`.

## Nocturne, stage 2: towers, clothes, searchlights

- **Needs new libraries on every system.** With old ones the towers, clothes and falling hats are missing and the rest works. Nocturne cities have to be made again. Any other city stays as it is, to the last bit.
- **Towers** (`core/src/gen/deco.cpp`, key `towers`: share of the large plots, `towers_to`: m): one to three steps on top of the block, in the centre or within 48 m of a main road. Six kinds: steps, sun, blade, barrel, organ, fans, each with its own crown and mast. Ribs follow the bays of the windows. Blocks get a ledge, a zigzag or steps along the eaves and one portal per street front. Left alone: churches, whatever is historic or has a name, parts of buildings, small houses.
- Triangles in the picture: at most 2 % more than before.
- **Clothes** (`core/src/view/agent_view.cpp`, key `people.dress`): felt hat, coat and tie; cap, braces and bib; porter; gown and stole; coat with a fur lapel; long skirt; bell hat and a small tilted one; cross belt for the police. Men are about a quarter broader. Six in ten wear a hat. It comes off when they fall, tumbles and stays on the ground.
- People stand out from the paint (`pt_figure` in `shaders/paint.gdshaderinc`): their cloth gives off a little of its colour and an edge runs round them. Without it they were black on black.
- **Searchlights** (`scripts/world/searchlights.gd`, key `searchlights`: how many, which colour): seven round the start, on flat roofs or squares, with beams of 620 m that wander slowly. By day they are weaker, in rain and fog stronger. They light nothing and cast no shadow: one cone each. Nothing blinks, so the switch for flashing lights does not touch them.
- Pictures of clothes: `tests/shot.gd` with `dress=nocturne scene=people`.
- Test: `only=eras`.

## Nocturne, stage 3: facades, signs, lamps, kiosks

- **Needs new libraries** (the same rebuild as stage 2) **and Nocturne cities made again.** With old libraries the walls are there but do not match their crowns; lamps and stands are today's. Any other city stays as it is.
- **Six walls** (`tools/paint-deco.py`, `assets/textures/deco.webp`, eight sheets of 12 x 12 m): flutes with folded panels; window pairs below stepped heads and a zigzag every fourth storey; panes with a gleam each; ribbons with three lines of speed; round-headed halls lit blue, four storeys high; lancets with a chevron across the front. The top storeys get suns, portholes or a row of lancets, the ground floor shop windows with a fanlight and a gold line.
- **The pattern is fitted to the wall** (`deco_at` in `shaders/surface.gdshaderinc`): no chevron, sun or arch is cut at a corner. One house has one kind all round, and the crown that belongs to it: the library puts the kind into the number of the house (`set_deco`).
- The sheet says what is where, not in which colour: how far forward, glass, gold. Colours come from the paint, so its settings work on all of it. It is loaded in Nocturne only; one more texture, 11 MB at most in memory.
- **Signs** (key `signs`): black boxes with stepped tubes, red, now and then peach or amber. Most shops with enough wall above them have letters down the front, up to 11 m.
- **Lamps** (generator key `twin_lamps`: m between two): two lanterns on a pole with edges, every 24 m. **Kiosks** (`kiosks`): food stands become black drums with a lit ring and a stepped roof, in the same places.
- Balconies, sills, air conditioners and satellite dishes are off there.
- Triangles in the test views: at most 3 % more than stage 2. The limit of the plan is 15 %. Frame rate on a real graphics card not measured.
- Test: `only=eras`.

## Nocturne, stage 4: vehicles

- **Needs new libraries** (the same rebuild as stages 2 and 3). Worlds need not be made again. With old libraries Nocturne has the cars of today. Every other era keeps today's.
- **Twelve bodies** (`tools/build-deco-cars.py`; shapes in `tools/models/deco.py`, paint in `deco_sheets.py`): saloon, short saloon, coupe, taxi, police, van (also the ambulance), bus, lorry in two parts, tram with a front and a middle, motorcycle. Long bonnet, narrow upright grille, free-standing wings, three lines of chrome, white-walled tyres. Each is modelled from round lumps, melted into one skin and reduced.
- Police: black below, bone above, one red lamp, a spotlight at the pillar. Taxi: amber, black roof, lit sign, chequers. Bus and tram have lamps on inside.
- **They stand in the pools of today's vehicles**: `TrafficView._set_fleet` swaps meshes and sheets when a world with `"cars": {"fleet": "deco"}` starts (`eras/nocturne.json`) and swaps them back later. Nothing of it is in memory elsewhere. Doors, bonnets, dents, torn-off parts, fire and mud work as before, with their own measures (`shapes.cpp`, `doors.gdshaderinc`, global `lx_fleet`).
- `colours`: ten colours in place of those of traffic and parked cars. Half are black.
- Handling, size for collisions and traffic are unchanged.
- Found on the way, **in every era**: the rims of steel wheels were modelled inside out and so invisible: black discs on vans and everything else with steel wheels. The same went for the brake disc and the hub behind the spokes of alloy wheels. Steel wheels now have a dish and holes. Repaired in `tools/build-models.py` and `wheel.gdshader`.
- Triangles: a car has about 4,000 near by, 560, 230 and 110 further away. Four views of a street and a square: 0.5 % fewer than with today's vehicles. Frame rate on a real graphics card not measured.
- Test: `only=eras`.

## Nocturne, stage 6: skyline, airship, opening flight

- **No new libraries, no new worlds.** All of it is GDScript and shaders. With old libraries it is there, too.
- **The city goes on** (`scripts/world/skyline.gd`, `shaders/skyline.gdshader`; `eras/nocturne.json`, key `skyline`): up to 620 black towers in eight shapes, 210 to 1,500 m beyond the border, on the land of `Outskirts`, clear of its streets and rivers. Each row is a shade paler than the one in front. A few windows are lit; from afar they become larger and fewer, so that they do not flicker. Half as many with light graphics. No haze in front of them.
- The land beyond the border is flatter there (`hills`) and sinks into the dark (`DUSK` in `outskirts.gdshader`), a shader of its own because one that writes `FOG` gets none of the usual fog.
- **An airship in place of the police helicopter** (`helis.gd`, `airship_model.gd`; key `airship`): 34 m long, cabin with lit windows, searchlight by day, too. It circles 95 m up. At heat 4 that same one comes down, hangs 20 m above the street on the far side of the player as the camera sees it, and goes back when it is over. It goes round towers, and over what it cannot go round. Sees as far as the helicopter and shoots like it at heat 5, but is slower.
- Shot down it burns from the back to both ends, settles, and leaves the cabin and a few rings. The next one comes after the usual time.
- Seen straight from above it is outside the picture: its light and the map show where it is.
- **Opening film**: in such a city it begins with a banked flight between towers in place of the look over the roofs (`Intro._between`). The way is searched, 24 ms in Stuttgart; where there are no towers the usual shot is taken. Films can bank: fourth value of `eye`.
- Its engine is the sound of the tank, slowed down. No new sound files.
- Triangles: 1.7 to 3 % more. Frame rate on a real graphics card not measured.
- Test: `only=eras`.

## Films in the light of Nocturne

- **Every film in the game**, in any city and era: black walls with a trace of their own drawing, lit edges, warm windows in groups, a sky like rust, dull lawns (`World.dusk`, `Main._dusks`, `wx_paint.z` in `surface.gdshaderinc`). Houses keep their shape and their own windows. Light and colours come from `eras/nocturne.json`, so there is one place to change them.
- It comes and goes in 1.3 s; a film that begins in the dark has it from the first picture. Before the camera is back at the player the city is as it was.
- **Options > Graphics > Films**: dark city (default), ink (as it was until now), the city as it is. The ink look for playing and before the story pages is a setting of its own as before.
- Developers: the page "Paint" shows this light in any city and its sliders count for films, too.
- Trailers stay as they are; `tests/film.tscn` takes `dark`. Nothing was rendered again.
- Below the horizon a painted sky is dark: where a tile is not loaded yet, there was a hole of orange light.
- Test: `only=ink`.

## Your city on the story pages (trial)

- Street, phone booth, tower, alley, bridge, houses, roof, headlights and road tunnel of the running city behind the people of a comic page, in place of the drawn ones (`Stills`). Off by default: developer mode, Options > Graphics > Story backdrops.
- The camera is worked out from the drawn place (`ComicPages.GROUND`), so that the same figures stand on the real street. The spot is searched within 150 m of the player, up to 150 ms here, and only where the tiles are loaded (`World.drawn`); where there is none, the drawn place stays, and it is looked for again 70 m further on.
- Brought along for the picture (`Stills._dress`): the light in the booth, a lamp in the alley, a car at full beam, a tunnel in which most lamps are out. All gone again afterwards.
- While a picture is taken the screen shows its last frame and the game waits. No people, cars, markers or signs of the game on it.
- `shaders/still.gdshader` paints it over: small things melt into flat areas with sharp edges, few tones.
- Kept in memory for this city, with or without snow. Not on disk yet.
- **Whoever is seen whole is the 3D person**, always, also in front of the drawn places: as they look now (jacket, haircut, season), with the lines and the face of the ink look, lit warm from the front and red from behind, cut out (`Stills._people`). Two turn to each other. Close-ups stay drawn.
- Before there is a world (prologue) and in the trailers they come from `assets/comic/s-*.webp`: four of these people, taken with `stills=`. The drawn ones are gone.
- Look at it: `tests/shot.tscn` with `stills=<folder>`, or `turn=<folder> backdrops=city`.
- Test: `only=ink`.

## Noise barriers, and a stale Stuttgart

- The panes in noise barriers had the lit glass of factory windows and glowed all night. Now they are dark glass (`guardrails.cpp`).
- Musterstadt and the large Stuttgart are baked again; the other maps have no noise barriers.
- The large Stuttgart had been shipping since 1.7.0 as it was on 30 December: an old file was copied over the new one. Rail tunnels, underground entrances and the building shapes are back. Test `packages` compares it with the small one.
- Worlds a player has already generated keep the lit panes until they are generated anew.
- Story trailer, first scene with the scanner: three of the six walkers went through the clothes shop on the right. They keep to the pavement now, along its front. Test `film` checks every step of both scenes there.
- Two people in that scene were called Pavel, and one of them was a woman. The scanner now gives first names that go with the body, everywhere in the game (`Scanner.woman`, the same rule as in the library). Strangers have other names than before; people of the story keep theirs.

## Garages at safe houses, and towing

- Every safe house whose walls allow it has a garage a few metres from its door (`Garages`): a roller door, a room behind it, a lamp. The hole in the house is known to the body (`WalkGrid::Hollow`, `OsmMap.set_hollows`) and to the eye (`bay_away()` in `cut.gdshaderinc`).
- The door opens for the owner in a vehicle, without heat, and on foot when something is parked inside. Cars, vans and two-wheelers fit; lorries, buses, tanks and police cars do not. Inside it is repaired for nothing, and kept once the door is shut: two per house, the last one visible in the bay.
- The spot is searched in three passes: straight onto a lane, across a square, with bins in the way. Not in front of other doors, signs or the phone booth. `test-town` has hardly any walls and gets none.
- **The last vehicle** used is saved with its place, type and damage, and is there again.
- **Towing** (`Towing`): what the player left somewhere goes after 10 minutes of play, after 2.5 when it stands in a lane. Only out of sight and more than 70 m away, not on missions, not within 30 m of an own safe house unless it blocks the street. A note says it was a parking violation. No charge.
- Needs the new library. Tests: `only=garages`. Pictures: `tests/shot.tscn` with `garage=<folder>`.

## Places one can get to

- `OsmMap.on_foot_to_street`: a flood over the walking grid from a point until it meets a lane. Fences and walls count as closed. What was found out is kept per cell; the large Stuttgart takes 0.2 s in all with the debug library.
- Places, doors, parcels, people and the start keep away from courtyards without a way in: 92 of 9290 pavement points in the large Stuttgart, 65 of 4045 in the small one, and about 40 and 33 shop signs.
- The dice are thrown over the same points as before, so the places of saved worlds stay where they are. A house or business that was in such a courtyard is exchanged for the nearest free one of its kind (`Places.instead`), garage included.

## Jumping, climbing, standing on cars

- A jump is 1.75 m high instead of 2.4 (`player/moves/jump`, grows with Options > Size): over a car, not over a van.
- Vehicles can be stood on: bonnet, roof, boot (`PlayerBody.deck`). They carry the player along up to 9 m/s, then drive away from under them.
- Jump in front of something climbs it, up to 3 m: walls, sheds, parked vans, and fences, over which one comes down on the other side (`OsmMap.fence_top`).
- Whole fronts of houses, up to 21 m, only with developer mode and Options > Graphics > Tools > **Climb houses**. The cheat Suction cups still does it too, since it was earned.
- Test: `only=obstacles`.

## Console

- F7 in developer mode, or Options > Graphics > Tools > Console; the key can be changed. Tab completes, up and down bring back old lines. 29 commands, `help` lists them.
- Among them: `tp garage`, `tp mission`, `car van`, `give all`, `heat 3`, `time 21:30`, `weather storm`, `mission <id>`, `skip`, `own`, `tow`, `climb`, `speed 50`, `set <setting> <value>`.
- `set` takes only what the menu would take. With others in the city only the harmless ones work. Cheats stay locked in story mode until the story is told; the rest is not.
- Test: `only=console`.

## Pictures on the maps

- Places and things on the city map and the small map are pictures instead of letters and dots: burger, martini glass, barber pole, petrol pump. Food, bars and businesses go by their sign: pizza, coffee, ice cream, beer, dice, washing machine.
- One sheet, drawn for this game by `tools/make-map-icons.py` (`assets/icons/map.svg`, `MapIcons`). On the small map the important ones are drawn first, and the others only where there is room.

## Underground: no stairs without an end

- In the large Stuttgart 16 of 39 stairs in the pavement ended at a dark wall, in the small one 13 of 21. An entrance was only joined to a station whose middle was within 130 m, and platforms are long.
- Now the distance counts from the platforms. Stairs far from any mapped platform, because it lies outside the map, get a small station on their tracks. What is still left leads to the nearest station.
- A stair without room for a passage of its own kept the heading of the station instead of its own, and the step underground never came.
- Two stairs were blocked by a building site fence and by a bicycle rack. The generator keeps fences, barriers and street furniture out of them (`by_well`); this needs the new library, and worlds made before keep theirs. There the button works along the whole flight.
- Test: `only=below` walks down every one.

## Malls

- Up to three made-up shopping malls per city (`Malls`), behind the walls of its largest buildings: one in the small Stuttgart, two in the large one, one in Musterstadt. Found at the start of a world in 0.1 to 0.3 s, always the same ones. Real malls are not looked for: the map has their outlines at best, and no plan of the inside.
- Two to four entrances on different sides of the same building: black stone, brass, a canopy with the name, panes that slide. Walking on into the glass is enough, the button works too. Whoever goes in by one can come out by another.
- Inside (`Mall`, a `House` with two floors) is a layer of its own like stations and shops, and the city is not drawn meanwhile. A hall of 58 m with a void, a globe, a fountain, two pairs of escalators and 21 to 23 shops with glass fronts. It is built when somebody enters, 0.25 to 0.35 s, behind the cut to black.
- New kinds of rooms: furniture, electronics, shoes, books, games. Groceries, pharmacies, cafes, clothes, the barber and a jeweller are those of the streets, and so are their counters, prices and tills.
- People on both floors walk over the escalators and keep to the right side of them. From below nothing of the upper floor is drawn. The rail can be jumped; the floor below is 4.6 m away.
- **Robbery**: till or showcase starts the alarm. After 3 s shutters close all shops but the one the player is in, security (three, armed) stops being polite, and the police come in by the door next to their car and up the escalators, four at most. Afterwards the mall is shut for a while.
- **At night** it is closed. One can break in: no customers, little light, three guards. The alarm waits until one of them looks.
- With Options > interiors off the doors stay shut. Missions do not use malls yet.
- No new library needed. Test: `only=malls`. Pictures: `tests/shot.tscn` with `scene=mall spot=u,v,floor`. Console: `tp mall`.

## Shadows indoors

- Options > Graphics > **Shadows indoors** (`room_shadows`), desktop only, on by default, needs Lamps: all real. Shops, offices, malls and stations.
- There were four lamps with shadows before, but walls threw none and the painted light filled the rest. Now the eight lamps next to the player throw them, of walls, furniture and people, and 58 % of the painted light makes room for real light.
- Real time and not baked: rooms are put together when somebody enters, so there is nothing to bake from. The engine keeps a shadow map until something moves in it, and a light now stays at its lamp as long as it is among the nearest. That is most of what baked light would have saved.
- The reflections of wet streets are off below ground. They drew speckled streaks over tiled floors.
- Not measured on a real graphics card.

## The legend of the city map

- It ran off the bottom of a 720 pixel screen. Its rows now move together until all of it fits. Shops inside malls are not listed, since they are on no map.

## The fire brigade arrives

- It used to have one throw of the dice per fire (55 %), lost for good if an engine was still out. And four engines in ten never arrived: they started on a lane that led the wrong way, in streets too narrow for a lorry to turn round.
- Now nine in ten fires are called in after 5 s, and again every 25 s while nobody has. A call waits up to 40 s for an engine.
- **One in four vehicles that blow up** brings an engine. The wreck burns until they are there; before, it was often out first and they drove home.
- Engines and ambulances start on a free lane that leads towards the place. An engine that gets no nearer for 10 s, out of sight, starts again from elsewhere, three times at most.
- Measured in the small Stuttgart, from call to hoses: 34 of 38 arrived, half of them within 22 s. Before: 19 of 31.
- No engine comes while the player is the fire brigade. Test: `only=fire`.

## Bridges

- **Gaps in wide bridges are closed, in every era.** The map has each carriageway, tram track and footpath of a bridge as its own line, and each got its own slab with air in between. Neighbours up to 7.5 m apart on the same level now share one deck (`core/src/gen/decks.cpp`); railings stand only at the outside.
- **Nocturne: road bridges become through arches** of pale stone, with hangers, ties across the road, half suns, and a fluted pylon at each corner. Guardians only on bridges wider than 11 m.
- **Nocturne: bridges between towers**, 18 m and more above the street: closed halls of green copper, or open decks on chains. Not more than two per house, none through another house. Generator option `bridges` (0 to 1) in `eras/nocturne.json`.
- **Nocturne: guardians and pillars on towers**: two pillars beside the gate, a figure above it and two on the roof. Own design: wings in steps, a crested helmet, a lamp in both hands.
- Nothing of it has collision beyond the decks themselves. Nobody walks on the high ones.
- **Needs new libraries on every system, and worlds made again.** Old worlds keep the bridges they have.

## Two more ways to draw the city (on trial)

- Developer mode > Tools > Paint > **Drawn as**, also on F6 in Nocturne: *black and white plate* or *gouache*.
- **Plate**: black masses, airbrushed grey, white windows. Works **in every era**: outside Nocturne the houses keep their own facades and windows and get the light of the dark films. F6 opens the paint there too while it is on.
- **Gouache**: ochre, brick, plum and sea green at the foot, black at the top. Nocturne only.
- Both light a wall from the street and not from the sky: brightness falls with height, a half round of light stands where a lamp could be, and two houses in three carry the hard edge of a shadow that no building throws. Street lamps get a smaller cone with a sharp rim. What looks down is lit, what looks away from the light is nearly black.
- No extra pass: it is done in the surfaces (`dc_colour`, `dc_stage` in `shaders/paint.gdshaderinc`) and in the picture's last step (`plate` in `shaders/screen.gdshader`). Frame rate on a real graphics card not measured.
- Brightness, saturation and window light from the same page still apply. The sliders for brightness and saturation in Options > Graphics come on top.
- Signals are grey in the plate. Red and green differ by place only.

## A place on the map, and a way out

- **Map server**: `85.215.128.121` is the main one, the public servers are the fallback. `/v1/health` with 5 s patience decides, and that counts for five minutes (`MapMaker.up()`). New routes: `/v1/name`, `/v1/tile`. Set-up: `docs/map-server.md`. Nothing answers under `/atlas` there yet, so right now everything takes the fallback.
- **Choose on the map** (NEW CITY, `scripts/ui/map_picker.gd`): the map moves under a frame as large as the city will be, 300 m to 4 x 4 km. Mouse, fingers, keys, controller. Cities there already are drawn as squares. Streets are dark, as they should be (`map_paper.gdshader`).
- **Point at it on the map** (NEW WORLD, below YOUR ADDRESS): a pin in the chosen city. There is your start and your safe house.
- Pictures are fetched only for what is on the screen and kept for 30 days (`user://cache/tiles/`, 4000 at most). That is what OpenStreetMap asks for.
- **Missing houses are built** (`core/src/gen/core_houses.cpp`, generator option `core_houses`): where fewer than 24 houses stand at a pavement, the missing ones of these are put on free ground beside a street, nearest to the middle first: hotel, garage, pub, restaurant, pawnbroker, pharmacy, police, hospital, warehouse, office, clothes, bank, kiosk, hairdresser, jeweller.
  They go into the map data, so walls, signs and rooms come by themselves. Not on water, pitches, car parks, graves, slopes over 2.5 m or other houses. **Needs new libraries on every system, and a city built again.**
- **FIX ME** in the menu (`scripts/game/unstuck.gd`, `unstick` in the console): the nearest free spot of the street, with the vehicle if it has wheels. Asked again within 30 s it goes further. Not while arrested, falling or on a train. A hint appears after 6 s of trying without moving 0.8 m, once in 45 s.
- **The loading screen talks** (`scripts/ui/waiting.gd`): about 37 lines on the work at hand.
- Tests: `only=core,unstuck,maker`.

## Building styles by country: North America

- `regions/<id>.json`, one file per part of the world, read by `scripts/world/region.gd`. It names its countries, and may hold places with ways of their own (New York, San Francisco). A country without a file builds as ever. Other eras ignore regions.
- **What the map says always wins.** The file fills what it leaves out: walls and colours, storeys, roofs. Houses are sorted into tower, office, block, row, house, shop and works (`region_kind()` in `core/src/gen/region.cpp`), by use, height, size and whether a neighbour touches them.
- **Houses**: cornices with brackets, steps with rails up to the door, bay windows, porches, wooden water tanks on roofs over 15 m, more fire escapes and window coolers. Wooden houses with grey shingles in the suburbs, brick and brownstone in New York, painted wood with bays in San Francisco.
- **Grounds**: loosely built quarters stand in lawn instead of pavement. Wires run on wooden poles along streets with small houses, not in New York.
- **Signals** hang on an arm beyond the junction, in yellow housings. Each of them has a further field in `traffic.json`: `arm`.
- **Markings**: green cycle lanes, a yellow line at the left edge of one-way roads. Double yellow in the middle was there already.
- **Signs**: YIELD, DO NOT ENTER, ONE WAY on both faces at either end of one-way streets, no parking, diamonds for warnings and crossings, MAXIMUM in Canada. Painted by `tools/paint-signs.py` into the free rows of `signs.png`.
- **Street names** at the corners, shortened as they are there (W 11th St). Green plates, white ones in San Francisco. `emit_name_signs()` places them, `road_boards.gd` paints the nearest.
- Speed limits in Britain no longer come on American plates.
- Houses mapped as outline and part at once are no longer dropped. In Wall Street the top of a tower hung in the air without its shaft. Applies to every country.
- Yellow taxis. Roofs beyond the edge of the map are grey.
- Not done: school buses, French signs in Quebec, painted kerbs.
- **Needs new libraries on every system, and cities built again.** Test: `only=regions`.

## Building styles by country: France, Britain, Italy, Spain, Québec

Four more files beside `godot/regions/us.json`, and one more place in it. A city has to be built again to get them.

- **France** (`fr.json`): rendered houses in cream and limestone, slate roofs, shutters, iron rails before the windows. Paris
  goes its own way: five to six storeys, zinc roofs that rise steeply behind the free walls with a window every three metres,
  rows of chimney pots between neighbours, and iron balconies along the whole second and last floor. The South has tiles and
  more colour.
- **Britain and Ireland** (`gb.json`): brick terraces under slate, chimneys, bay windows on the ground or through two floors,
  grass before the houses. London is higher and built of stock brick and stucco, Scotland of sandstone. Ireland shares the houses, but not
  the signs.
- **Italy** (`it.json`): ochre, salmon and terracotta, shutters everywhere, low tiled roofs, washing on the line. Rome and Tuscany mix
  their own colours.
- **Spain** (`es.json`): a small balcony at every window, awnings over some, coolers over most. Barcelona is flat-topped and tall, the
  South white.
- **Streets**: GIVE WAY, double lines and zigzags in Britain, where orange globes stand at the zebras; sharks' teeth and SENSO UNICO in
  Italy; the square one-way plate and the red frame of the town sign in France; yellow kerbs and blue parking bays in Spain. Street names hang on
  the houses: blue enamel in France, capitals on white in Britain, marble in Italy. Where no house is near, they get a post. Post boxes and
  telephone boxes in Britain are red and round, and red and square.
- **Québec**: ARRÊT on the sign and on the asphalt, no words on the other signs, SORTIE on the motorway. The border is a polygon that follows the
  Ottawa river closely enough to leave Ottawa in English.
- **How**: `region.h` knows two more roofs, `ridge` (along the street) and `attic` (Paris); big crooked houses in the South get low tiled slopes
  around a flat middle. What hangs on the walls is `Fronts::Habits` (`core/src/view/fronts.h`), from `fronts` in the file. Signs are looked up by
  a list of prefixes, `qc us` for instance. New ones come from `tools/paint-signs.py`.

## Stadiums and arenas

- **Before**: an outline with a few grey slabs in it, as the map has nothing more. `leisure=stadium` without a building was a meadow.
- **Now** (`core/src/gen/arenas.cpp`, part of `works`): around the biggest pitch inside a stadium, rays go outwards. Where a ray meets what the map draws
  as grandstand or stadium (or as a long plain building beside the pitch, or as a building all round it), there is a stand: front wall, rows that rise more steeply towards the back, stairs, a glass band between two tiers, seats
  in two club colours, a façade with storeys, gates in closed rings. Depth and height come from the map. The stairs run from the grass to the last row, in steps one
  can walk; the seats begin behind a wall of 1.2 m. Behind the last row it goes down.
- Roofs and parts that the map has over the real stands are dropped, or they would lie on top of ours. Without any stands on the map, small
  terraces go beside the pitch where there is room.
- **Countries** (`arena` in `regions/*.json`; Germany and everyone else: the default in `arenas.cpp`): Germany a roof all round on masts, glass at its
  edge; England separate stands with posts in front and a deep coloured fascia; France a curved roof and fins; Italy and Spain open bowls with
  a roof over one side; America open, brick, floodlight masts.
- **Halls**: a stadium or sports hall of 2,400 m² and more without a pitch becomes a drum: glass and columns below, panels with fins, a band of light,
  a shallow dome, a canopy and the name towards the street.
- Scoreboards behind both ends, hoardings around the pitch, two lamps over the grass at night. The name is the map's with "Names: real", else an invented one.
- **Pitches**: American football has yard lines and the fork, baseball a diamond. Before, American football was marked out for soccer.
- **Not there**: spectators, and a game.

## Building styles by city, and the North

- **Places** in `regions/*.json` now carry the large cities, capitals first: Berlin, Hamburg, Frankfurt, Munich, Cologne; Edinburgh, Cardiff, Manchester,
  Bath, Wales; Washington, Chicago, Los Angeles, Boston, Philadelphia, New Orleans, Miami, Seattle, Toronto, Ottawa; Lyon, Strasbourg, Lille,
  Bordeaux; Milan, Venice, Naples; Bilbao, Valencia. London, Paris, New York, San Francisco, Rome, Barcelona and Madrid had theirs.
- **Germany** (`de.json`) is marked `only`: outside those five cities houses build as they always did.
- **The North** (`nordic.json`): Sweden, Norway, Denmark, Finland, Iceland. Stockholm in ochre and rust with low metal roofs, Gothenburg, Malmö, Copenhagen
  and its brick, Oslo, Bergen's gables, Helsinki; timber houses in red, white and yellow with white corner boards elsewhere. Swedish signs are
  yellow where others are white.
- **New shapes** (`region.cpp`): gables to the street, plain, stepped or curved; dormers; corner turrets with a cone or a dome; corner boards.
- **Trees**: a region may say which ones line its streets and fill its parks (`trees`). Palms are new, for Los Angeles, Miami, Barcelona, the South.
- **Wales**: ARAF on the asphalt.

## Fountains and statues

- **Where**: only where OpenStreetMap has them: `amenity=fountain` as a point or an outline, statues, sculptures, busts, obelisks, columns, steles. In a district of
  Rome or Paris that is a few dozen. What remembers the dead is left alone, as with the sights.
- **Generic**: nobody in particular stands on the plinth. Thirteen figures: a statesman, a scholar, a winged victory, a guard, one who sits and thinks, a
  bust, a rider, a lion, a fish, and four modern ones. The map decides where it knows something (`artwork_type`, `memorial`, `material`, `height`,
  `direction`, a lion in the name), a number made from the id does the rest, so a statue is the same one tomorrow. Bronze, green bronze,
  sandstone, marble, steel, red lacquer, and some gold.
- **Made where**: plinths, steps, basins, bowls, obelisks and columns by the generator (`core/src/gen/monuments.cpp`); the figures are models from
  `tools/build-statues.py`, packed by `tests/pack_statues.gd` into `assets/models/statues.res`, each with a simpler one for the distance
  (`scripts/world/monuments.gd`).
- **Water**: a basin follows the outline on the map, with a rim one can sit down on, if one could sit down. Jets and curtains are moved by their
  shader and cost one draw call per fountain. They stop when snow lies. One hears them from 26 m.
- Fountains one drinks from stand where drinking fountains already stood.
- **The question to OpenStreetMap has changed:** a map server needs `server/queries/5.txt`. Cities that are already built have to be built again.

## Network log

- **Where**: `user://logs/network.log` (the run before: `network-old.log`), the engine's output with `[net]` in front, and the console (F7). `net` shows the last lines and
  the path of the file, `net off` keeps new ones from appearing by themselves. Code: `scripts/net/net_log.gd`.
- **Map data**: every request with its address, the answer, size and seconds, or why there was none: name not found, cannot connect, TLS failed, no answer
  in time, HTTP code with what the server said. Also which server is asked instead, and what was known from before and not asked at all.
- **Steam**: start, relay network, lobby, who comes and goes, why a guest was sent away (protocol, version, full), messages that were not sent, connections that
  failed, the end and its reason. Every ten seconds per connection: messages and bytes both ways, ping, quality, what waits. Ping and quality are GodotSteam's.
- **Not in it**: chat, names, network addresses of players. Of Steam's numbers the last four digits.
- The file says where one plays. The reports for GitHub therefore leave `[net]` lines out.
- Test: `only=maker`, `only=net`, `only=console`. Over real Steam it has not run yet.

## Closed streets on slopes

- A street closed for a market or a festival was closed in one direction only when it climbs more than 3 m: the opposite lane was compared with the height of the
  beginning. Now with the height beside it, and a street stays open where closing both directions would leave cars no way on (`close_block` in `core/src/traffic/traffic_sim.cpp`). Needs new libraries. Found by a test that failed one time in nine.
