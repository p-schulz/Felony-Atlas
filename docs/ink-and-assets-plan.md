# Ink and assets plan

Two things: the city should look like the story it tells, and whatever people wear on their shoulders, hold in their hands or sit on
should stop being made of boxes. Seven stages, in this order. Each is built, shown in pictures, documented and committed by itself.
Everything visible can be switched off. Percentages are the odds of an improvement one sees without being told.

## Rules for all stages

- **Licences**: CC0, or CC BY with credit. Nothing else goes into this public repository. No Mixamo, CMU, Fab or MetaHuman. The licence of every single file is noted when it is taken, not later.
- **No real brands**: lettering, proof marks and logos on models are removed.
- **Nothing raw in the game**: what is taken goes through a tool in `tools/`, gets our size, our materials and our triangle budget. The tool and the reduced result are kept, the download is not.
- **What stays**: vehicles, sounds, rain and snow, comic backgrounds, scorch marks, German streets.
- **Languages and input**: every new text in German as well; new menus work with touch and controller. Flashes obey the switch for flashing lights.
- **Tests**: lean. Pictures before and after, the tests of what was touched; play testing is done by hand by the owner.

## 1. Ink look, a trial (75 %)

The story itself is on comic pages by default. In 3D remain the opening film, the trailers, the talks when "film" is chosen, and everything one
plays. So the look has to work as an option for the whole game, or it is seen for two minutes.

- [x] **Screen pass**: two tones and black, cut from the brightness of the picture. Colours of the comic: ink `#07060a`, bone `#f2ead8`, red `#c81814`. One hue survives: what is red stays red
- [x] **Uneven edges**: noise shifts the cut, redrawn eight times a second like the pages, not every frame
- [x] **Hatching** in the half tone, fixed to the world, not to the screen, or it swims when the camera moves
- [x] **People and vehicles**: the screen pass alone is clean enough, their own shaders stay as they are. Ground and floors had to become plainer instead
- [x] **People held** at 12 poses a second in films only. The game and the camera stay smooth: others tried 24 for a whole game and dropped it
- [x] Options > Graphics > **Ink look**: off, films, always. Default: films
- [x] Sliders in developer mode, next to those for the comic picture (F6)
- **Risk**: signs, map markers and the road at night must stay readable. "Always" may turn out as a pretty mode nobody drives in
- **Gate**: pictures of five places by day, by night, in rain. If it is not better there, stages 2 and 3 are done without it

## 2. From film to page (80 % if stage 1 holds, 60 % without)

- [x] The last picture of the city freezes, turns to ink and becomes the first panel; the end goes the same way backwards
- [x] The slow fade to and from black stays for sequences that begin in the dark. Never both
- [x] A panel can hold a live view of the city: the place the call is about, the car that waits. One at a time. It costs nothing extra: the page has a hole where the city shows
- [x] Camera in films: low angles, something black in front, light through blinds. New shots for the opening film; the trailers stay as they are

## 3. Dark deco for the interface (65 %)

- [x] Theme **Noir** gets frames with stepped corners, fans and rays. The other themes stay as they are
- [x] Ink wipes between menus, short, off with "Comic effects"
- [x] Chapter cards for acts and districts; Wanted posters with the face of the player when the heat is high
- [x] Explosions and muzzle flashes as drawn shapes, only in the ink look. Without it they stay

## 4. Head shapes (70 %)

Everyone shares one skull. Shader, paint and hair tell them apart.

- [x] Six shapes of adults: narrow, broad, round, long, soft, old. From the male and female shapes of the Blender bundle and from MakeHuman's own (CC0), laid over the scan we have
- [x] Stored as offsets for the points of the one mesh, mixed per person. **No further meshes or draw calls**; hair, hats and glasses follow the same offsets
- [x] The cast of the story gets its faces by hand, everyone else by their number: the same person always looks the same
- [x] Women stay soft; cheekbones and jaws restrained. No scarves
- [x] No children. The bundle has a shape for them; this game has guns
- **Risk**: hair that cuts into a broad skull. Hence the offsets for hair, and a sheet of all shapes with all hairs and hats to look at

## 5. More movements (60 %)

Both Quaternius libraries are CC0 and have been looked through: 46 and 43 clips. The way in exists (`tools/build-motions.py`).

- [x] **Sitting**: down, up, idle, talking. Benches, cafés, offices
- [x] **Talking**: with hands, arms folded, a no, on the phone, leaning on a rail
- [x] **Fighting**: jab, cross, hook, hits to chest and head, knocked back. Timing and reach of the game stay, the clip follows them
- [x] **Hands on things**: pick up, use, carry, throw, reload, open a chest, repair kneeling
- [x] **Falling and rising**: getting up after a ragdoll, rolling off a fall, climbing up a metre
- [x] Bars get a dance
- [x] Left out: swords, shields, spells, zombies
- [x] "Animated steps" becomes "Animated movements" and switches all of it
- Done differently:
  - Getting up after a ragdoll stays ours. It starts from the way they lie; a clip starts from the way the clip lies.
  - The hook and "knocked back" both end on the floor. The first is left out, the second is what the ragdoll is for.
  - Carrying waits for stage 6, when there is something to carry. Kneeling to repair works, but nobody has a job for it yet
