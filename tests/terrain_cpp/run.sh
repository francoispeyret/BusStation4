#!/bin/sh
# Un dossier TERRAIN_CACHE par copie de travail pour réutiliser la compilation.
set -eu
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
project=$(CDPATH= cd -- "$source_dir/../.." && pwd -P)
cache=${TERRAIN_CACHE:-$(mktemp -d "${TMPDIR:-/tmp}/bs4-terrain.XXXXXXXX")}
mkdir -p "$cache"
cache=$(CDPATH= cd -- "$cache" && pwd -P)
case "$cache/" in
    "$project/"*) echo "Choisir un TERRAIN_CACHE hors du projet Godot." >&2; exit 1 ;;
esac
printf 'TERRAIN_CACHE=%s\n' "$cache"

bindings="$cache/godot-cpp"
revision=27d9dd23c83871e0619fca5dc2cddfbfd69e926a
if [ ! -e "$bindings/.git" ]; then
    git init -q "$bindings"
fi
if ! git -C "$bindings" rev-parse --verify --quiet HEAD >/dev/null; then
    git -C "$bindings" fetch --depth 1 https://github.com/godotengine/godot-cpp.git "$revision"
    git -C "$bindings" checkout --detach "$revision"
fi
if [ "$(git -C "$bindings" rev-parse HEAD)" != "$revision" ]; then
    echo "Version de godot-cpp différente dans $bindings. Choisir un autre TERRAIN_CACHE." >&2
    exit 1
fi

build="$cache/build"
# Laisser Ninja relancer CMake sur modification du projet. Une configuration
# systématique régénérerait les en-têtes godot-cpp à chaque mesure.
if [ ! -f "$build/build.ninja" ] || ! grep -Fqx "CMAKE_HOME_DIRECTORY:INTERNAL=$source_dir" "$build/CMakeCache.txt"; then
    cmake -S "$source_dir" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DGODOT_CPP_DIR="$bindings"
fi
cmake --build "$build" --target terrain
if [ "${1:-}" = --build-only ]; then
    exit 0
fi

if [ -z "${GODOT_BIN:-}" ] && ! command -v godot >/dev/null && [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
    GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot
fi
report="$cache/results.json"
if [ "${1:-}" = --verify-only ]; then
    report="$cache/validation.json"
elif [ "$#" -ne 0 ]; then
    echo "Usage: $0 [--build-only|--verify-only]" >&2
    exit 1
fi
godot_bin=${GODOT_BIN:-godot}
"$godot_bin" --headless --path "$project" --log-file "$cache/import.log" --import
"$godot_bin" --headless --path "$project" --log-file "$cache/benchmark.log" \
    --script res://tests/terrain_cpp/benchmark.gd -- "$build/terrain.gdextension" "$report" "$@"
if grep -Eq 'SCRIPT ERROR:|Failed to load script' "$cache/benchmark.log"; then
    exit 1
fi
printf 'Rapport dans %s\n' "$report"
