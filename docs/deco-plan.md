# Plan: dark deco as an era

Status: **stages 1 to 4, 6 and 7 (as a trial), the people and the searchlights are in the game**, behind developer mode: New world > Era > Nocturne. The rest is a draft in pictures: [deco-city.html](deco-city.html) (opens without a network). Percentages are the odds that it looks right without a second attempt.

![Stuttgart in Nocturne at night, as the game draws it after stage 3: towers, facades, signs and searchlights](images/nocturne.jpg)

The real streets as a city of the night: black masses, a sky like rust, small warm windows, needles and fins on the roofs, long bonnets, hats. It continues what the comic pages, the theme Noir and the ink look already tell. It is not the twenties and not a museum.

Films and series everybody thinks of are a mood, not a source: no names, emblems, figures, vehicles or buildings from them. Everything in the draft is drawn for this game, on the footprints of Stuttgart.

## 1. Two decisions that save the most work

**No year.** Working title **Nocturne**. Hats and running boards beside telephones, taxis, cameras and computers. So the story can be played in it: its texts speak of cars 75 times and of phones all the time, and every other era would need them rewritten. It also avoids dressing a German city for 1939 and pretending not to notice.

**Painted, not built of stone.** Every wall has one of two tones: turned to the light, a colour that fades with the height; turned away, nearly black. Ribs, panes and friezes are drawn on it with hard edges. No mist that glows: what is far away takes on the colour of the sky and stays darker than it. This is cheaper than what the game does today, as walls need neither roughness nor reflections.

## 2. What it looks like

| | Rule |
|---|---|
| **Colours** | walls violet, mauve or steel, at a tenth of their strength; shade `#02020a`; sky `#0e080f` to `#74240d`; windows peach `#ffc7a0`; halls blue `#7bb0fa`; signs red `#e01a10`. Gold only as a line |
| **Massing** | a block as wide as the plot, a slim tower on it, two or three steps back. One in two large plots gets one; the rest keeps its height and gets a parapet. 48 to 200 m |
| **Windows** | small, in pairs or threes, lit in clusters, three times as many on the dark side. Never evenly spread |
| **Roofs** | never flat on a tower. They decide the silhouette, so each is readable as a black shape |
| **Ground** | dark asphalt with long reflections, pavement in violet grey, twin lamps every 24 m |

### The kit of facades

Six systems. A house gets one by its number, for good. Each has its windows, its frieze and its usual roof, and works on any wall of any length, as the draft does on the real map.

| | Wall | Windows | Roof |
|---|---|---|---|
| **Flutes** | ribs from foot to sky, ends standing free above the eaves | three slots, folded panels between the storeys | steps full of pointed lights, a mast |
| **Sun** | a zigzag frieze every fourth storey | pairs below stepped heads | half suns of glass on all four sides |
| **Glass** | a grid of panes, each with its own gleam | the pane itself | a fin like a knife |
| **Streamline** | round corners, three lines of speed per storey, a triple fin | ribbons, portholes at the top | ribbed barrel, a mast with rings |
| **Halls** | bundles of ribs, stepped sills | round heads, three storeys high, blue | pipes of an organ, lit |
| **Fold** | great chevrons across the whole front | slots with pointed heads | shields with slits of light, one above the other |

For all: portals whose frames step back four times, a sun over the door, bronze leaves, two torches; shop windows with a fanlight and a gold line.

### On the road

One family, black above all: long bonnet, narrow upright grille, wings that stand free, white-walled tyres, three lines of chrome.

| In the game | In the draft |
|---|---|
| saloon, hatchback, estate | saloon and short saloon |
| coupe | long coupe, 5.5 m |
| police | black below, bone above, a red lamp, a spotlight at the pillar |
| taxi | amber, black roof, a lit sign |
| van, lorry | panel van with a round back |
| bus, tram | to be drawn: streamlined, a single lamp, ribs along the side |
| motorcycle | to be drawn: closed wings, side car for the police |

### What people wear

**Men have broad shoulders**, in every outfit: about a quarter wider than today, waist and hips as they are. Women keep theirs.

Eight outfits: trench coat and felt hat; chalk stripe and two-tone shoes; evening gown and long gloves; police tunic with a cross belt; shoulder suit and tilted hat; cap and bib; fur collar and cloche; uniform with chevrons. Who wears what follows district and hour: bibs at works, gowns in the evening near bars, suits by day near offices. Six in ten wear a hat, and it falls off in a ragdoll. Everyone in the story keeps face and colours and gets a cut of the time.

## 3. What is there, what is missing

