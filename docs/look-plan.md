# Plan: the look of the reference pictures

Eight pictures of another prototype (day, dusk and night, tilted camera), compared with the code and with our own
pictures from the same angle. Nothing of this is built yet.

We take light, materials and kinds of objects. We make our own textures, models, names and signs, as with everything else here.
German streets stay German: no yellow centre lines, no yellow cabs, unless a town is over there.

## What is missing

**A** absent · **W** there, but weaker than in the pictures

| # | Feature | | Today |
|---|---|---|---|
| | **Light and colour** | | |
| 1 | Nights that stay readable: violet-blue shade against amber lamps | W | Shade falls to black, trees and fronts are silhouettes |
| 2 | Lamp light in wide, soft pools with an edge | W | Bright spots that clip to white or orange |
| 3 | Dirt-brown grade by day, with haze in the distance | W | Cool, blue-grey haze |
| 4 | Ambient occlusion: dark corners, wall feet, under cars | A | Only a painted shadow below vehicles |
| 5 | Shop signs and neon that light walls, pavement and people | W | A painted glow on the ground |
| 6 | Siren light that sweeps over road and fronts, with a horizontal lens streak | W | Real point lights, no sweep, no streak |
| 7 | Light cones in mist below lamps and before headlights | A | Halos only |
| | **Ground** | | |
| 8 | Damp asphalt at night: rough highlights that break up over the grain | W | Smooth sheen, and only in rain |
| 9 | Long reflections of lamps, neon and sirens on wet ground | A | Puddles mirror the sky, not the lights |
| 10 | Dark oil blots, crack networks, large repair patches everywhere | W | All three exist, thinly spread and faint |
| 11 | Heavy pavement slabs, uneven, broken at the corners, stained along the kerb | W | Even slabs |
| 12 | Paper, leaves and small litter along kerbs | W | A few litter decals |
| | **Buildings** | | |
| 13 | Brick industrial fronts: piers, stone lintels, factory windows with small panes | A | Brick texture, flat wall |
| 14 | Roller shutters, steel doors, loading ramps as relief | W | Painted doors |
| 15 | Large lettered shop signs, vertical neon, cinema canopies with bulbs | W | Boards and blades |
| 16 | Graffiti and torn posters | A | |
| 17 | Fire escapes on fronts | A | Outside stairs, but only as ways to roofs |
| | **Objects** | | |
| 18 | Street lamps with a curved arm and a proper head | W | A pole and a box |
| 19 | Fences with bars and posts, chain link | W | A thin textured wall |
| 20 | Central reservations with concrete barriers, planting, crash barriers | A | Bare islands |
| 21 | Sports pitches: basketball hoops, goals, nets, lines that match the sport | A | An outline |
| 22 | Yards: parked trailers, crates, pallets, rubbish bags, police barriers | W | Some of these, evenly spread |
| | **Vehicles and people** | | |
| 23 | Angular cars of the 1970s and 80s: chrome bumpers, vinyl roofs, wood panels, roof racks | A | Modern, rounded bodies |
| 24 | Visible drivers and seats behind the glass | A | Opaque, reflecting glass |
| 25 | Patrol cars with a roof number and lettering | W | Paint and light bar |
| 26 | More clothes: denim, leather, checks, vests, dresses | W | Plain colours in several cuts; no patterns or materials |
| | **Interface** | | |
| 27 | Mission card in the corner: heading, place, steps, time | W | One line in the middle |
| 28 | Tags in the world: what a car is, its speed, the limit; what a suspect shouts | A | |
| 29 | Ring menu for actions (ticket, search, let go) | W | A list |
| 30 | Street name plate when turning into a street | W | Name of the district |
| 31 | Silhouette of the weapon with rounds | W | Text |
| 32 | Main menu and game menu in the same gritty look, no pixel art (asked for on 24 December) | A | Pixel letters and bevelled steel |

Already on par: the tilted camera, ink lines, round map with route, wet weather, hydrants, bushes, wrecks.

## Order

Light first: it changes every pixel, and textures judged in bad light get made twice.

All eight stages are built (24 December 2026).

| Stage | Features | How | Needs |
|---|---|---|---|
| **1 Light and grade** | 1, 2, 3, 6, 7 | `daylight.gd`: a floor for the light from the sky at night. `city_lights.gd`: lower peak, wider falloff. `screen.gdshader`: a new grade. Siren as two turning spots, streak and mist as additive faces | |
| **2 Contact** | 4 | A pass of our own that reads the depth. The engine's SSAO would do little: our sky light is written as emission, which SSAO does not darken. For phones the feet of walls are darkened in the ground shader | 1 |
| **3 The street** | 8, 9, 10, 11, 12 | `weather.gdshaderinc`: damp patches after dark and after rain, streaks from the nearest lamps, neon and sirens computed in the shader. New slabs, cracks and blots in `tools/paint`. Decals from the generator | 1 |
| **4 Neon and signs** | 5, 15, 16 | Real lights for the nearest signs (`shop_signs.gd`), canopies and vertical signs by kind of shop, posters and graffiti as decals on bare walls | 1, 3 |
| **5 Fronts** | 13, 14, 17 | `fronts.cpp`, as with balconies: made while playing, so old worlds have it at once | 2 |
| **6 Objects** | 18, 19, 20, 21, 22 | Generator. `sport=`, `fence_type=`, `barrier=` and `landuse=industrial` from OpenStreetMap; all of it can be run over | |
| **7 Vehicles and people** | 23, 24, 25, 26 | `tools/build-models.py`: four angular bodies beside the present ones, driver and seats, clearer glass. More sheets for clothes | 1 |
| **8 Interface** | 27, 28, 29, 30, 31, 32 | `hud.gd`, `beat.gd`, `start_menu.gd` and `mission_pages.gd`; new texts in German as well | |

Rules for all of them:

- Every stage ends playable, with pictures of the same places before and after: `tests/shot.tscn`, day, dusk, night, rain.
- The new light is a choice under Options > Picture > Style (`gritty`, `clean`), so the old picture stays.
- Costly parts (2, streaks, light cones, real neon) follow the existing split: full on desktop, painted or off on Android and the web.
- Load times stay where they are: nothing new is stored per building, textures are packed with the present sheets.
- Stages 1 to 5 and 7 work in worlds that exist. The objects of stage 6 and the decals of stage 3 need them generated again.
- The comparison with the web edition stays at zero differences: what the generator adds is an option, off there.

## Risks

- **Frame rate.** Contact shadows and more lights on a surface shader that already reads up to six textures. The game before stage 1 runs at a steady 60 on a
  Mac, with a lot to spare. The stages add to that; every costly part has a switch.
- **Taste.** Grade and lamp light are judged in software rendering here. They need a look on a real screen after stage 1.
- **Stage 7** is the most work for one stage, and the new cars must not look like toys beside the present ones.
