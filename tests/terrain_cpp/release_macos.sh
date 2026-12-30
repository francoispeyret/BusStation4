#!/bin/sh
# Le moteur de distribution ne dispose pas de --script. Changer la scène
# principale uniquement dans la copie de mesure, sans modifier le projet.
set -eu
case "${1:-}" in
    ""|--race|--present) ;;
    *) echo "$0 [--race|--present]" >&2; exit 1 ;;
esac
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
root=$(CDPATH= cd -- "$here/../.." && pwd -P)
export TERRAIN_CACHE=${TERRAIN_CACHE:-$(mktemp -d "${TMPDIR:-/tmp}/bs4-terrain.XXXXXXXX")}
"$here/run.sh" --build-only
cache=$(CDPATH= cd -- "$TERRAIN_CACHE" && pwd -P)
godot=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
templates="${GODOT_TEMPLATES:-$HOME/Library/Application Support/Godot/export_templates/4.8.stable}"
binary=godot_macos_release.$(uname -m)
unzip -jo "$templates/macos.zip" "macos_template.app/Contents/MacOS/$binary" -d "$cache"
scratch=$(mktemp -d "$cache/project.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
cd "$root"
git ls-files -z --cached | rsync -a --from0 --files-from=- . "$scratch/"
mkdir -p "$scratch/native/terrain/bin"
cp native/terrain/bin/libterrain.dylib "$scratch/native/terrain/bin/"
mode=${1:-}
if [ -n "$mode" ]; then
    cp "$here/race.gd" "$scratch/terrain_entry.gd"
    name=race
    resolution=960x540
    if [ "$mode" = --present ]; then
        name=present
        resolution=1280x720
    fi
    set -- --resolution "$resolution" --disable-vsync --fixed-fps 60 --rendering-method forward_plus --audio-driver Dummy
else
    sed -e 's/^extends SceneTree$/extends Node/' -e 's/^func _initialize()/func _ready()/' \
        -e 's/await process_frame/await get_tree().process_frame/' \
        -e 's/quit(/get_tree().quit(/g' "$here/benchmark.gd" > "$scratch/terrain_entry.gd"
    name=release
    set -- --headless
fi
cd "$scratch"
cat > terrain_entry.tscn <<'SCENE'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://terrain_entry.gd" id="1"]

[node name="TerrainBenchmark" type="Node"]
script = ExtResource("1")
SCENE
sed 's|^run/main_scene=.*|run/main_scene="res://terrain_entry.tscn"|' project.godot > terrain.project
mv terrain.project project.godot
"$godot" --headless --log-file "$cache/release-import.log" --import
"$godot" --headless --log-file "$cache/release-pack.log" --export-pack macOS "$cache/$binary.pck"
cd "$cache"
"./$binary" "$@" --log-file "$cache/$name.log" -- "$cache/$name.json" ${mode:+"$mode"}
if grep -Eq 'SCRIPT ERROR:|Failed to load script' "$cache/$name.log"; then
    exit 1
fi
printf 'Rapport dans %s/%s.json\n' "$cache" "$name"
