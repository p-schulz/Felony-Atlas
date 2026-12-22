# Felony Atlas

Top-down free roam through real cities from OpenStreetMap: walk, take a vehicle from the traffic, take jobs from
a phone booth, get chased. For desktop, web and Android with Godot 4.8. A port of the three.js game in
[osm_web-view](https://github.com/p-schulz/osm_web-view), which is kept in `web/`.

| Folder | Content |
|---|---|
| `godot/` | the game; `godot/core` is the C++ extension `osmcore` (traffic, collisions, script engine) |
| `web/` | the original: generator, web edition, reference for the port |
| `tools/` | bakes maps and textures, checks the port against the original |
| `docs/` | [progress and handoff](docs/progress.md), [plan](docs/godot-port-plan.md), [building and testing](docs/building.md), [map packages](docs/map-package.md), [reference of the original](docs/reference.md) |

Open `godot/project.godot` in Godot 4.8 and press F5. Prebuilt libraries for Linux and Windows are included.

Map data © OpenStreetMap contributors, [ODbL](https://www.openstreetmap.org/copyright). Elevation from Terrain
Tiles (AWS Open Data). The embedded script engine is QuickJS-ng (MIT, `godot/core/thirdparty/quickjs/LICENSE`).
