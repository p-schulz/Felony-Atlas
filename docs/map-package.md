# Map packages (.fmap)

A map package is a zip with everything the game needs for one square of a city. Three ways to get one:

- **Baked:** `node tools/bake-map.mjs` writes to `godot/maps/`. These ship with the game.
- **In the game:** the start screen searches a place or opens a file and writes to `user://maps/`.
- **Copied:** drop a `.fmap` on the start screen.

Both use `godot/core/src/gen/package.cpp`. `tools/lib/package.mjs` is the original it is checked against.

## Coordinates

Generator frame: metres, x east, y north, h up, origin at the map centre. Mesh vertices are in the glTF
frame (x, h, -y), which is also Godot's. The square is [-half, half]².

## Files

| File | Content |
|---|---|
| `manifest.json` | `format` (1), `name`, `title`, `lat`, `lon`, `half`, `country`, `left_hand`, `roofs` (1: pitched roofs hang over and have an edge, so snow may lie thick on them), `terrain`, `tile_size`, `attribution`, `license`, `materials`, `tiles` (i, j, file, min, max) |
| `tiles/t_<i>_<j>.glb` | one mesh per group and material, named `group__material`. `POSITION` float, `NORMAL` signed bytes, `TEXCOORD_0` metres, `_FEATURE_ID` float per vertex |
| `features.json` | `kinds` and `kind` (class per feature id), `way` (OSM way), `under` and `passage` (what the walk grid needs), `listed` (protected houses) |
| `objects.json` | points, lines, knockable poles, lamps, neon, trees, parked cars, stairs, roof links, tank spots, `doors` (seven numbers each: x, y, h, normal x and y, kind, width) |
| `traffic.json` | lanes, connectors, conflicts, signals, crosswalks, sidewalks, seats, rail. `"under": 1`: in a tunnel (lanes and tracks) |
| `districts.json` | regions, border lines, labels |
| `minimap.png` | baked maps only. The game paints it itself when it is missing (`scripts/world/map_painter.gd`) |

Mesh groups of tunnels: `tunnel` (floor), `tunnel_rail` (tracks), `tunnel_marking`, `tunnel_wall` (walls, ceiling, lamps), `tunnel_skin` (its outside,
only there to cast the shadow) and `ramp_base` (concrete under the open ramps). Packages without them have no tunnels.

Tiles are read by a small glTF reader in C++ (`godot/core/src/world/`), not by `GLTFDocument`: it needs
the feature ids and merges all materials of a pass into one surface.

The walk grid is not in the package. It is made from the meshes at the first visit and kept as `<map>.fmap.ground` next to the
package (for the maps that ship with the game: in `user://ground/`). The file knows which package it belongs to and can be
deleted at any time; `GROUND` in `map_package.gd` is its version, to be raised when the grid changes.

Maps made in the game have no `minimap.png` inside. The game paints it at the first visit and keeps it next to the
package as `<map>.fmap.minimap.png`; it can be deleted at any time. A `tracks.png` in older packages is ignored:
the wheel paths are drawn at every load (`OsmMap::tracks`).

## Licence

Packages hold data from OpenStreetMap, © OpenStreetMap contributors, ODbL 1.0. Keep the attribution when
you pass one on.
