#!/bin/sh
# Un dossier TERRAIN_CACHE par copie de travail pour réutiliser la compilation.
set -eu
case "$#:${1:-}" in
    0:|1:--build-only|1:--verify-only) ;;
    *) echo "$0 [--build-only|--verify-only]" >&2; exit 1 ;;
esac

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
project=$(CDPATH= cd -- "$source_dir/../.." && pwd -P)
cache=${TERRAIN_CACHE:-$(mktemp -d "${TMPDIR:-/tmp}/bs4-terrain.XXXXXXXX")}
mkdir -p "$cache"
cache=$(CDPATH= cd -- "$cache" && pwd -P)
TERRAIN_CACHE="$cache" "$project/native/terrain/build.sh"
if [ "${1:-}" = --build-only ]; then
    exit 0
fi

if [ -z "${GODOT_BIN:-}" ] && ! command -v godot >/dev/null && [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
    GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
fi
report="$cache/results.json"
if [ "${1:-}" = --verify-only ]; then
    report="$cache/validation.json"
fi
godot_bin=${GODOT_BIN:-godot}
"$godot_bin" --headless --path "$project" --log-file "$cache/import.log" --import
"$godot_bin" --headless --path "$project" --log-file "$cache/benchmark.log" \
    --script res://tests/terrain_cpp/benchmark.gd -- "$report" "$@"
if grep -Eq 'SCRIPT ERROR:|Failed to load script' "$cache/benchmark.log"; then
    exit 1
fi
printf 'Rapport dans %s\n' "$report"
