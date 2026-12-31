#!/bin/sh
# Construire deux paquets éphémères avec le même pilote de course.
# Les deux worktrees doivent avoir leur bibliothèque native macOS.
set -eu
if [ "$#" != 2 ]; then
    echo "$0 worktree-reference dossier-de-mesures" >&2
    exit 1
fi
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
current=$(CDPATH= cd -- "$here/../.." && pwd -P)
reference=$(CDPATH= cd -- "$1" && pwd -P)
mkdir -p "$2"
out=$(CDPATH= cd -- "$2" && pwd -P)
godot=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
templates="${GODOT_TEMPLATES:-$HOME/Library/Application Support/Godot/export_templates/4.8.stable}"
binary=godot_macos_release.$(uname -m)
cache=$(mktemp -d "${TMPDIR:-/tmp}/bs4-gpu-race.XXXXXXXX")
trap 'rm -rf "$cache"' EXIT
cmp "$reference/native/terrain/bin/libterrain.dylib" "$current/native/terrain/bin/libterrain.dylib"
mkdir -p "$cache/MacOS" "$cache/Frameworks"
cp "$current/native/terrain/bin/libterrain.dylib" "$cache/Frameworks/"
unzip -jo "$templates/macos.zip" "macos_template.app/Contents/MacOS/$binary" -d "$cache/MacOS"

prepare_pack() (
    name=$1
    scratch="$cache/$name"
    mkdir -p "$scratch"
    cd "$2"
    git ls-files -z --cached | rsync -a --from0 --files-from=- . "$scratch/"
    mkdir -p "$scratch/native/terrain/bin"
    cp native/terrain/bin/libterrain.dylib "$scratch/native/terrain/bin/"
    cp "$here/race.gd" "$scratch/race_entry.gd"
    cd "$scratch"
    cat > race_entry.tscn <<'SCENE'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://race_entry.gd" id="1"]

[node name="Race" type="Node"]
script = ExtResource("1")
SCENE
    sed 's|^run/main_scene=.*|run/main_scene="res://race_entry.tscn"|' project.godot > race.project
    mv race.project project.godot
    "$godot" --headless --import > "$out/$name-import.log" 2>&1
    "$godot" --headless --export-pack macOS "$cache/$name.pck" > "$out/$name-pack.log" 2>&1
    if grep 'ERROR:' "$out/$name-import.log" "$out/$name-pack.log"; then exit 1; fi
)

prepare_pack ref "$reference"
prepare_pack new "$current"
cd "$cache/MacOS"
for pass in ref-1 new-1 new-2 ref-2; do
    echo "$pass"
    # Le modèle de distribution ouvre le PCK homonyme à côté du binaire.
    ln -f "$cache/${pass%-*}.pck" "$binary.pck"
    "./$binary" --resolution 1280x720 --disable-vsync --fixed-fps 60 \
        --rendering-method forward_plus --audio-driver Dummy --log-file "$out/$pass.log" -- "$out/$pass.json"
    if grep -Eq 'ERROR:|Failed to load script' "$out/$pass.log"; then exit 1; fi
    test -s "$out/$pass.json"
done
