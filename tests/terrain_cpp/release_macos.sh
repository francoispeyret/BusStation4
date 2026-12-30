#!/bin/sh
# Comparer avec le moteur de distribution. La copie de mesure contient
# une scène d'entrée dédiée, sans toucher aux préréglages du jeu.
set -eu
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
git archive --format=tar HEAD | tar -xf - -C "$scratch"
# Le moteur Release ne dispose pas de --script. Utiliser la même boucle de
# mesure en adaptant les seuls points d'entrée et de sortie de SceneTree.
sed -e 's/^extends SceneTree$/extends Node/' -e 's/^func _initialize()/func _ready()/' \
    -e 's/await process_frame/await get_tree().process_frame/' \
    -e 's/quit(/get_tree().quit(/g' "$here/benchmark.gd" > "$scratch/terrain_entry.gd"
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
"./$binary" --headless --log-file "$cache/release.log" -- \
    "$cache/build/terrain.gdextension" "$cache/release.json"
if grep -Eq 'SCRIPT ERROR:|Failed to load script' "$cache/release.log"; then
    exit 1
fi
printf 'Rapport dans %s/release.json\n' "$cache"
