# Plan: the mechanics that make it an open world

Fourteen features, in the order they were built. All of them are in. Left out on purpose: multiplayer and walk-in interiors.
Order: first what the others lean on (the map, the route, what the police know), then what fills the
streets, then what is collected. Every stage is one commit that runs on its own.

| # | Feature | How it works | Where |
|---|---|---|---|
| 1 | City map with route | M, the map button or D-pad left opens the whole city: districts, places, vehicles worth having. A click sets a marker. The way along the streets shows on both maps. | `ui/city_map.gd`, `game/route.gd`, `core/src/world/streets.*` |
| 2 | Smarter police | They go where the player was last seen and search from there. They know the car and the jacket they saw. One of the two changed: half the heat, and they have to come close. Both changed: gone. | `game/classic.gd` |
| 3 | Roadblocks, spike strips | From heat 4, ahead on the street the player is driving down. Flat tyres stay flat until a garage fixes them. | `game/blocks.gd` |
| 4 | Witnesses | Nobody saw it, nobody comes. Pedestrians call the police (stop the call and it never happened), film, or hit back. | `game/witness.gd` |
| 5 | Vehicle jobs | Taxi fares, patients for the ambulance, wanted drivers for a police car, fires for the fire engine. CAPS LOCK, RB or the button starts them in the right vehicle. | `game/duty.gd` |
| 6 | Swimming | Stamina for about 60 m. Then it is as before. | `player/player_body.gd` |
| 7 | Shop robberies | With a gun at the counter. Money comes in steps while the alarm runs; some owners have a gun of their own. | `game/places.gd`, `game/holdup.gd` |
| 8 | Businesses | Bought once, pay every day, get attacked now and then. | `game/trade.gd` |
| 9 | Car theft with a market | A buyer wants three particular vehicles. Damage lowers the price, all three bring a bonus. | `game/trade.gd` |
| 10 | Wardrobe and garage in safe houses | Jackets that were bought once, room for two vehicles. | `game/places.gd` |
| 11 | Faction territory | Each faction holds districts, tinted on the city map. Its people greet or shoot, by standing. | `game/turf.gd` |
| 12 | Hidden packages | Twenty per city: roofs, bridges, courtyards, shores. | `game/finds.gd` |
| 13 | Stunt jumps | Ramps, vehicles that leave the ground, slow motion, distance. | `game/stunts.gd` |
| 14 | Rampages | One minute, one weapon, a number. Against gangs and vehicles. | `game/finds.gd` |

For all of them: German text, kept with the world, keyboard, controller and touch, an achievement with
a cheat where one fits, and a check in `tests/tests.gd` for what breaks silently.
