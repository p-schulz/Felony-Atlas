# Building and testing

Prebuilt libraries for Linux, Windows and macOS are in `godot/bin/`. With Godot **4.8 stable** you can open
`godot/project.godot` and press F5; nothing needs compiling as long as they match the C++ sources. This tells:

```bash
python3 tools/build.py status
```

A guide for the Mac, with cross compiling and how releases happen: [build-and-release.md](build-and-release.md).

## On your own computer

`tools/build.py` does everything without GitHub, on a Mac, Linux or Windows. It needs Python 3.9 or newer and git, and

- on a Mac the command line tools of Xcode: `xcode-select --install`
- on Debian and Ubuntu: `sudo apt install python3-venv curl`
- on Windows write `python` or `py` instead of `python3`. Visual Studio is not needed.

Everything else it fetches into `.toolchain/`: Godot with its export templates, godot-cpp, SCons and a compiler. The
templates are 1.3 GB, once. A Godot of yours stays as it is. Close it before you build: it holds the library.

| What | Command |
|---|---|
| The libraries in `godot/bin/` | `python3 tools/build.py libs` |
| Only the one for the editor, half the work | `python3 tools/build.py libs --editor` |
| The headless tests | `python3 tools/build.py test` |
| A test build of the game, in `build/<platform>/` | `python3 tools/build.py app` |
| Tests, then the packed game with its text for GitHub, in `build/release/` | `python3 tools/build.py release` |
| The same, and tag and release on GitHub | `python3 tools/build.py release --publish` |

All of them build for the computer they run on. Android goes from any of the three:

```bash
python3 tools/build.py app android
```

That fetches Java and the Android SDK (or takes yours from `JAVA_HOME` and `ANDROID_HOME`); Google asks to accept its licence once.
`linux` and `windows` work from any computer as well, only `macos` needs a Mac. What is built for this computer is
started once without a window as a check, the rest is not.

