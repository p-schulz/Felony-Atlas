# Progress and handoff

Live status of the Godot port. Read this first when you pick up the work on another machine.
Plan: [godot-port-plan.md](godot-port-plan.md). Commands: [building.md](building.md). Original game:
[reference.md](reference.md).

Last updated: 2026-12-22.

## Status by phase

| Phase | State |
|---|---|
| 0 Spike | done. The extension runs in the single-threaded web export without special server headers |
| 1 Content pipeline | done |
| 2 World and rendering | done, compared with the original in software rendering only |
| 3 Core logic in C++ | done, parity checks pass |
| 4 Gameplay | done |
| 5 Input and platforms | written; desktop input and touch tested by script, gamepad logic never with a real pad |
| 6 Runtime generation | done differently, see below. No box selection on a map |
| 7 Release and CI | workflow in place, no release tagged |

## Decisions (section 13 of the plan)

These were open. They are defaults, not verdicts; change them if you disagree.

1. **Generation at runtime:** on all platforms, next to baked maps.
2. **Smallest Android device:** Android 7, arm64, 3 GB RAM, Vulkan or OpenGL ES 3; 30 frames a second is the target. Not measured.
3. **Web edition:** the three.js version stays in `web/` as light edition and as the reference for the parity checks.
4. **Godot:** 4.8 stable, pinned in CI.
5. **Distribution:** GitHub releases and Pages. No store.

## Where the port leaves the plan

- **The generator was not rewritten in C++.** The game runs the original JavaScript: in a browser worker on
  the web, in an embedded QuickJS engine elsewhere (`OsmScript`). The 8,500 lines keep one source, and the
  output is identical byte for byte. The price is speed: 600 m take about 11 s and 1 km about 40 s in the
  development container, where V8 needs about 4 s for 1 km. Phones will be several times slower. It happens once per place. If
  that is too slow, port the hot parts to C++; `tools/parity-generator.mjs` is the safety net.
- Tiles are read by a C++ glTF reader and merged into one surface per render pass, instead of `GLTFDocument`.
- Vehicles and people are built in C++ (`godot/core/src/view`), so there is no `vehicles.glb`.
- Textures are arrays with a look table instead of one material each.
- Tests use a small runner of their own (`godot/tests/tests.gd`), not GUT.
- Most interface nodes are created in code.
- Vehicle headlights have a wider V shape than in the original (on request).

## Verified

- Traffic, people and rail in C++ equal the JavaScript: largest difference 5e-10 over 60 s (test town, Monaco, West Oakland).
- Walk grid, collisions and paths: all of 180,000 queries equal on the test town. Stuttgart: 3 of 60,000 vehicle checks differ, at edges.
- Player on foot and in vehicles: 253 of 254 reference runs within 5 cm; one walk is 10 cm off.
- Generator inside the game: every byte equals Node on three maps, with trigonometry rounded to single
  precision on both sides. Without the rounding the last digits differ between engines and move a few triangles
  (66,359 instead of 66,344 on the test town).
- 101 headless checks of the game.
- Web export in headless Chromium: start, walk, touch on an emulated phone, generating a map.
- The real services: search, download, elevation, generating and playing the market square of Tübingen
  (`-- only=live`). Two of the three Overpass servers did not answer that day; the game went on to the third.
- Night away from street lamps is nearly black in both editions. Next to lamps, dark areas are somewhat darker than
  in the original, whose bloom spreads wider.
- Loading the full Stuttgart map takes 1.5 s headless, a frame of script and simulation 0.4 ms.

## Not verified: needs a real machine

Everything so far ran in a container without a graphics card. In this order:

1. **Frame rate and look on a real GPU**, Forward+ on `stuttgart`, day, night, rain and snow. Compare side by side with
   `web/play.html` (serve `web/` with any static server). The colour grade of the Compatibility renderer was
   matched by eye in software rendering.
2. **Feel:** mouse aim, turning circle, camera. The numbers equal the original; only a person can say more.
3. **Gamepad:** `godot/scripts/player/gamepad.gd` was only checked for its logic.
4. **A phone:** install the APK, look at frame rate, memory, touch layout, the back button, the time to build a 600 m map.
5. **Windows and macOS builds** were exported, never started. macOS builds are not notarised, so the first start needs a right click and Open.

## Known gaps

- No selection of a rectangle on a map; places are squares around a point.
- No sound, as in the original.
- `godot/bin/` has no macOS library; take `core-macos` from CI.

## For the next session

Everything is on the branch `claude/blissful-mendel-yly3xq`. Start with:

```bash
godot --headless --path godot res://tests/tests.tscn
```

It should end with `101 checks, 0 failed`. Then open the editor, press F5 and go through the list above.
