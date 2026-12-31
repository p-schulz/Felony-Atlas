# Building tags the generator does not use yet

What OpenStreetMap knows about buildings and the game ignores. Counted in the 17 cities that come with the game: 46,000 buildings and parts, churches left out (they have a generator of their own, which reads most of this). None of it is built.

Used today: `building`, `building:part`, `building:levels`, `building:min_level`, `height`, `est_height`, `min_height`, `roof:shape`, `roof:height`, `roof:levels`, `roof:orientation=across`, holes, `addr:street` (which way a house faces), `shop`, `amenity`. `start_date`, `roof:material` and `roof:colour` only decide whether a house gets the red ridged roof.

| | Tag | Found on | What it would change | Work |
|---|---|---|---|---|
| 1 | `building:colour`, `building:facade:colour` | 5,300 | Facades in their real colour. Today material and tint are drawn by lot | small |
| 2 | `building:material` (brick, plaster, glass, stone, concrete, sandstone, timber_framing) | 4,400 | The right facade instead of a random one. Glass towers become glass | small; timber framing needs a texture |
| 3 | `roof:colour`, `roof:material` (concrete, copper, slate, metal, glass, tiles, grass) | 4,700 / 3,800 | Green copper, grey slate, glass roofs. Seen from above, which is how this game is played | small |
| 4 | `start_date`, `year_of_construction`, `construction_date` | 6,700 (5,100 of them in Amsterdam) | Facade by age: stucco before 1914, plain after 1950, glass after 1990 | medium |
| 5 | `roof:shape` = `mansard`, `gambrel`, `half-hipped`, `round`, `dome`, `onion`, `saltbox` | 700 | Their own shape. Today they become a hip, a gable or a pyramid; the spellings `half-hipped`, `quadruple_saltbox` and `double_saltbox` are not understood at all | medium |
| 6 | `entrance`, `door` on the nodes of a building | 5,200 nodes | Doors where they are, main entrances larger. The data is downloaded already | medium |
| 7 | `roof:direction`, `roof:orientation=along` | 520 / 150 | Sloped roofs fall to the right side, ridges run the right way | small |
| 8 | `building:architecture` (classicism, baroque, neo-renaissance, modernism) | 300 | Cornices, columns, window frames | large |
| 9 | `covered=arcade`, `covered=colonnade` on ways; `building:part=column` | 70 / 90 | Arcades one can walk through | medium |
| 10 | `heritage`, `historic`, `castle_type` | 1,400 | Hint for old facades where nothing else is known; no adverts and air conditioners on listed houses | small |
| 11 | `building:shape` (cylinder, sphere, dome), `building:part:verticalpassage`, `window=no` | 28 / 53 / 32 | Rare. Right for stair towers and walls without windows | small |
| 12 | `building:part` as a multipolygon | unknown | The game does not ask the map server for them, so towers with courtyards miss parts | small, new query number for the server |

Not in the data of these cities often enough to matter: `roof:angle`, `building:cladding`, `balcony`, `building:levels:underground` (common, but nobody sees it), `air_conditioning`.

How much it helps depends on the city. Buildings with a mapped colour or material: London 1,981 of 3,558, New York 1,730 of 2,314, Tübingen 1,125 of 2,581, Karlsruhe 951 of 2,816, Stuttgart 90 of 3,173, Barcelona none. For Stuttgart the best sources are `roof:material` (154) and `roof:colour` (106).

Suggested order: 1, 2, 3 and 7 together, since they are the same few lines in `core/src/gen/buildings.cpp`. Then 4 and 5. Then 6.