`--publish` needs the [GitHub command line](https://cli.github.com) (`gh auth login`) and a commit that is pushed. The number comes from `VERSION`,
the tags are the usual ones, `macos-v…` included. The build on GitHub sees that the release exists and leaves it alone. It does race you for a
new number merged to `main`, though: publish before the merge, or switch it off under Actions > build > Disable workflow.

`tools/build-macos.sh`, the older script for the Mac, still works.

## The extension by hand

Linux and Windows are built with the compiler in Zig, a Python package, so every computer makes the same thing and the
game runs on Ubuntu 22.04 even if it was built on something newer. SCons also takes other compilers, in `godot/core`,
with [godot-cpp](https://github.com/godotengine/godot-cpp) at the commit in `.github/workflows/build.yml` next to it:

```bash
scons platform=linux target=template_debug
```

| Platform | Options | Needs |
|---|---|---|
| Linux | `platform=linux` | g++ or clang |
| Windows | `platform=windows use_mingw=yes` | MinGW; Visual Studio has not been tried |
| macOS | `platform=macos arch=universal` | Xcode tools |
| Android | `platform=android arch=arm64 ndk_version=29.0.14206865` | `ANDROID_HOME` with that NDK |

The editor uses `template_debug`, exports use `template_release`.

## Content

The surfaces of the world (roads, paving, facades, roofs, greenery) are painted by a small C++ program,
`tools/paint/paint.cpp`. The script needs g++ or clang++ and Python with Pillow, takes about a minute and writes the
texture sheets in two sizes plus `surfaces.json`, which says what each material is made of (table `RECIPES` in the script):

```bash
python3 tools/paint-textures.py
python3 tools/paint-leaves.py            # the twigs of the trees
python3 tools/paint-deco.py              # the walls of Nocturne
```

Vehicles, clothes, signs, props and decals come from the painters of the web edition. This needs Node 22 and Playwright
with Chromium; run the script above afterwards, it packs the props:

```bash
node tools/bake-textures.mjs
```

Vehicles: shapes in `tools/models/shapes.py`, paint in `tools/models/sheets.py`. Needs numpy, Pillow and Blender as a module (`pip install bpy`), takes half a minute; build the extension afterwards if
measures changed. To use a model of your own, replace the mesh of the same name in `vehicles.glb`.

```bash
python3 tools/build-models.py
python3 tools/build-deco-cars.py   # the vehicles of Nocturne (tools/models/deco.py, deco_sheets.py), about two minutes
python3 tools/paint-people.py      # faces and clothes
python3 tools/build-liveries.py    # police, ambulances, fire engines by country
```

People, and the simpler meshes of people and vehicles for the distance (also after `build-models.py`), are built in four steps. The second needs
Blender's Python module (below) and works once per folder:

```bash
python3 tools/build-people.py people-raw
```

```bash
python3 tools/reduce-models.py people-raw
```

```bash
godot --headless --path godot --script res://tests/pack_people.gd -- "$PWD/people-raw"
```

```bash
godot --headless --path godot --script res://tests/pack_lods.gd -- "$PWD/people-raw"
```

Statues likewise, also with Blender's Python module:

```bash
python3 tools/build-statues.py statues-raw
```

```bash
godot --headless --path godot --script res://tests/pack_statues.gd -- "$PWD/statues-raw"
```

Heads, hands and the folds of clothes come from Blender's Python module (needs Python 3.13, about four minutes; results are in the repository, so only
after changing a shape). Then the four steps above again:

```bash
pip install bpy==5.3.1 scipy pillow
```

```bash
python3 tools/sculpt-people.py     # or one of: head hand body
```

```bash
python3 tools/weave-fabrics.py     # the threads of eight fabrics; needs only numpy and Pillow
```

Weapons and things in hands (same Blender module, half a minute; fetches what it needs from Poly Haven into the first folder):

```bash
python3 tools/build-props.py props-from props-raw && cp props-raw/props*.webp props-raw/props_icons.png godot/assets/textures/
```

```bash
godot --headless --path godot --script res://tests/pack_props.gd -- "$PWD/props-raw"
```

Furniture (same Blender module, half a minute; fetches what it needs from Poly Haven into the first folder; a name at the end makes only that one):

```bash
python3 tools/build-furniture.py furniture-from furniture-raw
```

```bash
godot --headless --path godot --script res://tests/pack_furniture.gd -- "$PWD/furniture-raw"
```

Which piece stands where is in `godot/assets/rooms.json`.

Story: edit `godot/story/story.json`, then `node tools/story-doc.mjs` writes `docs/story.md`.

Sound (needs `ffmpeg`, and `flite` for the voices; the results are in the repository):

```bash
node tools/bake-sounds.mjs
```

```bash
node tools/bake-radio.mjs
```

To replace a sound with a recording, put `<name>.ogg` next to `godot/assets/sounds/<name>.wav`; the game prefers it.
More of the same go into `<name>_2.ogg`, `<name>_3.ogg` and so on: one is played at random, never the same twice in a row. Loops loop by themselves. Music for chases: songs in `godot/assets/radio/chase/`. Songs: any `.ogg` or `.mp3` in `godot/assets/radio/<station>/`. Names that start
with `talk` are announcements and play between the songs.

```bash
node tools/bake-map.mjs stuttgart
```

The C++ generator makes the map, inside Godot: pass `--godot <binary>` or set `GODOT`. `--web` takes the original
generator in `web/` instead; the test town was baked that way.

## Tests

| What | Command |
|---|---|
| Game logic, headless | `python3 tools/build.py test`, or `godot --headless --path godot res://tests/tests.tscn` (`-- only=combat` for one group) |
| Pictures of the game | `godot --path godot res://tests/shot.tscn -- map=test-town out=a.png time=night weather=rain` |

`godot/core/tests/feed_runner.cpp` is plain C++: it sends the traffic to a copy, with losses, measures how far the copy is off, and
feeds broken packets to the reader. It takes a map's traffic data and a time in seconds.

```bash
cd godot/core && g++ -std=c++17 -O2 -ffp-contract=off -fsanitize=address,undefined -Isrc -o /tmp/feed_runner tests/feed_runner.cpp src/util/*.cpp src/traffic/*.cpp src/world/*.cpp
```

## Exports and releases

Presets are in `godot/export_presets.cfg`, output goes to `build/<platform>/`.
`.github/workflows/build.yml` builds, tests and exports everything but macOS on each push. A tag `v*` makes a GitHub
release of all of them.

**A release** for Android, Linux and Windows: raise the number in `VERSION` and merge that to `main`. Once the tests have passed there, the build makes the tags
`android-v…`, `linux-v…` and `windows-v…` and the three releases. A number that has its tags already releases nothing, so other merges change nothing. If a build fails, the next
one on `main` tries again.

**The same number again**, for Linux and Windows: `RENEW` says which number, which build of it and for what, as in `1.0.0 2 linux windows`. Once that is on `main`, the file in
the release is replaced, its tag moves to the new commit and its text gets the line "Build 2, from …". That happens once; for another one raise the build. Players who have the first
one are not told, so for more than a repair a new number in `VERSION` is better.

The same by hand, for one platform: a tag `android-v1.2.3` makes a release of the Android app alone, version 1.2.3, code 10203. The number has to rise with every release.
A tag `linux-v1.2.3` does the same for Linux, as a `.tar.gz` for x86_64, `windows-v1.2.3` for Windows, as a `.zip`.
The Windows program is not signed, so SmartScreen warns at the first start. On each push it is started once without a window on a Windows machine.

Android installs an update only over an app signed with the same key, and removing the app deletes the saved worlds. Without a key
in the repository's secrets every build gets a throwaway one, and the release is marked as a test build. To make a permanent key, once:

    keytool -genkeypair -keystore felony-atlas.keystore -alias felony-atlas -keyalg RSA -keysize 4096 -validity 10000

Use one password for the store and the key. Then add three secrets (Settings > Secrets and variables > Actions):
`ANDROID_KEYSTORE_BASE64` (the file in base64), `ANDROID_KEY_ALIAS` (`felony-atlas`) and `ANDROID_KEY_PASSWORD`. Keep a copy of the file and
the password outside the repository: without them there are no more updates, only a new app.

The local build signs with the same key if it is told where it is; it asks for the password if that is not set:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/felony-atlas.keystore GODOT_ANDROID_KEYSTORE_RELEASE_USER=felony-atlas
```

## Map data

- `docs/map-server.md`: running the game's own map server. Its address goes into `project.godot`, `[felony] map_server="https://..."`.
- The bundled cities: `node tools/fetch-cities.mjs --server http://127.0.0.1:8790` with a running map server.
