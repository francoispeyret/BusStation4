#!/bin/sh
# Depuis un projet déjà importé. Sans argument, exécuter toutes les suites
# autonomes de la CI. Sinon, accepter par exemple « run_contracts coop_run ».
set -eu
cd "$(dirname "$0")/.."

godot_bin=${GODOT_BIN:-godot}
if [ "$godot_bin" = godot ] && ! command -v godot >/dev/null 2>&1 && [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
    godot_bin=/Applications/Godot.app/Contents/MacOS/Godot
fi

if [ "$#" -eq 0 ]; then
    set -- \
        startup player_profiles profile_switch button_weight visor cockpit play_pages scene_smoke race_feedback \
        career_run career workshop_objectives talent_run talent_store spell_shortcuts \
        run_contracts median run_snapshot run_store run_saves cinematic trailer \
        coop_scene coop_run coop_lan coop_boss_objects driver_ui interface_audio gamepad cabinet_options world_scores \
        effects_audio landscapes benchmark fleet coach_camera bus_stops traffic road_items road_patterns road_impacts \
        road_bonuses spell_queue power_rules power_unlocks airstyle airstyle_hud pickup_popup \
        epic_spells epic_fauna epic_guardians ultra_shots ultra_intro attack_spells projectile_fx spell_pulses \
        boss_encounter boss_fx alien_encounter spider_encounter snowplow_encounter \
        jackie_encounter jackie_view surfer_encounter gwen_encounter michu_encounter \
        michu_attacks michu_view michu_audio game_updates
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
