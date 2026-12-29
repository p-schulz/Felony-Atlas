# Building on a Mac, and how releases happen

For the shell on macOS. Everything runs from the root of the repository unless a line says otherwise.
Reference for all systems, content tools and tests: [building.md](building.md). Selling it on Steam: [steam-release.md](steam-release.md).

**In short**

| I want to | Command |
|---|---|
| know whether the libraries fit the C++ sources | `python3 tools/build.py status` |
| work in the Godot editor after a C++ change | `python3 tools/build.py libs --editor` |
| build both Mac libraries | `python3 tools/build.py libs` |
| build the Mac app to try it | `python3 tools/build.py app` |
| build libraries for Linux and Windows | `python3 tools/build.py libs linux windows` |
| build the games for Linux, Windows and Android | `python3 tools/build.py app linux windows android` |
| publish the Mac release | `python3 tools/build.py release --publish` |
| release Android, Linux and Windows | raise the number in `VERSION`, merge to `main` |

## 1. Once per Mac

The compiler, and Python 3.9 or newer with git, which come along with it:

```bash
xcode-select --install
```

```bash
git clone https://github.com/p-schulz/Felony-Atlas.git
```

```bash
cd Felony-Atlas
```

Optional: fetch all tools now instead of at the first build.

```bash
python3 tools/build.py setup
```

The script keeps its tools in `.toolchain/`: Godot 4.8 with export templates, SCons, and Zig as the compiler for Linux and
Windows. godot-cpp goes into `godot/core/godot-cpp`. The versions are read from `.github/workflows/build.yml`, so your Mac
and GitHub use the same ones. A Godot of your own is not touched.

- The export templates are a download of 1.3 GB, once.
- Allow 3 GB of disk space, about 1 GB of it stays. Android takes 3 GB more.
- Git ignores both folders. Delete them to start over.

## 2. The libraries

The C++ part of the game is a library in `godot/bin/`. There are two per system:

| File | Used by |
|---|---|
| `libosmcore.macos.template_debug.universal.dylib` | the Godot editor and the tests |
| `libosmcore.macos.template_release.universal.dylib` | the exported game |

`universal` means Intel and Apple chips in one file.

Do they fit the sources?

```bash
python3 tools/build.py status
```

`current` is good. `OLD` means the C++ has changed since, `missing` explains itself. Android is usually missing: git
ignores those files, they are only needed for an export.

**Close Godot first**, it holds the library. Then build both:

```bash
python3 tools/build.py libs
```

Or only the one for the editor, half the work:

```bash
python3 tools/build.py libs --editor
```

Afterwards open `godot/project.godot` and press F5.

### Put them into the repository

GitHub builds nothing for the Mac. After a C++ change the Mac libraries in the repository stay old until someone with a Mac
commits new ones. That matters to people who open the project in the editor; exports from section 3 build their own.
The best moment is the Mac release (section 6), on an up-to-date `main`, after `python3 tools/build.py libs`:

```bash
git add godot/bin/libosmcore.macos.*
```

```bash
git commit -m "macOS libraries [skip ci]"
```

```bash
git push origin main
```

`[skip ci]` keeps GitHub from starting a run that would release nothing.

## 3. The game

A test build, without the tests:

```bash
python3 tools/build.py app
```

This builds the libraries if needed, exports, and starts the result once without a window to see that it loads a city. The app is
in `build/macos/felony-atlas.zip`.

The tests alone:

```bash
python3 tools/build.py test
```

Tests, then the packed game with its text for GitHub, in `build/release/`:

```bash
python3 tools/build.py release
```

`--skip-tests` leaves the tests out.

The app is not notarised by Apple. If it was downloaded, macOS refuses the first start. Allow it under System Settings >
Privacy & Security > Open Anyway, or take the mark of the download off:

```bash
xattr -dr com.apple.quarantine "/Applications/Felony Atlas.app"
```

## 4. Cross compiling from the Mac

| For | From a Mac | How |
|---|---|---|
| Linux x86_64 | yes | Zig, against the glibc of Ubuntu 22.04 |
| Windows x86_64 | yes | Zig, MinGW flavour. No Visual Studio needed |
| Android arm64 | yes | Google's NDK, fetched by the script |
| macOS | yes | Xcode's compiler. The other way round does not work: macOS needs a Mac |

Libraries only:

```bash
python3 tools/build.py libs linux windows
```

Whole games, into `build/linux/`, `build/windows/` and `build/android/`:

```bash
python3 tools/build.py app linux windows android
```

Everything packed as for a release:

```bash
python3 tools/build.py release macos linux windows android
```

- Name every system you want. Without a name it is only the Mac.
- A foreign game cannot be started on the Mac. The script checks that the library is in it, no more. Try it on a real machine.
- GitHub builds Linux and Windows with the same Zig on Linux. Going there from a Mac uses the same setup but has not been
  confirmed on a real Mac yet.

### Android

The first time, the script fetches Java 17 and the Android SDK, and Google asks you to accept its licence in the terminal. If
`JAVA_HOME` and `ANDROID_HOME` are set, yours are used. The path of the repository must not contain a space.

