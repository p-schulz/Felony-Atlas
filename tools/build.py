#!/usr/bin/env python3
"""Builds the game on your own computer: C++ libraries, test builds, releases. No GitHub needed.

  python3 tools/build.py libs                 the libraries in godot/bin for this computer
  python3 tools/build.py libs --editor        only the one the editor loads, half the work
  python3 tools/build.py status               which libraries match the C++ sources
  python3 tools/build.py test                 the headless tests
  python3 tools/build.py app                  a test build of the game in build/<platform>/
  python3 tools/build.py release              tests, builds and packs what is given away: build/release/
  python3 tools/build.py release --publish    and makes the tag and the release on GitHub (needs gh)
  python3 tools/build.py steam                fetches GodotSteam, for multiplayer; once is enough
  python3 tools/build.py setup                only fetches the tools, for later without a network

Without a platform it is the one of this computer. Others by name, from any computer:
linux, windows, android. macos needs a Mac.   python3 tools/build.py app android

Needs Python 3.9 and git; on a Mac the command line tools of Xcode as well. The rest goes into
.toolchain/ (or $FELONY_TOOLCHAIN): Godot with its export templates, apart from a Godot of yours,
godot-cpp, SCons, the compiler, for Android its SDK and Java. Delete the folder to be rid of it.

Android: set GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD to sign with your key.
"""

import argparse
import getpass
import hashlib
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME, CORE, BIN, OUT = ROOT / "godot", ROOT / "godot/core", ROOT / "godot/bin", ROOT / "build"
sys.path.insert(0, str(CORE))
from source_id import built_from, source_id  # noqa: E402

TOOLS = Path(os.environ.get("FELONY_TOOLCHAIN") or ROOT / ".toolchain").resolve()
HOST = {"Darwin": "macos", "Linux": "linux", "Windows": "windows"}.get(platform.system(), "?")
ARM = platform.machine().lower() in ("arm64", "aarch64")
EXE = ".exe" if HOST == "windows" else ""

# The same versions as in the build on GitHub.
CI = (ROOT / ".github/workflows/build.yml").read_text(encoding="utf-8")
GODOT, GODOT_CPP, NDK, SCONS, ZIG = (re.search(r"^  %s: (\S+)" % n, CI, re.M).group(1) for n in ("GODOT", "GODOT_CPP", "NDK", "SCONS", "ZIG"))
BUILD_TOOLS = "36.1.0"  # the ones this Godot asks for
SDK_TOOLS = {  # Google's command line tools
    "linux": ("linux", "7ec965280a073311c339e571cd5de778b9975026cfcbe79f2b1cdcb1e15317ee"),
    "macos": ("mac", "5673201e6f3869f418eeed3b5cb6c4be7401502bd0aae1b12a29d164d647a54e"),
    "windows": ("win", "98b565cb657b012dae6794cefc0f66ae1efb4690c699b78a614b4a6a3505b003"),
}
SCONS_ARGS = {
    "linux": ["platform=linux", "arch=x86_64"],
    "windows": ["platform=windows", "arch=x86_64", "use_mingw=yes"],
    "macos": ["platform=macos", "arch=universal"],
    "android": ["platform=android", "arch=arm64", "ndk_version=" + NDK],
}
LIBRARY = {
    "linux": "libosmcore.linux.%s.x86_64.so",
    "windows": "libosmcore.windows.%s.x86_64.dll",
    "macos": "libosmcore.macos.%s.universal.dylib",
    "android": "libosmcore.android.%s.arm64.so",
}
PRESET = {  # name of the export preset, its file, the template Godot needs for it
    "linux": ("Linux", "felony-atlas.x86_64", "linux_release.x86_64"),
    "windows": ("Windows", "felony-atlas.exe", "windows_release_x86_64.exe"),
    "macos": ("macOS", "felony-atlas.zip", "macos.zip"),
    "android": ("Android", "felony-atlas.apk", "android_release.apk"),
}
DEBUG, RELEASE = "template_debug", "template_release"
STEAM = ("https://store.godotengine.org/asset/godotsteam/godotsteam-gdextension/download/8276/",
         "d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7")  # GodotSteam 4.24


