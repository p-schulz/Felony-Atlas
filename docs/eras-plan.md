# Plan: eras

Status: **stage 0, the first half of 2089 and the paint, towers, facades, vehicles and clothes of Nocturne are built, as an experiment.** Everything else is a plan. Sizes marked *est.* are estimates.

**To see it:** Options > Graphics > Tools > Developer mode on. Then New world > Era > 2089 or Nocturne, choose a city, create. Developer mode is off in a fresh game and nothing of this shows without it; a world of another era is not opened either. "Today" is the same as before, down to the bytes of a generated city (a test and a comparison of two cities say so).

The same real streets in another time: a neon city with hovering cars, a black city of hats and towers without a year, or horse carriages under coal smoke with hats that need their own right of way. The map stays real. Everything on it is dressed.

The films and games everybody thinks of are a mood, not a source: no names, logos, vehicles, buildings or quotations from them. Own companies, own cars, own signs, as everywhere else in this game.

## 1. The four eras

| | **1890: Coal** | **Nocturne: no year** ([plan](deco-plan.md)) | **Today** | **2089: Neon** |
|---|---|---|---|---|
| Light | gas lamps, few and yellow; sooty air | black walls, a sky like rust, peach windows | as it is | rain, haze, signs brighter than lamps |
| On the road | carriages, carts, horse buses, high wheelers | long black bonnets, white-walled tyres | as it is | cars that hover 0.6 m up, a few old ones with wheels |
| Rails | horse trams, steam trains | streamlined trams with one lamp | as it is | the same rails, sleek stock; traffic lanes in the air above main roads |
| Buildings | brick, plaster, slate, chimneys that smoke | towers in steps, six systems of facades, roofs one can tell apart | as it is | today's city, built higher: storeys on top, pipes, bridges, screens |
| Ground | setts, mud, horse droppings | dark asphalt that mirrors, violet pavement | as it is | wet asphalt, light strips, steam from grates |
| People | top hats, bowlers, bonnets, long skirts, moustaches | felt hats, trench coats, gowns, caps; men with broad shoulders | as it is | clear raincoats, light on clothes, masks, umbrellas with a lit shaft |
| Police | on foot and on horseback, whistles | black and bone, a red lamp | as it is | hovering cars, drones instead of the helicopter |
| Weapons | cane, revolver, double-barrelled shotgun, dynamite | as today, other models | as it is | the same classes with light and other sounds |
| Phone at the booth | a messenger boy with a telegram | as it is | as it is | a screen that talks |
| In the air | a balloon | an airship with a searchlight | helicopter | hovering traffic, large advertising ships |

Hats of 1890 follow standing: the richer the district, the taller. They fall off in a ragdoll and roll away. Somebody collects them. That is a side job.

**What an era leaves out**: 1890 has no motorways, traffic lights, airports, petrol stations, underground or cash machines. The road of a motorway stays as a wide country road; an airport becomes a field with a racecourse. Nocturne leaves nothing out. Mapped things without a counterpart are skipped, not renamed.

**Nocturne took the place of 1926** (decided). It has no year, so nobody has to ask what a German city looked like in which one: no party symbols, no uniforms of any movement, no real persons. Phones, taxis and computers stay, and with them the story.

## 2. What the code gives us, and what it does not

| Fact | Consequence |
|---|---|
| The generator is C++, takes its settings from `Options` (`core/src/gen/model.h`) and needs about 2.3 s for 1 km of Stuttgart. | Good. A city per era can be made on the player's machine; no four packages to ship. |
| The raw map data of the listed cities comes with the game (`godot/cities/*.osm.gz`), and new places are cached. | Good. The ready-made packages (`godot/maps`) stay "today". Stuttgart's raw data now comes along as well (2.3 MB); the tutorial town exists only ready-made and stays today. |
| Buildings are built from few materials: six facades, chosen in one function (`facade_for` in `buildings.cpp`). | Good. That function is where an era decides. |
| Materials are a table read at load time (`materials.gd`). | Good. Textures, colours and roughness can be swapped without touching meshes. |
| Festivals already change light, trees, decoration and clothes by a name (`Seasons`, `Festive`, `Costume`). | Good. The pattern for eras. They are independent: Christmas in 1890 is allowed, and will be asked for. |
| Vehicles: 13 sculpted bodies built by a script (`tools/build-models.py`), wheels as separate parts. | Nocturne has twelve of its own (`tools/build-deco-cars.py`). For hover cars the wheels are left out and a glow comes in. |
| Neon signs, wet reflections, light shafts, haze and rain exist. | Good. Half of 2089 is switching on what is there. |
| Horses do not exist. Animals are small, stand alone and pull nothing. | New work: a skeleton with four legs, gaits, harness. Trailers (`trailers.gd`) already know how to be pulled. |
| Traffic in C++ knows lanes and types (`VType`), one level per road. | Hovering low changes nothing. Traffic in the air needs a second level: copies of main roads at 18 m, for looks only. |
| Story: 29 missions, whose texts speak of cars 75 times. | The main problem in words. See section 4. |
| Music, radio and engines are recorded for today. | Audio is made by the author and colleagues. Each era needs its list; until then the radio is silent in 1890. |

## 3. How it is built

**An era is a data file**, `godot/eras/<id>.json`. Nothing in the code asks "is it 1890?"; it asks the era for what it needs. As built so far (`scripts/world/era.gd` reads it, `eras/2089.json` is the example):

