#!/bin/sh
# Construit la bibliothèque pour la plateforme hôte, hors du dossier de ressources.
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
case "$(uname -s)" in
    Darwin)
        set -- -G Ninja '-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64' -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0
        library=libterrain.dylib
        output=libterrain.dylib
        ;;
    Linux)
        set -- -G Ninja
        library=libterrain.so
        output=linux.bin
        ;;
    MINGW*|MSYS*)
        # CMake détecte la version de Visual Studio installée sur le runner.
        # Seule l’architecture doit correspondre au modèle Godot Windows.
        set -- -A x64
        library=terrain.dll
        output=windows.bin
        ;;
    *) echo "Plateforme non prise en charge." >&2; exit 1 ;;
esac
# Ninja et MSBuild relancent CMake si les sources de configuration changent.
if [ ! -f "$build/CMakeCache.txt" ] || ! grep -Fqx "CMAKE_HOME_DIRECTORY:INTERNAL=$source_dir" "$build/CMakeCache.txt"; then
    cmake -S "$source_dir" -B "$build" "$@" -DCMAKE_BUILD_TYPE=Release -DGODOT_CPP_DIR="$bindings"
fi
cmake --build "$build" --config Release --target terrain --parallel

mkdir -p "$source_dir/bin"
cp "$build/$library" "$source_dir/bin/$output.tmp"
mv -f "$source_dir/bin/$output.tmp" "$source_dir/bin/$output"
printf 'Bibliothèque installée dans %s/bin/%s\n' "$source_dir" "$output"
