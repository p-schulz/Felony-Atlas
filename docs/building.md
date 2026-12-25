# Building and testing

Prebuilt libraries for Linux and Windows are in `godot/bin/`. With Godot **4.8 stable** you can open
`godot/project.godot` on Linux, Windows or macOS and press F5; nothing needs compiling.
The macOS library there was built by CI (artifact `core-macos`); the Android one comes from CI as well (`core-android`; put the files in `godot/bin/`)
or from the commands below.

## On a Mac

The library in `godot/bin/` must match the C++ sources. If the editor reports unknown types such as `CarBody`, it does not. This
builds it; it needs only the command line tools of Xcode (`xcode-select --install`). Close Godot first:

```bash
tools/build-macos.sh
```

`tools/build-macos.sh editor` builds only what the editor needs. `tools/build-macos.sh app` also exports the game to `build/macos/`.

## The extension (C++)

Needs Python with SCons, a C++17 compiler and godot-cpp:

```bash
git clone https://github.com/godotengine/godot-cpp godot/core/godot-cpp
```

```bash
git -C godot/core/godot-cpp checkout 7d69bf214ce5f4bd2a75ce9047f606bdd536e679
```

Then in `godot/core`, for example:

```bash
scons platform=linux target=template_debug
```

| Platform | Options | Needs |
|---|---|---|
| Linux | `platform=linux` | g++ or clang |
| Windows | `platform=windows` (`use_mingw=yes` without Visual Studio) | |
| macOS | `platform=macos arch=universal` | Xcode tools |
| Android | `platform=android arch=arm64 ndk_version=29.0.14206865` | `ANDROID_HOME` with that NDK |

The editor uses `template_debug`, exports use `template_release`. The Visual Studio compiler has not been tried;
CI and the prebuilt files use MinGW.

## Content

The surfaces of the world (roads, paving, facades, roofs, greenery) are painted by a small C++ program,
`tools/paint/paint.cpp`. The script needs g++ or clang++ and Python with Pillow, takes about a minute and writes the
texture sheets in two sizes plus `surfaces.json`, which says what each material is made of (table `RECIPES` in the script):

```bash
python3 tools/paint-textures.py
python3 tools/paint-leaves.py            # the twigs of the trees
```

Vehicles, clothes, signs, props and decals come from the painters of the web edition. This needs Node 22 and Playwright
with Chromium; run the script above afterwards, it packs the props:

```bash
node tools/bake-textures.mjs
```

Vehicles: shapes in `tools/models/shapes.py`, paint in `tools/models/sheets.py`. Needs numpy and Pillow, takes seconds; build the extension afterwards if
measures changed. To use a model of your own, replace the mesh of the same name in `vehicles.glb`.

```bash
python3 tools/build-models.py
godot --headless --path godot --script res://tests/pack_lods.gd   # simpler meshes for the distance; also after build-people.py
python3 tools/paint-people.py      # faces and clothes
python3 tools/build-liveries.py    # police, ambulances, fire engines by country
```

The people are built in two steps:

```bash
python3 tools/build-people.py people-raw
```

```bash
godot --headless --path godot --script res://tests/pack_people.gd -- "$PWD/people-raw"
```

Story: edit `godot/story/story.json`, then `node tools/story-doc.mjs` writes `docs/story.md`.

Sound (needs `ffmpeg`, and `flite` for the voices; the results are in the repository):

```bash
node tools/bake-sounds.mjs
```

```bash
node tools/bake-radio.mjs
```

To replace a sound with a recording, put `<name>.ogg` next to `godot/assets/sounds/<name>.wav`; the game prefers it. Tick
*Loop* in the import settings of loops. Songs: any `.ogg` or `.mp3` in `godot/assets/radio/<station>/`. Names that start
with `talk` are announcements and play between the songs.

```bash
node tools/bake-map.mjs stuttgart
```

The C++ generator makes the map, inside Godot: pass `--godot <binary>` or set `GODOT`. `--web` takes the original
generator in `web/` instead; the test town is baked that way, as the reference for the parity checks.

## Tests

| What | Command |
|---|---|
| Game logic, headless | `godot --headless --path godot res://tests/tests.tscn` (`-- only=drive` for one group) |
| Generator, C++ against JavaScript, byte for byte | `node tools/parity-generator.mjs <godot> synthetic` (`oakland`, `monaco`, or a file: `<file> <half> <lat,lon> <country>`) |
| Traffic, C++ against JavaScript | `node tools/parity-sim.mjs <sim_runner> monaco 60 1` |
| Walk grid, collisions, paths | `node tools/parity-grid.mjs <grid_runner> synthetic godot/maps/test-town.fmap` |
| Player reference runs (rewrites them) | `node tools/parity-player.mjs synthetic godot/maps/test-town.fmap` |
| Pictures of the game | `godot --path godot res://tests/shot.tscn -- map=test-town out=a.png time=night weather=rain` |

The two runners are plain C++:

```bash
cd godot/core && g++ -std=c++17 -O2 -ffp-contract=off -Isrc -o /tmp/sim_runner tests/sim_runner.cpp src/util/*.cpp src/traffic/*.cpp src/world/*.cpp
```

`grid_runner.cpp` builds the same way.

## Exports and releases

Presets are in `godot/export_presets.cfg`, output goes to `build/<platform>/`.
`.github/workflows/build.yml` builds, tests and exports everything on each push. A tag `v*` makes a GitHub
release of all of them.

**A release** for Android, Linux and Windows: raise the number in `VERSION` and merge that to `main`. Once the tests have passed there, the build makes the tags
`android-v…`, `linux-v…` and `windows-v…` and the three releases. A number that has its tags already releases nothing, so other merges change nothing. If a build fails, the next
one on `main` tries again.

The same by hand, for one platform: a tag `android-v1.2.3` makes a release of the Android app alone, version 1.2.3, code 10203. The number has to rise with every release.
A tag `linux-v1.2.3` does the same for Linux, as a `.tar.gz` for x86_64, `windows-v1.2.3` for Windows, as a `.zip`.
The Windows program is not signed, so SmartScreen warns at the first start. On each push it is started once without a window on a Windows machine.

Android installs an update only over an app signed with the same key, and removing the app deletes the saved worlds. Without a key
in the repository's secrets every build gets a throwaway one, and the release is marked as a test build. To make a permanent key, once:

    keytool -genkeypair -keystore felony-atlas.keystore -alias felony-atlas -keyalg RSA -keysize 4096 -validity 10000

Use one password for the store and the key. Then add three secrets (Settings > Secrets and variables > Actions):
`ANDROID_KEYSTORE_BASE64` (the file in base64), `ANDROID_KEY_ALIAS` (`felony-atlas`) and `ANDROID_KEY_PASSWORD`. Keep a copy of the file and
the password outside the repository: without them there are no more updates, only a new app.

## Map data

- `docs/map-server.md`: running the game's own map server. Its address goes into `project.godot`, `[felony] map_server="https://..."`.
- The bundled cities: `node tools/fetch-cities.mjs --server http://127.0.0.1:8790` with a running map server.