| There | Missing |
|---|---|
| Era files: surfaces, light, weather, lamps, generator. A trial with **data alone** gives the sky, black walls and lit windows in the running game (last picture of the draft) | keys `facades`, `roofs`, `vehicles`, `people` |
| Houses that grow, bridges, blocks with their fronts (`core/src/gen/era.cpp`) | steps back, crowns, ornament. The draft's functions take the same input (a wall: start, direction, outside, length) and can be carried over one by one |
| Facade pictures with a relief, painted by `tools/paint-textures.py` | six new sets |
| Bodies from `tools/models/shapes.py`, thinned out by `refine.py` | six bodies. Those of the draft have 60,000 faces each and are patterns only |
| Coat, skirt, felt, flat and peaked hat as parts of people | gown and long skirt, cloche, tilted hat, fur collar, broad shoulders, striped cloth |
| Ink look, outlines | a check that both still work on walls that are painted already |

**Budget**: a tower of the draft has about 1,800 faces. In the game only what changes the silhouette becomes geometry (rib ends, crowns, portals, friezes deeper than 0.3 m); the rest goes into the facade picture. Aim: no more than 15 % more triangles than today's city, and no slower. Measured with the built-in benchmark, before and after.

## 4. Stages

Each is built, shown in pictures and committed by itself. All of it stays behind developer mode.

| Stage | What | C++ | Odds |
|---|---|---|---|
| **1. Paint**, built | `eras/nocturne.json`; two tones, height gradient and sky colour in the surface shader; sky without stars, in bands. **Sliders in developer mode, beside those of the comic picture (F6): paint brightness, default 0.1, so really dark; paint saturation, default 1; window light; how much sky the distance takes on** | no | 85 % |
| **2. Roofs and steps**, built | slim towers on blocks, six crowns, masts, portals, free rib ends, friezes | yes | 75 % |
| **3. Facades**, built | six sets of pictures for walls and windows, shop fronts, vertical signs, twin lamps, kiosks | a little, was planned without | 75 % |
| **4. Vehicles**, built | six bodies, then bus, tram, lorry and motorcycle; police and taxi | a little | 70 % |
| **5. People**, C++ part built | broad shoulders for men; hats, gown, coats, cloth; who wears what where; the cast | yes | 65 % |
| **6. Sky and horizon**, built | a ring of silhouettes beyond the map; searchlights round the start; an airship in place of the police helicopter; the tilted flight between the towers as an opening film | no | 70 % |
| **7. Your city on the story pages** | pictures of the generated world as backgrounds for the comic panels, see below | no | 65 % |

Stages 2 to 5 need new libraries. They are best built in one go, so that the Mac has to do it once.

**What came out differently**

- Added later, on request: bridges between towers, arched road bridges, guardians and pillars, and two more ways to draw it all, a black and white plate and gouache ([progress](progress.md)).
- Towers stand on four in five of the blocks that are large enough, in the centre and along main roads.
- Ribs run the whole height of a step instead of starting half way up: ends in mid-wall looked cut off.
- Ornaments are not solid. Volumes are.
- "District" is the distance from the centre, not a real quarter: money in the middle, caps further out, gowns in the evening in the middle.
- Chevrons became brass buttons. Nobody reads a chevron from thirty metres above.
- The cast keeps its own clothes; coats and skirts are longer and men are broader.
- Stage 3 did need C++: only the library knows which crown a house has, so it also says which walls. Lamps and kiosks are built by the generator, so they fall over, burn and get outlines like all others. With old libraries the walls are there but do not match their crowns, and lamps and stands are today's.
- The walls are a sheet of their own (`tools/paint-deco.py`) and no relief in the sheets of today: in memory only in Nocturne.
- Balconies, sills and satellite dishes are left out there. They belong to other windows.
- The coupe has the proportions of a long car, not 5.5 m. Lanes, parking spaces and traffic count on 4.6 m.
- No side car: the police of this game has no motorcycles. The motorcycle has the closed wings.
- Black paint is a little less black than in the draft and its edges catch some light. Real black on a black street was a hole with hubcaps.
- Trains, bicycles, e-scooters, boats and trailers are today's. So are the helicopters on the roofs: somebody may want to fly.
- The airship does not only come when called. It circles over the city all the time and comes down at heat 4. Slower than the helicopter: 20 m/s instead of 27.
- The land beyond the map is flatter and sinks into the dark. In the haze of the rest it would have glowed orange below the towers.

**Films in any city** have the light of this one since stage 6: black walls with the windows they were built with, a sky like rust (Options > Graphics > Films; `World.dusk`). Ink and the city as it is can still be chosen.

