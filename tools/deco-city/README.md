# Drafts of the night city

What [docs/deco-city.html](../../docs/deco-city.html) was made with. Drafts: nothing of it runs in the game. Needs Python with `bpy` (Blender 5), `shapely`, numpy and Pillow. Worth keeping for the ornament in `street.py` (`facade`, `fan`, `zig`, `gate`, `crown`): a wall is its start, direction, outside and length, as in `core/src/gen/era.cpp`, where it is to go (see [the plan](../../docs/deco-plan.md)).

Set `DECO` to an empty folder and work in there; all files land in it.

1. `zcat godot/cities/stuttgart.osm.gz | python3 plots.py`
2. `python3 cars.py`, then `python3 carshot.py 1600 760 32`
3. `PB=0 TAG=0 python3 street.py deco sky 1600 900 14` and `PB=1 TAG=1 …` (without paint, with all of it; the page mixes them). The same with `street`, and `kit.py deco kit`
4. `python3 grade.py deco sky f-sky-0.png rust 0`, and so on
5. `PB=.1 F=168 python3 street.py deco fly 1280 720 9`: the flight, picture by picture, for `ffmpeg` to `fly.mp4`
6. `node clothes.mjs`, then `page.py`, which also wants two pictures of the game (`t-night-a.png`, `t-day-a.png`)