Without a key the app is signed with a throwaway one. That is fine for trying it, but no other version installs over it. With your key:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/felony-atlas.keystore GODOT_ANDROID_KEYSTORE_RELEASE_USER=felony-atlas
```

```bash
python3 tools/build.py app android
```

It asks for the password. How to make a key: section 6.

## 5. By hand, without the script

What `build.py` does for the libraries, step by step. Useful if something breaks. Start in the folder of the C++ sources:

```bash
cd godot/core
```

godot-cpp at the commit the workflow names:

```bash
CPP=$(sed -n 's/^  GODOT_CPP: //p' ../../.github/workflows/build.yml)
git init -q godot-cpp
git -C godot-cpp fetch -q --depth 1 https://github.com/godotengine/godot-cpp "$CPP"
git -C godot-cpp checkout -q "$CPP"
```

SCons and Zig in a Python environment of their own:

```bash
SCONS=$(sed -n 's/^  SCONS: //p' ../../.github/workflows/build.yml)
ZIG=$(sed -n 's/^  ZIG: //p' ../../.github/workflows/build.yml)
python3 -m venv build/venv
source build/venv/bin/activate
pip install "scons==$SCONS" "ziglang==$ZIG"
```

macOS, both libraries:

```bash
for t in template_debug template_release; do
  scons platform=macos arch=universal target=$t -j"$(sysctl -n hw.ncpu)"
done
```

Linux and Windows with Zig:

```bash
ZIGBIN=$(python -c 'import ziglang, os; print(os.path.join(os.path.dirname(ziglang.__file__), "zig"))')
for t in template_debug template_release; do
  scons platform=linux arch=x86_64 target=$t zig="$ZIGBIN" -j"$(sysctl -n hw.ncpu)"
  scons platform=windows arch=x86_64 use_mingw=yes target=$t zig="$ZIGBIN" -j"$(sysctl -n hw.ncpu)"
done
```

Check the Mac library; it should name `x86_64` and `arm64`:

```bash
lipo -info ../bin/libosmcore.macos.template_release.universal.dylib
```

Back in the root of the repository, export with your own Godot 4.8. It needs the export templates (Editor > Manage Export
Templates):

```bash
cd ../..
```

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p build/macos
"$GODOT" --headless --path godot --import
"$GODOT" --headless --path godot --export-release macOS ../build/macos/felony-atlas.zip
```

The presets are called `macOS`, `Linux`, `Windows` and `Android`. An app exported this way calls itself 0.1.0: only the script and
GitHub put the number from `VERSION` in.

## 6. What happens after a merge

`.github/workflows/build.yml` runs on every push to any branch, and on pull requests. Only on `main` can it release by itself.

![From the merge to the releases](images/release-flow.png)

1. **version** reads `VERSION` and looks which of the tags `android-v…`, `linux-v…` and `windows-v…` are missing for that number.
   None missing: the run only builds and tests.
2. **core** builds the libraries for the three systems, from the sources. What is in `godot/bin/` is not used.
3. **test** runs all game tests on Linux and compares with the web edition.
4. **export** makes the three games, starts the Linux one once and signs the Android app.
5. **windows** starts the Windows game once on a real Windows.
6. **release-…** makes the tag and the release for each system that lacked its tag.

For 0.17.0 this took 16 minutes from the merge to the last release.

**The Mac is not part of it.** Nothing on GitHub compiles or tests for macOS, so a C++ change that only Xcode dislikes shows up on
your Mac and not in the pull request.

### Making a release

1. In the pull request, raise the number in `VERSION`: three parts, the last two with at most two digits, such as `0.18.0`. The number has to
   rise, or Android refuses the update.
2. Merge to `main`.
3. GitHub releases Android, Linux and Windows. The Mac release comes from your Mac, at any time after the merge:

```bash
git switch main
```

```bash
git pull
```

If the C++ has changed, build the libraries and push them first (section 2, "Put them into the repository"), so that the tag contains them:

```bash
python3 tools/build.py libs
```

Then the release:

```bash
python3 tools/build.py release --publish
```

This builds, tests, packs and makes `macos-v…`. It needs the [GitHub command line](https://cli.github.com), once `gh auth login`, and no
uncommitted changes outside `godot/bin/`. It does not need the run on GitHub, and does not disturb it.

### The same number again

For a repair of a release that is just out, Linux and Windows only. `RENEW` says which number, which build of it and for what:

```
1.0.0 2 linux windows
```

Once that is on `main`, the build replaces the file in the release, moves its tag to the new commit and adds "Build 2, from …" to its text. By that line
it knows that it is done, so later merges change nothing. For a third build write 3. Nobody who has the first one is told, and both call themselves 1.0.0.

### When it goes wrong

| What | What it means, what to do |
|---|---|
| Merged, but no release | The number in `VERSION` has its tags already, or a job before `release-…` failed. Look under Actions |
| A job failed | Nothing is released for what depends on it. Re-run the failed jobs, or merge a fix. The next run on `main` releases what is still missing |
| Another push to `main` during the run | The older run finishes, the new one waits for it and then releases what is still missing. Of several that wait, GitHub keeps only the newest, which is enough |
| A run on `main` cancelled by hand while it replaces a file | The release may be without a file. Re-run it |
| A release was deleted but its tag was not | The number counts as released. Delete the tag as well |
| `… exists already` with `--publish` | The tag is there. Raise the number |

List the last runs, and re-run what failed in one of them:

```bash
gh run list --branch main --limit 5
```

```bash
gh run rerun RUN_ID --failed
```

### The Android key

Android installs an update only over an app signed with the same key. Without a key in the secrets of the repository, GitHub
makes a new throwaway key each time and marks the release as a test build. **Up to 0.17.0 this is the case**: every update means
uninstalling first, which deletes the saved worlds. A lasting key, once:

```bash
keytool -genkeypair -keystore ~/felony-atlas.keystore -alias felony-atlas -keyalg RSA -keysize 4096 -validity 10000
```

`keytool` is part of Java. Use one password for the store and the key. Copy the file as text:

```bash
base64 -i ~/felony-atlas.keystore | pbcopy
```

Under Settings > Secrets and variables > Actions, add:

| Secret | Content |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | what was just copied |
| `ANDROID_KEY_ALIAS` | `felony-atlas` |
| `ANDROID_KEY_PASSWORD` | the password |

Keep the file and the password somewhere safe outside the repository. Without them there are no more updates, only a new app.
