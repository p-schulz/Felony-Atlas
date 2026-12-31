# Building tags

What the generator reads about buildings, and what it makes of it. Code: `godot/core/src/gen/walls.cpp` (materials, arcades, doors, porticoes), `buildings.cpp` (walls and roofs), `core/src/view/fronts.cpp` (what sticks out of a front). To compare with how it was: `node tools/bake-map.mjs … --tags 0`.

Always used: `building`, `building:part`, `building:levels`, `building:min_level`, `height`, `est_height`, `min_height`, `roof:shape`, `roof:height`, `roof:levels`, `roof:orientation=across`, holes, `addr:street` (which way a house faces), `shop`, `amenity`.

New, with the number of buildings that have it in the 17 cities of the game (46,000 buildings and parts, churches left out):

| Tag | Found on | What it does |
|---|---|---|
| `building:colour`, `building:facade:colour` | 5,300 | The front in the nearest of 28 colours, `#rrggbb` or a CSS name. Texture and dirt stay |
| `building:material` | 4,400 | Brick, plaster, concrete, sandstone and other stone, timber framing, wood, glass, metal. Six new facades were painted for it |
| `roof:colour`, `roof:material` | 4,700 / 3,800 | Tiles, slate, copper, sheet metal, glass, grass, concrete, in the nearest colour. Red is always the red of tiles |
| `start_date`, `year_of_construction`, `construction_date` | 6,700 | The front by age where no material is given: stucco or stone before 1915 (some timber framing before 1830), brick or plaster until 1950, then plain or concrete, modern fronts from 1990 |
| `roof:shape` | 700 | `mansard`, `gambrel`, `half-hipped`, `side_hipped`, `saltbox` (also double and quadruple), `round`, `dome`, `onion`, `cone` have their own shape, in any spelling |
| `roof:direction`, `roof:orientation=along` | 520 / 150 | Sloped roofs fall to the right side, ridges run the right way. Numbers and compass points |
| `entrance`, `door` on the nodes of a building | 5,200 | Doors where they are: front door, larger main entrance, back door, garage door |
| `building:architecture` | 300 | Cornices, pilasters, pediments over windows. Large public houses in a classical style get a portico, over the main entrance if there is one |
| `covered=arcade`, `covered=colonnade`, `tunnel=building_passage` | 70 / 90 | The ground floor is open there: arches on piers, or columns. One can walk through, and shops lie behind |
| `building:part=column` | few | A column, solid |
| `heritage`, `historic`, `castle_type` | 1,400 | Old front where nothing else is known; no billboards, no air conditioners |
| `building:shape` | 28 | `cylinder` is round, `dome` and `sphere` are domes |
| `window=no`, `building:part:verticalpassage` | 32 / 53 | Walls without windows |
| `building:part` as a multipolygon | unknown | Parts with courtyards. The map server is asked for them now: query 4 |

Where it stops:

- `cross_gabled` and `crosspitched` become a plain gable, `sawtooth` and `many` a flat roof. `building:shape=arch` is ignored. A sphere is a dome.
- An arcade needs a mapped way along or under the edge of a house. In the middle of Munich one colonnade finds no house and stays a footpath.
- The city data that comes with the game was fetched with the old query. Parts with courtyards appear in cities fetched from now on.
- Not read, since hardly anybody maps it or nobody would see it: `roof:angle`, `building:cladding`, `balcony`, `building:levels:underground`, `air_conditioning`.

How much it changes depends on the city. Buildings with a mapped colour or material: London 1,981 of 3,558, New York 1,730 of 2,314, Tübingen 1,125 of 2,581, Karlsruhe 951 of 2,816, Stuttgart 90 of 3,173, Barcelona none.
