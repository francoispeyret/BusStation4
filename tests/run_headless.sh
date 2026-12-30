#!/bin/sh
# Depuis un projet déjà importé. Sans argument, exécuter toutes les suites
# autonomes de la CI. Sinon, accepter par exemple « demo_route coop_run ».
set -eu
cd "$(dirname "$0")/.."

godot_bin=${GODOT_BIN:-godot}
if [ "$godot_bin" = godot ] && ! command -v godot >/dev/null 2>&1 && [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
    godot_bin=/Applications/Godot.app/Contents/MacOS/Godot
fi

if [ "$#" -eq 0 ]; then
    # Les scénarios du jeu complet restent appelables individuellement.
    set -- \
        startup demo_flow demo_isolation demo_route demo_powers demo_garage \
        player_profiles profile_switch button_weight cockpit visor play_pages race_feedback \
        talent_run spell_shortcuts run_store run_saves cinematic \
        coop_scene coop_finale coop_run coop_lan coop_boss_objects driver_ui interface_audio \
        benchmark coach_camera bus_stops road_impacts airstyle_hud pickup_popup boss_fx
fi

log=$(mktemp "${TMPDIR:-/tmp}/bs4-tests.XXXXXXXX")
trap 'rm -f "$log"' EXIT
for suite do
    printf '\n— %s —\n' "$suite"
    # Une erreur GDScript peut interrompre une fonction sans changer le code de sortie.
    if ! "$godot_bin" --headless --script "res://tests/$suite.gd" >"$log" 2>&1 || grep -q 'ERROR:' "$log"; then
        cat "$log" >&2
        exit 1
    fi
    cat "$log"
done
printf '\nSuites Godot réussies · %d\n' "$#"