| Key | What it does | Where |
|---|---|---|
| `generator` | shares of houses that grew, have pipes, screens, light strips; of pairs with a bridge | `core/src/gen/era.cpp`, `buildings.cpp` |
| `surfaces` | tint, roughness and light per material | `materials.gd`, `looks_of()` |
| `light` | sky, haze and light, by the height of the sun | `daylight.gd` |
| `air`, `gloom`, `damp` | how near the haze is; how dark noon is, so that lamps burn; how wet streets always are | `world.gd`, `weather.gd` |
| `weather` | how much likelier which weather is | `weather.gd` |
| `lamps` | colours of street lamps, one after the other | `city_lights.gd`, `world.gd` |
| `cars` | height above the ground, colour of the light below | `agent_view.cpp` |
| `paint` | the city is painted, not built: where the light side looks, strength, ribs, colours of shade, edges and windows | `paint.gdshaderinc`, `World._paint()` |
| `people` | share with light in their clothes | `person.gdshader` |

"Today" has no file: it is the absence of one, so that nothing can change it by accident. The era is written into the map package; the save repeats it for the menu, and in multiplayer it comes with the package. The larger picture, with what is still to come:

```
eras/1890.json
  generator   options for C++: facade weights by building type, roofs, extra storeys, road surfaces, markings, which objects
  materials   table of replacements: facade_residential -> facade_plaster_1890 ...
  light       tint, haze, lamp type and spacing, night colour, grain
  traffic     vehicle types and how often, speed, side cars, density
  people      weights for tops, skirts, hats, hair, beards, colours
  police      livery, vehicles by star, what they shout
  weapons     which exist, their names and models
  words       car -> automobile, phone -> telegraph ...
  absent      object kinds that are not placed
```

Two layers, because they cost differently:

1. **Shape** (generator): storeys, roofs, chimneys, bridges between houses, what stands in the street. Fixed when a world is created; part of the package name (`stuttgart-1890.fmap`), made once and kept.
2. **Skin** (at load): textures, light, vehicles, clothes, words, sounds. No new package.

- **A world has one era for good**, chosen beside the city under NEW WORLD. Saves store the id; old saves are "today". No switching in a running world: parked cars, jobs and prices would all have to change.
- **Multiplayer:** the id goes into the greeting. A guest makes the package itself from the same data and the hash is compared, as today with the seed.
- **Memory:** only the textures of the current era are loaded. *est.* 15 to 25 MB per era on disk, against 48 MB of textures now.
- **Festivals** get an entry "from which year on" per thing (no plastic pumpkins in 1890).

## 4. Missions and rules

- Mission data gets **roles instead of things**: "a vehicle to steal", "the caller", "the pursuit". Each era fills them. Texts use the word list, and where that sounds wrong a mission has its own line per era.
- First each era offers contracts, races, deliveries, robbery, bounties, taxi or cab work, and the mission editor. Those are generated already. The main story remains in "today" until an era has earned its own: six to eight missions each, not twenty-nine rewritten ones.
- **Horses:** they have a will. They slow down by themselves, shy at shots, cannot reverse for long, and are not hurt: hit one and it throws you off and leaves. No achievement for harming them.
- **Hover cars:** softer springs, longer braking, no skid marks, drift sideways in corners. They glide over kerbs, not over walls. Low walls and water are a question for playing: over water is fun and breaks every chase.
- **Wanted level** in 1890: a whistle calls whoever hears it. Escaping is easier, being recognised by the hat is not.

## 5. Order

| Stage | What | Size *est.* | Looks like |
|---|---|---|---|
| 0, **built** | Era files, `Era` class, id in world, save and menu, material swap, generator options, tests. "Today" must look the same as before. | small | nothing new, on purpose |
| 1, **built** | **2089, first half**: light, haze, rain, signs and screens, raised storeys, pipes, skybridges, hover cars, clothes with light | medium | the first picture to show |
| 2 | 2089, second half: air lanes, drones for the police, advertising ships, interiors, weapons' looks | medium | |
| 3, **begun** | **Nocturne**, in six stages of its own: [deco-plan.md](deco-plan.md) | medium | paint, towers, facades, vehicles, clothes, searchlights, skyline and airship are built |
| 4 | **1890**: horse with gaits, carriage, cart, horse bus, horse tram, smoke from every chimney, gas lamps, the hats | large | the largest one |
| 5 | Words and roles for the story's data, side jobs per era, own missions, achievements | small, per era | |

**Why 2089 first:** most of what it needs exists (neon, wet streets, haze), hover cars are simpler than horses, and it shows best in a trailer. **Why 1890 last:** a horse that moves badly is worse than no horse, and it is the only part with a real chance of failing. My estimate: 75 % that it looks right at the second attempt.

Stages 0 and 1 are the test. If the second era does not feel like another game after stage 1, the others will not either, and the time is better spent elsewhere.

## 6. Risks

| Risk | Answer |
|---|---|
| Four games to maintain. Every new feature has to ask itself what it is in 1890. | An era lists what it has; anything unknown is absent. No era blocks a feature for today. |
| Real cities of 1890 looked different: many streets did not exist. | We dress today's map and say so. Old map data (OpenHistoricalMap) is thin; perhaps later. |
| Raised storeys hide the player. | Cut-away and the turning camera exist; bridges between houses only above 12 m. |
| Haze, screens and rain cost frames, on phones first. | Screens are emissive textures, not lights. Smoke of distant chimneys is one card each. Same presets as now. |
| Delays version 1.0. | Eras are an update after 1.0, or its headline. Not both. |

**Decided:** 1.0 ships with today's city. Eras are in it, behind developer mode, until one of them is worth being shown.

## 7. To decide

1. After playing 2089: does it feel like another game? If not, stop here.
2. Hover cars over water: yes or no?
