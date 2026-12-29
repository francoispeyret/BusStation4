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


func handle_input(event: InputEvent, run: Run, preview := Callable()) -> bool:
	var action := command(event, run)
	if action.is_empty():
		return false
	if action.begins_with("direct") and preview.is_valid() and preview.call(int(action.right(1)) - 1):
		return true
	apply_command(action, run)
	return true


static func apply_command(action: String, run: Run) -> void:
	if action == "swap":
		run.swap_spell()
	elif run.talent_ranks.get("direct", 0):
		run.release_spell(int(action.right(1)) - 1)


static func command(event: InputEvent, run: Run, player := -1) -> String:
	if not event.is_pressed() or event.is_echo() or run.phase != "driving" or run.finished or run.spell_queue.is_empty():
		return ""
	var swap: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y
	if event is InputEventKey:
		if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
			return ""
		# Laisser la priorité aux deux colonnes du clavier personnalisable.
		for action in Keyboard.LEFT + Keyboard.RIGHT:
			if action in Keyboard.DIRECT_LEFT or action in Keyboard.DIRECT_RIGHT:
				continue
			if event.is_action(action):
				return ""
		if run.talent_ranks.get("direct", 0):
			# Les chiffres de la rangée supérieure restent accessibles sans Maj sur AZERTY.
			var digit: InputEventKey = event
			if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
				digit = event.duplicate()
				digit.keycode = event.physical_keycode
			for i in mini(run.spell_queue.size(), Keyboard.DIRECT_LEFT.size()):
				if (player != 1 and digit.is_action(Keyboard.DIRECT_LEFT[i])) or (
						player != 0 and digit.is_action(Keyboard.DIRECT_RIGHT[i])):
					return "direct%d" % (i + 1)
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		swap = key == (KEY_BACKSPACE if player == 1 else KEY_TAB)
	if swap and run.talent_ranks.get("swap", 0) > 0:
		return "swap"
	return ""