### Stage 7: your city on the story pages

Today every panel has one of the drawn places behind it, the same ones in every world. The first picture of a page is already the running city, turned to ink. This stage does that for the other panels, as stills.

1. **Find the spot.** Each place of the pages (street, yard, bridge, station, bank, harbour, roofs ...) gets a rule that looks for it in the loaded map: the target of the mission if the line is about it, otherwise the nearest that fits. `Intro` already does this for streets, towers and the phone booth.
2. **Set up the camera.** One recipe per place: height, lens, which way the light falls, how much sky. The horizon and the ground lie where they lie in the drawn picture, so that the drawn figures stand on the street and not in it.
3. **Take the picture.** Black houses and rust first, then the ink of the pages on top: palette, hatching, grain. No people, no cars, no markers, no signs with arrows. 1600 x 1000, one picture per frame, while the screen is dark or the city is turning to ink. A viewport of its own with the same world; what is global in the shaders (light, ink) is switched for that one frame only.
4. **Keep it.** In the folder of the saved world, by place, time of day, weather and season. Thrown away when the look changes. About 150 kB each, no more than 40 per world.
5. **Lay it under the panel.** `ComicPages.pic` asks for the picture of the world first and takes the drawn one if there is none. Figures, rain, smoke, balloons and movement stay as they are.
6. **Choose.** Options: story backgrounds *drawn*, *your city*, *mixed* (the default: outside your city, inside drawn). In the cutscene editor a key that takes the picture the camera sees and puts it into the panel, for missions made by hand.

What stays drawn: everything inside, things in close-up, and the prologue, because there is no world yet when it is told.

| Risk | Answer |
|---|---|
| The spot is not loaded: large cities come in tiles | only look within what is loaded; take pictures ahead of time when the player passes something that a coming mission needs |
| A wall in front of the lens, a bare field | test rays and the share of sky before the picture, three tries, then the drawn one |
| Photo and drawing do not match | the trial: three pages side by side, drawn and taken. **If the figures look glued on, this stage ends there** and the pictures are used for establishing shots only |
| A stutter at the first page | one picture per frame, aim: under 30 ms each on a phone; otherwise phones keep the drawn ones |

Order: trial with three places and one page, then your verdict, then the rest.

**State: stays a trial, by your decision. Every place outdoors is built: street, phone booth, tower, alley, bridge, houses, roof, headlights, tunnel** (`scripts/game/stills.gd`, `shaders/still.gdshader`); off by default, developer mode > Options > Graphics > Story backdrops. What it showed:

- Drawn people with their whole body looked glued on. Decided: **drawn people only in close-ups; whoever is seen whole is the 3D person**, in front of the city and of drawn places alike.
- They stand on the ground. One formula takes the camera from the drawn place: its horizon, its floor, the size of its people.
- The ink of the pages on top was too much; the black houses with the plain surfaces of the ink look, painted over in flat areas, fit the figures better. Always at night, whatever the clock says, because the drawn places are.
- A street works. The phone booth is the green one of the game with a light in it, which burns only for the picture. A tower needs a tower: under 28 m the drawn one stays, so most German towns keep it. In Nocturne all three work.
- The other six: an alley, houses with shops, a street with a car at full beam and a road tunnel look best. A bridge needs a real one (none within reach in the middle of Stuttgart), an alley two walls. A place the city does not have stays drawn.
- Only where the city is loaded: the first ones looked into a hole.
- Drawn as before: everything indoors, `skyline`, `ride`, `hospital`, `door`, things seen from near, the prologue.
- Open: the mixed choice, the key in the cutscene editor, keeping the pictures with the world.
- Nothing is kept on disk yet, and the time a picture takes on a real graphics card is not measured.

**Gate after stage 2**: if the city does not read as another game by then, hats will not save it.

## 5. Risks

| Risk | Answer |
|---|---|
| So dark that nobody sees the kerb | the light of the player's car and lamps works on paint too; map, markers and people keep their own brightness; the slider. Play testing decides |
| Towers hide the player from above | the cut-away and the circle exist. Towers stand back from the eaves, which helps |
| Real buildings disappear: a church, a station | everything with `historic`, a church or a name on the map keeps its shape and only gets the paint |
| Looks like somebody else's city | own kit, own cars, no caped figures, no emblem in the sky. Checked before every picture that goes public |

## 6. To decide

**Decided:** Nocturne takes the place of 1926 in [eras-plan.md](eras-plan.md).

1. Towers everywhere, or only in the centre? Recommended: centre and main roads. A village with forty needles is a joke that works once.
2. Later the default look of the story? Recommended: decide after stage 3.
