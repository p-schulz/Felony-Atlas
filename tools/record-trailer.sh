#!/bin/bash
# Records a trailer of the game: the city (76 seconds) or the story (90 seconds), every frame finished, however long the machine takes.
#   tools/record-trailer.sh                       1920x1080, 60 pictures a second -> build/trailer.mp4
#   tools/record-trailer.sh 3840x2160 60 my.mp4   size, pictures a second, file
#   tools/record-trailer.sh 1920x1080 60 story.mp4 story    the second one
#   tools/record-trailer.sh 1920x1080 60 ink.mp4 city ink    people and vehicles drawn in ink
# Needs Godot 4.8 in /Applications or as `godot` (or its program in $GODOT) and the library of the
# game in godot/bin. With ffmpeg it becomes an .mp4, without it stays an .avi with a black start.
set -euo pipefail
size="${1:-1920x1080}"; fps="${2:-60}"
root="$(cd "$(dirname "$0")/.." && pwd)"
which="${4:-city}"
case "$which" in city) film=trailer;; story) film=story-trailer;; *) echo "usage: $0 [1920x1080] [60] [file.mp4] [city|story]" >&2; exit 1;; esac
out="${3:-$root/build/$film.mp4}"
godot="${GODOT:-}"
if [ -z "$godot" ]; then
	if [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then godot=/Applications/Godot.app/Contents/MacOS/Godot; else godot="$(command -v godot || true)"; fi
fi
[ -n "$godot" ] && [ -x "$godot" ] || { echo "error: no Godot. Set GODOT to its program" >&2; exit 1; }
[[ "$size" =~ ^[0-9]+x[0-9]+$ && "$fps" =~ ^[0-9]+$ ]] || { echo "usage: $0 [1920x1080] [60] [file.mp4] [city|story]" >&2; exit 1; }
[ "$fps" -ge 10 ] || { echo "error: at least 10 pictures a second, the game does not take longer steps" >&2; exit 1; }

mkdir -p "$(dirname "$out")"
raw="${out%.*}.raw.avi"; log="${out%.*}.log"
[ -d "$root/godot/.godot/imported" ] || "$godot" --headless --path "$root/godot" --import
# The recorder takes its size from the project's settings, not from --resolution.
over="$root/godot/override.cfg"
[ ! -e "$over" ] || { echo "error: $over is in the way" >&2; exit 1; }
trap 'rm -f "$over"' EXIT
printf '[display]\nwindow/size/viewport_width=%s\nwindow/size/viewport_height=%s\n' "${size%x*}" "${size#*x}" > "$over"
echo "recording $size at $fps, this may take a while"
"$godot" --path "$root/godot" --windowed --resolution "$size" --disable-vsync --write-movie "$raw" --fixed-fps "$fps" ${GODOT_ARGS:-} -- "$film" ${5:-} 2>&1 | tee "$log" | grep -E "TRAILER|SCRIPT ERROR" || true
last="$(sed -n 's/^TRAILER LASTS //p' "$log")"
from="$(sed -n 's/^TRAILER BEGINS AT //p' "$log")"
[ -n "$from" ] || { echo "error: it did not begin, see $log" >&2; exit 1; }
grep -q "^TRAILER ENDS" "$log" || { echo "error: it did not end, see $log" >&2; exit 1; }
if ! command -v ffmpeg >/dev/null; then echo "no ffmpeg here: $raw, the film begins at $from s"; exit 0; fi
ffmpeg -y -v error -ss "$from" -i "$raw" -t "$last" -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$out"
rm "$raw" "$log"
echo "$out"
