# Plan: a city that follows its own map

Twenty-five features. The first ones make the real map data matter, the later ones build on them.
Left out as before: multiplayer and walk-in interiors.

Order: what costs little and changes every chase first, then what moves people through the city, then what
makes it live, then what needs all of that. The underground is last: it needs a second world below the
first, and may well cost more than any other three.

| Stage | Features | Where | Needs |
|---|---|---|---|
| **0 Data** | One file `places.json` in the map package: stations, cameras, opening hours, sights, banks, fuel, stops. Read once for all stages. | `core/src/gen/pois.cpp`, `game/atlas.gd` | |
| **1 Rules from the map** | 1 speed limits and speed cameras · 2 surveillance cameras · 3 police, ambulances and the player's bad mornings from real stations · 4 opening hours, breaking in | `game/cameras.gd`, `game/places.gd`, `game/holdup.gd` | 0 |
| **2 Rails** | 7 ride trams, trains and buses · 8 steal a tram | `game/ride.gd` | |
| **3 Yesterday's news** | 21 newspaper · 19 daily rhythm · 22 dogs, pigeons, foxes | `ui/paper.gd`, `traffic_sim.cpp`, `game/animals.gd` | |
| **4 Money on wheels** | 13 armoured vans · 14 smuggling by price · 5 fuel and charging (can be switched off) | `game/vans.gd`, `game/goods.gd` | 0 |
| **5 For the player** | 6 landmark tour · 23 replay and photo mode · 24 challenge of the day · 25 start at an address | `game/sights.gd`, `ui/photo.gd` | 0 |
| **6 Traffic** | 20 jams that spread, drivers who turn off · 18 city events with closed streets | `traffic_sim.cpp`, `game/events.gd` | |
| **7 Power** | 15 turf wars · 16 crew · 17 missions without end | `game/turf.gd`, `game/crew.gd`, `game/story.gd` | 0 |
| **8 The big job** | 12 bank heists in stages | `game/heist.gd` | 0, 1, 4, 16 |
| **9 Body and load** | 10 climbing · 11 trailers and towing | `player_body.gd`, `game/trailers.gd` | |
| **10 Below** | 9 underground and tunnels as a way out | generator, `walk_grid.cpp` | all |

Rules for all of them:

- **Every town works.** Where the map has no camera, station or opening hours, the game puts some, always the same ones.
  Worlds made before this have no `places.json` and get the made-up ones.
- German text, kept with the world, keyboard, controller and touch, a check in `tests/tests.gd` for what breaks silently.
- Loading must not get noticeably slower.

Decisions:

- **Stolpersteine are left out.** OpenStreetMap lists them as memorials (129 of 168 in Stuttgart). They stand for people who
  were murdered. They are not a collectible.
- A camera reports what it sees, it does not end a chase that is already lost: from heat 3 on it only gives the place away.
- An owned safe house is still where one wakes up. Without one it is the hospital, or the police station after an arrest.
- At least one pharmacy is open at any hour, by turns, as in reality. Gun shops keep no hours. It is that kind of shop.

## State

All ten stages are done. Two things turned out differently from the plan:

- **Road tunnels stayed closed** at first: the underground is for people and trains. They opened later, on their own level right
  under the streets ([progress.md](progress.md#road-tunnels)).
- **Everything below is on one level**, 60 m under the map. Lines that cross on two levels in reality meet on one here.

How it works: [progress.md](progress.md), "The city follows its map".
