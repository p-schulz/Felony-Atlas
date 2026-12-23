#!/bin/bash
# Builds the C++ library of the game on a Mac (Intel and Apple chips in one file) into godot/bin.
#   tools/build-macos.sh           both libraries: debug for the editor, release for exports
#   tools/build-macos.sh editor    only the one the editor needs, half the work
#   tools/build-macos.sh app       both, then exports the game to build/macos/felony-atlas.zip
# Needs the command line tools of Xcode (xcode-select --install), nothing else: godot-cpp and SCons
# are fetched into godot/core, where git ignores them. "app" also needs Godot 4.8 in /Applications
# (or its program in $GODOT) with the export templates installed.
set -euo pipefail

CPP_COMMIT=7d69bf214ce5f4bd2a75ce9047f606bdd536e679      # the same as in .github/workflows/build.yml
SCONS=4.9.1
what="${1:-all}"
say() { printf '\n== %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

case "$what" in all|app) targets="template_debug template_release" ;; editor) targets="template_debug" ;; *) die "unknown: $what (nothing, editor or app)" ;; esac
[ "$(uname -s)" = Darwin ] || die "this one is for a Mac; the other systems are in docs/building.md"
xcode-select -p >/dev/null 2>&1 || die "the compiler is missing. Run: xcode-select --install"
if pgrep -x Godot >/dev/null; then die "Godot is open and holds the library. Close it first."; fi

root="$(cd "$(dirname "$0")/.." && pwd)"
core="$root/godot/core"
godot="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [ "$what" = app ]; then
	[ -x "$godot" ] || die "no Godot at $godot. Set GODOT to the program inside your Godot.app"
	case "$("$godot" --version)" in 4.8.stable*) ;; *) die "the game needs Godot 4.8 stable, this is $("$godot" --version)" ;; esac
fi

cpp="${GODOT_CPP:-$core/godot-cpp}"
if [ -z "${GODOT_CPP:-}" ]; then
	say "godot-cpp"
	[ -d "$cpp/.git" ] || git init -q "$cpp"
	if [ "$(git -C "$cpp" rev-parse -q --verify HEAD || true)" != "$CPP_COMMIT" ]; then
		git -C "$cpp" fetch -q --depth 1 https://github.com/godotengine/godot-cpp "$CPP_COMMIT"
		git -C "$cpp" checkout -q "$CPP_COMMIT"
	fi
fi

say "SCons"
venv="$core/build/venv"
[ -x "$venv/bin/scons" ] || { python3 -m venv "$venv"; "$venv/bin/python" -m pip install -q "scons==$SCONS"; }

jobs="$(sysctl -n hw.ncpu)"
for t in $targets; do
	say "$t"
	(cd "$core" && "$venv/bin/scons" platform=macos arch=universal target="$t" godot_cpp="$cpp" -j"$jobs")
	lib="$root/godot/bin/libosmcore.macos.$t.universal.dylib"
	[ -f "$lib" ] || die "$lib was not made"
	lipo -info "$lib"
done

if [ "$what" = app ]; then
	say "Export"
	mkdir -p "$root/build/macos"
	rm -f "$root/build/macos/felony-atlas.zip"
	"$godot" --headless --path "$root/godot" --import
	# The number from VERSION goes into the app; the files are put back afterwards.
	v="$(cat "$root/VERSION")"
	keep="$(mktemp -d)"
	cp "$root/godot/export_presets.cfg" "$root/godot/project.godot" "$keep/"
	trap 'cp "$keep/export_presets.cfg" "$keep/project.godot" "$root/godot/"; rm -rf "$keep"' EXIT
	sed "s|^application/short_version=.*|application/short_version=\"$v\"|; s|^application/version=.*|application/version=\"$v\"|" "$keep/export_presets.cfg" > "$root/godot/export_presets.cfg"
	sed "s|^config/version=.*|config/version=\"$v\"|" "$keep/project.godot" > "$root/godot/project.godot"
	"$godot" --headless --path "$root/godot" --export-release macOS "$root/build/macos/felony-atlas.zip"
	[ -f "$root/build/macos/felony-atlas.zip" ] || die "the export failed. Are the export templates installed? (Editor > Manage Export Templates)"
	unzip -l "$root/build/macos/felony-atlas.zip" | grep -c "libosmcore.*dylib" >/dev/null || die "the app lacks the library, it would not start"
	say "Done: build/macos/felony-atlas.zip"
else
	say "Done. Open godot/project.godot"
fi
