extends RefCounted
## Raccourcis de carrière, indépendants des socles 3D de la file.

const Run := preload("res://arcade/run.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const TITLES := {
	"snowflake": "Flocon", "alien": "OVNI", "balloon": "Ballon",
	Run.Surfer.BALL: "Ballon de plage", "rocket": "Fusée",
	"jump": "Saut", "double_jump": "Double saut",
	"magnet": "Aimant", "super_magnet": "Super aimant",
	"bike": "Vélo", "super_bike": "Super vélo", "super_saw": "Super scie",
	"super_eagle": "Super aigle", "mega_eagle": "Méga aigle",
	"ultra_eagle": "ULTRA aigle", "ultra_ram": "ULTRA moutmout", "ultra_moth": "ULTRA sphynx",
	"ultra_butterfly": "ULTRA papillon", "ultra_turtle": "ULTRA tortue", "ultra_cat": "ULTRA chat",
	"ultra_rabbit": "ULTRA lapin", "ultra_fennec": "ULTRA fennec", "ultra_whale": "ULTRA baleine",
	"giga_eagle": "GIGA aigle",
	Run.AttackSpell.SAW: "Scie", Run.AttackSpell.EAGLE: "Aigle",
}


func handle_input(event: InputEvent, run: Run) -> bool:
	if not event.is_pressed() or event.is_echo() or run.player_count != 1 or run.phase != "driving" \
			or run.finished or run.spell_queue.is_empty() or run.alien_transport_active():
		return false
	var swap: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y
	if event is InputEventKey:
		if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
			return false
		# Laisser la priorité aux deux colonnes du clavier personnalisable.
		for action in Keyboard.LEFT + Keyboard.RIGHT:
			if event.is_action(action):
				return false
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		swap = key == KEY_TAB
		var index := int(key) - KEY_1
		if index >= 0 and index < run.spell_queue.size() and run.talent_ranks.get("direct", 0) > 0:
			if run.active_spell.is_empty() or (index == 0 and (run.can_double_jump() or run.can_rabbit_jump())):
				run.release_spell(index)
			return true
	if swap and run.talent_ranks.get("swap", 0) > 0:
		if run.active_spell.is_empty() and run.spell_queue.size() > 1:
			run.swap_spell()
		return true
	return false
