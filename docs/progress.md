# Progress and handoff

Live status of the Godot port. The plan is [godot-port-plan.md](godot-port-plan.md); the original game's
reference is [reference.md](reference.md). Read this file first when you pick up the work on another machine.

Last updated: 2026-12-22.

## Status by phase

| Phase | State |
|---|---|
| 0 Spike (web build with the extension) | toolchain ready, not proven yet |
| 1 Content pipeline | map packages work; textures and models not started |
| 2 World and rendering | not started |
| 3 Core logic in C++ | traffic, rail, walk grid, navigation, instance buffers written; traffic verified |
| 4 Gameplay | not started |
| 5 Input and platforms | not started |
| 6 Runtime generation (C++ generator) | not started |
| 7 Release and CI | not started |

## Verified

- Traffic, pedestrians and rail in C++ give the same result as the JavaScript for the same seed: largest
  difference 5e-10 over 60 s (test town, Monaco, West Oakland, Stuttgart; 300 s at density 3 on the test town).
  Check: `node tools/parity-sim.mjs <sim_runner> monaco 60 1`

## Not verified

- Walk grid, navigation grid and instance buffers compile but have not been compared with the original yet.