def say(text):
    print("\n== " + text, flush=True)


def die(text):
    sys.exit("error: " + text)


def run(*args, **more):
    args = [str(a) for a in args]
    if subprocess.run(args, **more).returncode:
        die("this failed: " + " ".join(args))


def output(*args, **more):
    return subprocess.run([str(a) for a in args], stdout=subprocess.PIPE, encoding="utf-8", errors="replace", **more).stdout.strip()


# ---- The tools ----------------------------------------------------------------------------------


def fetch(url, to, algorithm, digest):
    """Downloads with curl, which every system has and which knows its certificates. An interrupted one goes on."""
    part = Path(str(to) + ".part")
    to.parent.mkdir(parents=True, exist_ok=True)
    print("fetching " + url, flush=True)
    run("curl", "-fL", "--retry", "3", "-C", "-", "-o", part, url, "--progress-bar" if sys.stderr.isatty() else "-sS")
    h = hashlib.new(algorithm)
    with open(part, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    if h.hexdigest() != digest:
        part.unlink()
        die("%s is not the file it should be (checksum). Try again" % url)
    part.replace(to)


def unpack(archive, to):
    """Into a folder of its own that only appears once it is complete."""
    part = Path(str(to) + ".part")
    shutil.rmtree(part, ignore_errors=True)
    part.mkdir(parents=True)
    if HOST == "windows" or archive.name.endswith(".zip") and HOST == "linux":
        with (zipfile.ZipFile(archive) if archive.name.endswith(".zip") else tarfile.open(archive)) as z:
            z.extractall(part)
    elif archive.name.endswith(".zip"):
        run("unzip", "-q", archive, "-d", part)  # keeps the links and rights inside a Mac app
    else:
        run("tar", "-xf", archive, "-C", part)
    part.replace(to)
    archive.unlink()


def steam():
    """GodotSteam (MIT) with Valve's libraries: what the game needs to be played together. It is not in the
    repository, and without it everything but multiplayer works."""
    to = GAME / "addons" / "godotsteam"
    with tempfile.TemporaryDirectory() as t:
        z = Path(t) / "steam.zip"
        fetch(STEAM[0], z, "sha256", STEAM[1])
        unpack(z, Path(t) / "in")
        found = next((Path(t) / "in").glob("**/godotsteam.gdextension")).parent
        shutil.rmtree(to, ignore_errors=True)
        to.parent.mkdir(exist_ok=True)
        shutil.copytree(found, to, symlinks=True)


def godot_file(name):
    """A file of the Godot release, checked against the list there."""
    base = "https://github.com/godotengine/godot/releases/download/%s/" % GODOT
    sums = output("curl", "-fsSL", "--retry", "3", base + "SHA512-SUMS.txt")
    found = re.search(r"^([0-9a-f]{128})\s+\*?%s$" % re.escape(name), sums, re.M)
    if not found:
        die("no checksum for %s. Is there a network?" % name)
    to = TOOLS / name
    fetch(base + name, to, "sha512", found.group(1))
    return to


def godot():
    """The program. Its settings and templates lie next to it (._sc_), not among yours."""
    home = TOOLS / ("godot-" + GODOT)
    exe = home / {
        "linux": "Godot_v%s_linux.x86_64" % GODOT,
        "windows": "Godot_v%s_win64_console.exe" % GODOT,
        "macos": "Godot.app/Contents/MacOS/Godot",
    }[HOST]
    if not exe.exists():
        say("Godot " + GODOT)
        asset = {"linux": "linux.x86_64.zip", "windows": "win64.exe.zip", "macos": "macos.%s.zip" % ("arm64" if ARM else "x86_64")}[HOST]
        unpack(godot_file("Godot_v%s_%s" % (GODOT, asset)), home)
        exe.chmod(0o755)
    (home / "._sc_").touch()
    return exe


def templates(platforms):
    """The export templates, only those needed; the archive with all of them is 1.3 GB."""
    to = TOOLS / ("godot-" + GODOT) / "editor_data/export_templates" / GODOT.replace("-", ".")
    want = [PRESET[p][2] for p in platforms]
    if all((to / n).exists() for n in want):
        return
    say("Export templates (1.3 GB, once)")
    archive = godot_file("Godot_v%s_export_templates.tpz" % GODOT)
    to.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as z:
        for n in ["version.txt"] + [p[2] for p in PRESET.values()]:
            with z.open("templates/" + n) as src, open(to / (n + ".part"), "wb") as dst:
                shutil.copyfileobj(src, dst)
            (to / (n + ".part")).replace(to / n)
    archive.unlink()


def scons():
    """SCons and Zig, a C++ compiler that comes as a Python package, in a Python of their own."""
    venv = TOOLS / "python"
    python = venv / ("Scripts/python.exe" if HOST == "windows" else "bin/python")
    want = ["scons==" + SCONS, "ziglang==" + ZIG]
    note = venv / "installed.txt"
    if not note.exists() or note.read_text() != " ".join(want):
        say("SCons and the compiler")
        shutil.rmtree(venv, ignore_errors=True)
        if subprocess.run([sys.executable, "-m", "venv", str(venv)]).returncode:
            die("Python cannot make a venv. On Debian and Ubuntu: sudo apt install python3-venv")
        run(python, "-m", "pip", "install", "-q", "--disable-pip-version-check", *want)
        note.write_text(" ".join(want))
    zig = output(python, "-c", "import ziglang, os; print(os.path.join(os.path.dirname(ziglang.__file__), 'zig%s'))" % EXE)
    return [str(python), "-m", "SCons"], zig


def godot_cpp():
    if os.environ.get("GODOT_CPP"):
        return Path(os.environ["GODOT_CPP"]).resolve()
    to = CORE / "godot-cpp"
    if not (to / ".git").exists():
        run("git", "init", "-q", to)
    if output("git", "-C", to, "rev-parse", "-q", "--verify", "HEAD", stderr=subprocess.DEVNULL) != GODOT_CPP:
        say("godot-cpp")
        run("git", "-C", to, "fetch", "-q", "--depth", "1", "https://github.com/godotengine/godot-cpp", GODOT_CPP)
        run("git", "-C", to, "checkout", "-q", GODOT_CPP)
    return to


def java():
    home = os.environ.get("JAVA_HOME")
    if home and (Path(home) / ("bin/keytool" + EXE)).exists():
        return Path(home)
    to = TOOLS / "jdk-17"
    if not to.exists():
        say("Java 17")
        ask = "https://api.adoptium.net/v3/assets/latest/17/hotspot?image_type=jdk&vendor=eclipse&os=%s&architecture=%s"
        found = json.loads(output("curl", "-fsSL", ask % ({"macos": "mac"}.get(HOST, HOST), "aarch64" if ARM else "x64")) or "[]")
        if not found:
            die("found no Java 17. Install one and set JAVA_HOME")
        pack = found[0]["binary"]["package"]
        archive = TOOLS / pack["name"]
        fetch(pack["link"], archive, "sha256", pack["checksum"])
        unpack(archive, to)
    inside = next(to.glob("*/"))
    return inside / "Contents/Home" if HOST == "macos" else inside


def android_sdk():
    """An SDK of yours (ANDROID_HOME) or one in the toolchain. Google asks to accept its licence."""
    sdk = Path(os.environ.get("ANDROID_HOME") or TOOLS / "android-sdk").resolve()
    if " " in "%s%s" % (sdk, TOOLS):
        die("Google's tools for Android fail in a folder with a space in its name. Set FELONY_TOOLCHAIN to one without")
    need = {"ndk;" + NDK: sdk / "ndk" / NDK / "source.properties", "build-tools;" + BUILD_TOOLS: sdk / "build-tools" / BUILD_TOOLS / "source.properties", "platforms;android-36": sdk / "platforms/android-36/source.properties", "cmdline-tools;latest": sdk / "cmdline-tools/latest/source.properties", "platform-tools": sdk / "platform-tools/source.properties"}
    missing = [n for n, f in need.items() if not f.exists()]
    if missing:
        say("Android SDK: " + ", ".join(missing))
        tools = TOOLS / "android-tools"
        if not tools.exists():
            name, digest = SDK_TOOLS[HOST]
            archive = TOOLS / ("commandlinetools-%s.zip" % name)
            fetch("https://dl.google.com/android/repository/commandlinetools-%s-13114758_latest.zip" % name, archive, "sha256", digest)
            unpack(archive, tools)
        manager = tools / "cmdline-tools/bin" / ("sdkmanager.bat" if HOST == "windows" else "sdkmanager")
        manager.chmod(0o755)
        sdk.mkdir(parents=True, exist_ok=True)
        run(manager, "--sdk_root=%s" % sdk, *missing, env=dict(os.environ, JAVA_HOME=str(java())))
        if not all(need[n].exists() for n in missing):
            die("the Android packages were not installed. Was the licence accepted?")
    return sdk


# ---- Steps --------------------------------------------------------------------------------------


def lib(p, target):
    return BIN / (LIBRARY[p] % target)


def build_libs(wanted):
    """wanted: [(platform, target)]"""
    env = dict(os.environ)
    if any(p == "macos" for p, _ in wanted):
        if subprocess.run(["xcode-select", "-p"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode:
            die("the compiler is missing. Run: xcode-select --install")
        if output("pgrep", "-x", "Godot"):
            die("Godot is open and holds the library. Close it first")
    if any(p == "android" for p, _ in wanted):
        env["ANDROID_HOME"] = str(android_sdk())
    (command, zig), cpp = scons(), godot_cpp()
    for p, target in wanted:
        say("Library: %s, %s" % (p, target))
        args = SCONS_ARGS[p] + ["target=" + target, "godot_cpp=%s" % cpp.as_posix(), "-j%d" % (os.cpu_count() or 4)]
        if p in ("linux", "windows"):
            args.append("zig=" + Path(zig).as_posix())
        run(*command, *args, cwd=CORE, env=env)
        for junk in [f for e in ("*.a", "*.lib", "*.exp", "*.pdb") for f in BIN.glob(e)]:
            junk.unlink()
        if built_from(lib(p, target)) != source_id():
            die("%s does not have the number of these sources. Did they change during the build?" % lib(p, target).name)


def status():
    now = source_id()
    print("sources %s" % now)
    for p in LIBRARY:
        for t in (DEBUG, RELEASE):
            f = lib(p, t)
            has = built_from(f) if f.exists() else None
            print("%-52s %s" % (f.name, "missing" if not f.exists() else "current" if has == now else "OLD"))


def import_game():
    say("Import")
    run(godot(), "--headless", "--path", GAME, "--import")


def test():
    say("Tests (some minutes)")
    log, failed = [], False
    with subprocess.Popen([str(godot()), "--headless", "--path", str(GAME), "res://tests/tests.tscn"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace") as p:
        for line in p.stdout:
            print(line, end="", flush=True)
            log.append(line)
    failed = p.returncode or any("SCRIPT ERROR" in x for x in log) or not any("checks, 0 failed" in x for x in log)
    if failed:
        die("the tests failed")


def android_key(sdk, jdk):
    """Tells Godot where things are, and gives the key to sign with. True: it is a key of yours."""
    debug = TOOLS / "debug.keystore"
    if not debug.exists():
        run(jdk / ("bin/keytool" + EXE), "-genkeypair", "-keystore", debug, "-storepass", "android", "-keypass", "android", "-alias", "androiddebugkey", "-dname", "CN=Android Debug", "-keyalg", "RSA", "-validity", "10000")
    settings = {"android_sdk_path": sdk.as_posix(), "java_sdk_path": jdk.as_posix(), "debug_keystore": debug.as_posix(), "debug_keystore_user": "androiddebugkey", "debug_keystore_pass": "android"}
    f = TOOLS / ("godot-" + GODOT) / "editor_data" / ("editor_settings-%s.tres" % GODOT.split("-")[0])
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' + "".join('export/android/%s = "%s"\n' % x for x in settings.items()), encoding="utf-8")
    name = "GODOT_ANDROID_KEYSTORE_RELEASE_"
    path = os.environ.get(name + "PATH")
    if not path:
        os.environ.update({name + "PATH": str(debug), name + "USER": "androiddebugkey", name + "PASSWORD": "android"})
        return False
    if not Path(path).is_file():
        die("%sPATH: there is no %s" % (name, path))
    if not os.environ.get(name + "USER"):
        die("%sUSER is not set: the alias of the key" % name)
    if not os.environ.get(name + "PASSWORD"):
        os.environ[name + "PASSWORD"] = getpass.getpass("Password of %s: " % path)
    return Path(path).resolve() != debug


class Numbered:
    """The number in VERSION goes into the game while it is exported; the files are put back afterwards."""

    def __enter__(self):
        v = version()
        a, b, c = map(int, v.split("."))
        self.old = {f: f.read_bytes() for f in (GAME / "export_presets.cfg", GAME / "project.godot")}
        put = {"version/code": str(a * 10000 + b * 100 + c)}
        put.update({k: '"%s"' % v for k in ("version/name", "config/version", "application/short_version", "application/version")})
        for f, text in self.old.items():
            for key, value in put.items():
                text = re.sub(rb"(?m)^%s=[^\r\n]*" % key.encode(), ("%s=%s" % (key, value)).encode(), text)
            f.write_bytes(text)

    def __exit__(self, *_):
        for f, text in self.old.items():
            f.write_bytes(text)


def version():
    v = (ROOT / "VERSION").read_text().strip()
    if not re.fullmatch(r"\d+\.\d{1,2}\.\d{1,2}", v):
        die("the number in VERSION should look like 1.2.3")
    return v


def export(platforms):
    """Returns {platform: file}, and whether the Android app has a key of its own."""
    program = godot()
    signed = False
    if "android" in platforms:
        sdk = android_sdk()
        signed = android_key(sdk, java())
    made = {}
    with Numbered():
        for p in platforms:
            preset, name, _ = PRESET[p]
            say("Export: " + preset)
            folder = OUT / p
            shutil.rmtree(folder, ignore_errors=True)
            folder.mkdir(parents=True)
            subprocess.run([str(program), "--headless", "--path", str(GAME), "--export-release", preset, str(folder / name)])
            made[p] = folder / name
            if not made[p].exists():
                die("the export failed, see above")
            check(p, made[p])
    return made, signed


def check(p, made):
    """The library is in, and the game starts if it is one for this computer."""
    if p in ("macos", "android"):
        with zipfile.ZipFile(made) as z:
            inside = [n for n in z.namelist() if "libosmcore" in n]
    else:
        inside = list(made.parent.glob("*osmcore*"))
    if not inside:
        die("the game lacks the C++ library, it would not start")
    if p == "android":
        tools = android_sdk() / "build-tools" / BUILD_TOOLS
        signer = tools / ("apksigner.bat" if HOST == "windows" else "apksigner")
        run(signer, "verify", made, env=dict(os.environ, JAVA_HOME=str(java())))
        if "debuggable" in output(tools / ("aapt2" + EXE), "dump", "badging", made):
            die("the app is a debug build")
    if p != HOST:
        return
    say("Start it once without a window")
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) if sys.version_info >= (3, 10) else tempfile.TemporaryDirectory() as t:
        program = made
        if p == "macos":
            run("unzip", "-q", made, "-d", t)
            program = next(Path(t).glob("*.app/Contents/MacOS/*"))
        log = Path(t) / "log.txt"
        try:
            subprocess.run([str(program), "--headless", "--log-file", str(log), "--quit-after", "300", "--", "map=test-town"], timeout=120, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except subprocess.TimeoutExpired:
            pass
        text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
        if "Playing Test town" not in text or re.search("SCRIPT ERROR|Can't open dynamic library", text):
            die("the exported game does not start:\n" + text[-3000:])
        print("It starts and loads a city.")


NOTES = {
    "linux": "For 64-bit PCs with a graphics card that has Vulkan, and Ubuntu 22.04 or a distribution of that age or newer. Unpack `{0}` and start `felony-atlas.x86_64`; keep the files together. Worlds are stored in your home folder, so a new version finds them again.",
    "windows": "For 64-bit PCs with Windows 10 or 11 and a graphics card that has Vulkan or DirectX 12. Unpack `{0}` and start `felony-atlas.exe`; keep the files together. Worlds are stored in your user folder, so a new version finds them again.\n\nThe program is not signed, so Windows may warn at the first start: More info > Run anyway.",
    "macos": "For Macs with an Apple or Intel chip. Unpack `{0}` and start the app. Worlds are stored in your user folder, so a new version finds them again.\n\nThe app is not notarised by Apple, so macOS refuses the first start: System Settings > Privacy & Security > Open Anyway.",
    "android": "For phones and tablets with a 64-bit ARM processor. Download `{0}`, open it and allow the installation from this source.",
}
SIGNED = "\n\nInstalls over earlier signed releases; worlds are kept."
THROWAWAY = "\n\n**Test build**, signed with a throwaway key: no other version installs over it. To change to another one, uninstall it first, which deletes the saved worlds."


def pack(p, made, signed):
    """One file to give away, named as in the releases so far, and its notes."""
    v = version()
    to = OUT / "release"
    to.mkdir(parents=True, exist_ok=True)
    name = "felony-atlas-%s-%s-x86_64" % (v, p)
    if p == "android":
        f = to / ("felony-atlas-%s.apk" % v)
        shutil.copyfile(made, f)
    elif p == "macos":
        f = to / ("felony-atlas-%s-macos.zip" % v)
        shutil.copyfile(made, f)
    elif p == "linux":
        f = to / (name + ".tar.gz")

        def rights(i):  # Windows knows no right to execute
            i.mode, i.uid, i.gid, i.uname, i.gname = 0o755 if i.isdir() or i.name.endswith((".x86_64", ".so")) else 0o644, 0, 0, "", ""
            return i

        with tarfile.open(f, "w:gz") as t:
            t.add(made.parent, name, filter=rights)
    else:
        f = to / (name + ".zip")
        with zipfile.ZipFile(f, "w", zipfile.ZIP_DEFLATED) as z:
            for x in sorted(made.parent.rglob("*")):
                if x.is_file():
                    z.write(x, "%s/%s" % (name, x.relative_to(made.parent).as_posix()))
    text = NOTES[p].format(f.name) + ((SIGNED if signed else THROWAWAY) if p == "android" else "")
    text += "\n\nMap data (C) OpenStreetMap contributors, ODbL. SHA-256: `%s`\n" % hashlib.sha256(f.read_bytes()).hexdigest()
    notes = to / ("notes-%s.md" % p)
    notes.write_text(text, encoding="utf-8")
    return f, notes


def git(*args):
    return output("git", "-C", ROOT, *args)


def may_publish(platforms):
    """Before the long part: what would stop it at the end."""
    if not shutil.which("gh"):
        die("--publish needs the GitHub command line, https://cli.github.com, and once: gh auth login")
    run("gh", "auth", "status", cwd=ROOT)
    changed = [x for x in git("status", "--porcelain").splitlines() if "godot/bin/" not in x]
    if changed:
        die("not committed yet, so the tag would not be what you give away:\n" + "\n".join(changed))
    run("git", "-C", ROOT, "fetch", "-q", "origin")
    if not git("branch", "-r", "--contains", "HEAD"):
        die("this commit is not on GitHub yet. Push it first")
    for p in platforms:
        tag = "%s-v%s" % (p, version())
        if git("ls-remote", "origin", "refs/tags/" + tag):
            die("%s exists already. Raise the number in VERSION" % tag)


def publish(p, f, notes, signed):
    tag = "%s-v%s" % (p, version())
    more = ["--prerelease"] if p == "android" and not signed else []
    names = {"linux": "Linux", "windows": "Windows", "macos": "macOS", "android": "Android"}
    say("Publish " + tag)
    run("gh", "release", "create", tag, f, "--target", git("rev-parse", "HEAD"), "--title", "Felony Atlas %s for %s" % (version(), names[p]), "--notes-file", notes, *more, cwd=ROOT)


def main():
    if HOST == "?" or HOST != "macos" and ARM:
        die("this runs on a Mac, or on Linux and Windows with an Intel or AMD processor")
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter, usage="build.py COMMAND [PLATFORM ...] [options]")
    a.add_argument("command", choices=["libs", "status", "test", "app", "release", "setup", "steam"], metavar="COMMAND")
    a.add_argument("platforms", nargs="*", metavar="PLATFORM", help="linux, windows, macos, android; nothing: this computer")
    a.add_argument("--editor", action="store_true", help="libs: only the library for the editor")
    a.add_argument("--skip-tests", action="store_true", help="release: without the tests")
    a.add_argument("--publish", action="store_true", help="release: make tag and release on GitHub")
    o = a.parse_args()
    platforms = list(dict.fromkeys(o.platforms)) or [HOST]
    for p in platforms:
        if p not in PRESET:
            die("unknown platform: %s (linux, windows, macos, android)" % p)
        if p == "macos" and HOST != "macos" and o.command != "status":
            die("macOS can only be built on a Mac")

    if o.command == "status":
        return status()
    if o.command == "setup":
        scons(), godot_cpp(), godot(), templates(platforms)
        if "android" in platforms:
            java(), android_sdk()
        return say("Done, everything is in %s and godot/core/godot-cpp" % TOOLS)
    if o.command == "steam":
        steam()
        import_game()
        return say("Done. Games built from now on have multiplayer, wherever Steam runs")
    if o.command == "libs":
        build_libs([(p, t) for p in platforms for t in ((DEBUG,) if o.editor else (DEBUG, RELEASE))])
        return say("Done. Open godot/project.godot" if HOST in platforms else "Done")
    if o.command == "test":
        build_libs([(HOST, DEBUG)])
        import_game()
        test()
        return say("Done")

    if o.publish and o.command == "release":
        may_publish(platforms)
    # Godot itself needs the library of this computer to read the scripts while it exports.
    build_libs([(HOST, DEBUG)] + [(p, RELEASE) for p in platforms])
    templates(platforms)
    import_game()
    if o.command == "release" and not o.skip_tests:
        test()
    made, signed = export(platforms)
    if o.command == "app":
        return say("Done: " + ", ".join(str(f.relative_to(ROOT)) for f in made.values()))
    packed = {p: pack(p, f, signed) for p, f in made.items()}
    if o.publish:
        for p, (f, notes) in packed.items():
            publish(p, f, notes, signed)
    say("Done:\n" + "\n".join("%s   (text for GitHub: %s)" % (f.relative_to(ROOT), n.name) for f, n in packed.values()))


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(130)