- **Work**: the converter so far knows whole bodies only; arms alone over walking legs are new. Whoever sits must meet the seat, whatever its height

## 6. Weapons and things in hands (55 %)

| Thing | Where from |
|---|---|
| Pistol, grenade, ammunition box | Poly Haven. The pistol has 27,500 triangles; 1,200 are allowed |
| Assault rifle, submachine gun, shotgun | Poly Haven has only a bolt-action rifle. Another CC0 pack if one fits, otherwise built like our vehicles |
| Crowbar, wrench, hammer, bolt cutters, megaphone, binoculars, camera, spray cans, drill | Poly Haven |
| Bat, bottle, phone, cup, umbrella, bag, rocket launcher, flamethrower | our own, reworked to match |

- [x] One mesh a kind, two levels, one sheet of textures for all. In the hand, on the ground, on the wall of the gun shop and in the weapon wheel the same
- [x] Grips: where the hand holds it and where the second hand goes, per weapon
- [x] Crowbar and wrench as new melee weapons. They cost a line each in the table
- **Budget**: 1,200 triangles near, 250 far; 3 MB for all

Built: see "Weapons and things in hands" in `docs/progress.md`. Different from the table:

- The grenade and the binoculars are our own. Poly Haven's grenade is one on a stick, and its binoculars fell apart on the way from 19,362 to 1,000 triangles
- The bat is Poly Haven's. It was good enough
- No camera. The one there carries the name of a real maker
- The assault rifle, the submachine gun and the shotgun are our own. A pack that fits was not found

Open: someone who carries a crate, left over from stage 5.

## 7. Furniture (50 %)

All 99 pieces are made of boxes in `assets/rooms.json`. That is right for shelves and counters and wrong for everything one sinks into.

- [x] First: sofa, armchair, chairs, desks, desk lamp, barber chair, bed, coffee table, cabinet, kitchen stove, plants. Mostly Poly Haven
- [x] Then: bar stools, bookshelf, workbench with vice, drill press, wall telephone, radio, security cameras
- [x] A piece in `rooms.json` may name a mesh instead of parts. `solid`, `staff` and `serve` stay, so nobody walks through it and staff stand where they stood
- [x] Our materials instead of theirs, so that wood, leather and wear match the rooms, and the ink look works on them
- [x] Two or three of a kind, by the kind of house
- [ ] Kenney's furniture (CC0, 140 pieces) only where nothing else exists: its clean toy shapes do not fit worn rooms
- **Budget**: 1,500 triangles a piece, 300 far; 6 MB for all; no longer loading

Built: see "Furniture" in `docs/progress.md`. Different from the table:

- Our own are the modern couch, the office chairs, the plain and the iron bed, the bench of the booths, the plants, the tall lamp, the wall telephone and the books. Poly Haven has none that fit, or they fell apart on the way down
- The filing cabinet stays made of boxes. It is a box
- The cooker needs about 700 triangles in the distance, not 300. Below that its knobs take the front with them
- No wall clock. The one there carries the name of a real maker
- Kenney's furniture was not needed

## Releases

| Version | Stages | macOS libraries |
|---|---|---|
| 1.6.0 | 1 to 3 | probably not to be rebuilt: shaders and scripts |
| 1.7.0 | 4 and 5 | to be rebuilt once for both: the C++ core changes |
| 1.8.0 | 6 and 7 | possibly |

Four and five are together on purpose, to spare a second rebuild.

## Not part of this

Trees and ground were suggested as well and can follow. Bought city packs: the city comes from the map. Ready-made brushes and halftones for the comic: they look ready-made.

## Sources

- [Human Base Meshes](https://www.blender.org/download/demo-files/), Blender Studio, CC0
- [MakeHuman](https://github.com/makehumancommunity/makehuman): its assets are CC0, its program is not. Only shapes are taken, each checked before use
- [Universal Animation Library](https://quaternius.com/) 1 and 2, Quaternius, CC0
- [Poly Haven](https://polyhaven.com/license), CC0, authors named per model
- [Furniture Kit](https://kenney.nl/assets/furniture-kit), Kenney, CC0
- On the look: [the rendering of Orbitals](https://www.unrealengine.com/tech-blog/stepping-inside-a-retro-anime-inspired-game-a-look-into-the-rendering-of-orbitals) (known from extracts only) and [an interview with its makers](https://labs.invenglobal.com/articles/21282/memories-captured-in-30-fps-the-80s-inspired-co-op-action-game-orbitals)
