# Drafts of the night city

What [docs/deco-city.html](../../docs/deco-city.html) was made with. Drafts: nothing of it runs in the game. Needs Python with `bpy` (Blender 5), `shapely`, numpy and Pillow. Worth keeping for the ornament in `street.py` (`facade`, `fan`, `zig`, `gate`, `crown`): a wall is its start, direction, outside and length, as in `core/src/gen/era.cpp`, where it is to go (see [the plan](../../docs/deco-plan.md)).

Set `DECO` to an empty folder and work in there; all files land in it.

1. `zcat godot/cities/stuttgart.osm.gz | python3 plots.py`
2. `python3 cars.py`, then `python3 carshot.py 1600 760 32`
3. `PB=0 TAG=0 python3 street.py deco sky 1600 900 14` and `PB=1 TAG=1 …` (without paint, with all of it; the page mixes them). The same with `street`, and `kit.py deco kit`
4. `python3 grade.py deco sky f-sky-0.png rust 0`, and so on
5. `PB=.1 F=168 python3 street.py deco fly 1280 720 9`: the flight, picture by picture, for `ffmpeg` to `fly.mp4`
6. `node clothes.mjs`, then `page.py`, which also wants two pictures of the game (`t-night-a.png`, `t-day-a.png`)

## The flight over Manhattan

Two minutes, backwards: from 54th Street down Lexington Avenue, round the Chrysler Building, along 42nd Street, over Bryant Park, down 6th Avenue and Broadway to the Flatiron Building, with the Empire State Building ahead. `manhattan.py` needs only `street.py` and `manhattan.json.gz` beside it.

```bash
pip install bpy shapely numpy
```

```bash
python3 tools/deco-city/manhattan.py
```

- Out come 2880 pictures and, with `ffmpeg` installed, `tools/deco-city/manhattan/manhattan-1280x720.mp4`. Stopped halfway, it goes on where it was.
- `bpy` wants the Python of its Blender: 3.13 for 5.3.
- `--frame 120` renders one picture. `--size 1920x1080 --samples 16` is the large one. `--forward` turns the film round and uses the same pictures.
- `--gpu METAL` on a Mac, `OPTIX` or `CUDA` with an Nvidia card. Not tried: the machine it was made on has none.
- `--blend` saves `manhattan.blend` with the camera's way as keyframes, to go on by hand in Blender.
- Bridges between the towers, copper halls and decks on chains, and guardians on the corners of the steps. Where they stand does not depend on the piece that is rendered.
- Colours, fog, sky and the height of the towers stand at the top of the script.
- The way is cut into pieces of 15 s, and each builds only the houses it sees: 3 GB of memory for every one of `--jobs` (2). `--blend` needs the whole town at once; that was not measured, 10 GB at a guess.
- Two hours on four slow processor cores in 720p. 4 GB of pictures.

Map data © OpenStreetMap contributors, [ODbL](https://www.openstreetmap.org/copyright). Heights are stretched and the ornament is invented.
