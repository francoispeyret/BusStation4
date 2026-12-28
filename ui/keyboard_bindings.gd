extends RefCounted
## En solo et en LAN les deux colonnes commandent le même bus.

const MOVEMENT_COUNT := 5
const DIRECT_LEFT := [&"direct_1", &"direct_2", &"direct_3"]
const DIRECT_RIGHT := [&"direct_1_p2", &"direct_2_p2", &"direct_3_p2"]
const LEFT := [&"drive_left", &"drive_right", &"speed_down", &"speed_up", &"brake",
	&"dodge_left", &"dodge_right", &"release_spell"] + DIRECT_LEFT
const RIGHT := [&"drive_left_p2", &"drive_right_p2", &"speed_down_p2", &"speed_up_p2", &"brake_p2",
	&"dodge_left_p2", &"dodge_right_p2", &"release_spell_right"] + DIRECT_RIGHT
const TITLES := ["Gauche", "Droite", "Ralentir", "Accélérer", "Freiner",
	"Drift gauche", "Drift droite", "Lancer le sort"]
const NAMES := {KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓",
	KEY_ENTER: "Entrée", KEY_KP_ENTER: "Pavé Entrée", KEY_SPACE: "Espace",
	KEY_BACKSPACE: "Retour", KEY_DELETE: "Suppr", KEY_HOME: "Début", KEY_END: "Fin"}


static func defaults(action: StringName) -> Array:
	var events: Array = ProjectSettings.get_setting("input/" + action).events
	return events.filter(func(e): return e is InputEventKey)


static func code(event: InputEventKey) -> Key:
	if event.keycode:
		return event.keycode
	if DisplayServer.get_name() == "headless":
		return event.physical_keycode
	return DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)


static func label(key: Key) -> String:
	if key in NAMES:
		return NAMES[key]
	return OS.get_keycode_string(key).replace("Kp ", "Pavé ")


static func names(action: StringName) -> PackedStringArray:
	var result := PackedStringArray()
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			result.append(label(code(event)))
	return result


static func slot(action: StringName, index: int) -> String:
	return "%s:%d" % [action, index]


static func assignable(key: int) -> bool:
	return key >= KEY_SPACE and key < KEY_UNKNOWN and key not in [
		KEY_ESCAPE, KEY_P, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META,
		KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK] and not OS.get_keycode_string(key).is_empty()


# Les anciens profils pouvaient déjà employer les chiffres pour la conduite.
# Réutiliser les touches libérées sans déplacer leurs commandes personnalisées.
static func migrate_direct_keys(changes: Dictionary) -> void:
	var used := {}
	var freed: Array[Key] = []
	for action in LEFT + RIGHT:
		var keys := defaults(action)
		for index in keys.size():
			var id := slot(action, index)
			if action in DIRECT_LEFT or action in DIRECT_RIGHT:
				if changes.has(id):
					return
				continue
			var original := code(keys[index])
			var value = changes.get(id, original)
			if not (value is int or value is float):
				return
			used[int(value)] = true
			if changes.has(id):
				freed.append(original)
	for action in DIRECT_LEFT + DIRECT_RIGHT:
		var keys := defaults(action)
		for index in keys.size():
			if not used.has(code(keys[index])):
				continue
			while not freed.is_empty() and used.has(freed.back()):
				freed.pop_back()
			if freed.is_empty():
				return
			changes[slot(action, index)] = freed.pop_back()


static func valid(changes: Dictionary) -> bool:
	var seen := {}
	var count := 0
	for action in LEFT + RIGHT:
		var keys := defaults(action)
		for i in keys.size():
			var id := slot(action, i)
			var key := code(keys[i])
			if changes.has(id):
				var value = changes[id]
				if not (value is int or (value is float and is_finite(value) and floorf(value) == value)):
					return false
				if not assignable(int(value)):
					return false
				key = int(value) as Key
				count += 1
			if seen.has(key):
				return false
			seen[key] = true
	return count == changes.size()


static func apply(changes: Dictionary) -> void:
	# Les réglages ne contiennent que les écarts aux valeurs du projet.
	# Conserver les axes et boutons de manette, ainsi que les positions physiques AZERTY / QWERTY.
	for action in LEFT + RIGHT:
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var keys := defaults(action)
		for i in keys.size():
			var id := slot(action, i)
			var binding: InputEventKey = keys[i]
			if changes.has(id):
				binding = InputEventKey.new()
				binding.keycode = int(changes[id]) as Key
			InputMap.action_add_event(action, binding)
