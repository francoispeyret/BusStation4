extends SceneTree
## File de pouvoirs en solo. Les commandes standard restent disponibles sans talent.

const Run := preload("res://arcade/run.gd")
const Shortcuts := preload("res://ui/spell_shortcuts.gd")
const Stack := preload("res://view/spell_stack.gd")

var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	return key


func _test() -> void:
	var run := Run.new()
	var bar := Shortcuts.new()
	var stack := Stack.new()
	root.add_child(stack)
	var model: Dictionary = preload("res://view/arcade_meshes.res").get_meta("fleet")[0]

	run.start(23)
	run.store_spell("balloon")
	_check(not bar.handle_input(_key(KEY_1), run), "Pas d’accès direct sans talent")
	run.start(23, false, 0.0, 0.0, {"direct": 1})
	run.store_spell("balloon")
	_check(run.spell_queue.size() == 1 and not run.store_spell("alien"),
		"L’accès direct seul conserve la place de départ")
	run.start(23, false, 0.0, 0.0, {"swap": 1, "direct": 1, "capacity": 2})
	for spell in ["snowflake", "alien", "balloon"]:
		run.store_spell(spell)
	stack.render_run(run, true, model)
	await process_frame
	_check(run.spell_queue.size() == 3,
		"Trois commandes et la permutation")
	for i in Run.MAX_SPELL_CAPACITY:
		_check(stack._bases[i].is_visible_in_tree() and stack._icons[i].mesh == Stack.Models.spell_icon(run.spell_queue[i]),
			"Chaque emplacement suit la file de pouvoirs.")

	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	_check(not bar.handle_input(touch, run) and run.spell_queue.front() == "snowflake", "Aucune commande tactile")
	_check(bar.handle_input(_key(KEY_TAB), run) and run.spell_queue.front() == "alien", "Tab décale la file")
	stack.render_run(run, true, model)
	_check(stack._icons[0].mesh == Stack.Models.spell_icon("alien"), "La permutation place l’OVNI sur le socle avant.")
	var mouse := InputEventMouseButton.new()
	mouse.position = touch.position
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	_check(not bar.handle_input(mouse, run) and run.spell_queue.front() == "alien", "Un clic émulé ne répète pas la permutation")
	var key := _key(KEY_TAB)
	_check(bar.handle_input(key, run) and run.spell_queue.front() == "balloon", "Tab décale la file")
	key.echo = true
	_check(not bar.handle_input(key, run), "Une touche maintenue ne répète pas l’action")
	var azerty := _key(KEY_AMPERSAND)
	azerty.physical_keycode = KEY_1
	_check(Shortcuts.command(azerty, run) == "direct1", "Chiffre physique sur AZERTY")
	_check(Shortcuts.command(_key(KEY_KP_2), run, 1) == "direct2"
		and Shortcuts.command(_key(KEY_8), run, 0).is_empty(), "Pavé numérique et séparation des joueurs")
	Shortcuts.Keyboard.apply({"direct_2:0": KEY_F})
	_check(Shortcuts.command(_key(KEY_F), run) == "direct2" and Shortcuts.command(_key(KEY_2), run).is_empty(),
		"Le raccourci personnalisé remplace le chiffre")
	Shortcuts.Keyboard.apply({})
	var conflict := _key(KEY_2)
	InputMap.action_add_event("brake", conflict)
	_check(not bar.handle_input(conflict, run), "Le raccourci de freinage personnalisé reste prioritaire")
	InputMap.action_erase_event("brake", conflict)
	_check(not bar.handle_input(_key(KEY_4), run), "Pas de quatrième emplacement")
	_check(bar.handle_input(_key(KEY_3), run) and run.alien_transport_active(), "La touche 3 déclenche le dernier pouvoir")

	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 1})
	run.store_spell("balloon")
	run.store_spell("snowflake")
	await process_frame
	_check(not bar.handle_input(_key(KEY_TAB), run), "Pas de permutation sans achat")
	_check(bar.handle_input(_key(KEY_2), run) and not run.snowplow.is_empty() \
			and run.spell_queue.back() == "balloon", "La deuxième touche vise le bon pouvoir")
	run.start(23, false, 0.0, 0.0, {"swap": 1, "capacity": 1})
	run.store_spell("balloon")
	run.store_spell("snowflake")
	var gamepad := InputEventJoypadButton.new()
	gamepad.button_index = JOY_BUTTON_Y
	gamepad.pressed = true
	_check(bar.handle_input(gamepad, run) and run.spell_queue.front() == "snowflake",
		"Y ou triangle fait tourner la file")
	_check(not bar.handle_input(_key(KEY_2), run), "La permutation seule ne permet pas l’accès direct")
	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 1})
	run.store_spell("balloon")
	_check(not run.store_spell("surfer_ball") and not run.store_spell("ultra_rabbit")
		and not bar.handle_input(_key(KEY_2), run), "Aucun accès au ballon de plage ou à un ULTRA verrouillé")
	var powers := Run.PowerUnlocks.new()
	for boss: String in Run.Career.BOSSES:
		powers.defeat(boss)
	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 1}, {}, powers.earned(100))
	_check(run.spell_queue == ["ultra_ram"] and run.store_spell("ultra_rabbit"),
		"Au rejeu, le lapin peut rejoindre Moutmout sur le toit.")
	stack.render_run(run, true, model)
	await process_frame
	_check(Shortcuts.TITLES.ultra_rabbit == "ULTRA lapin" and stack._icons[1].mesh == Stack.Models.spell_icon("ultra_rabbit")
		and stack._icons[1].mesh != stack._icons[0].mesh, "Les deux ULTRA ont des silhouettes distinctes.")
	_check(bar.handle_input(_key(KEY_2), run) and run.spell_queue == ["ultra_ram"] and run.can_rabbit_jump(),
		"L’accès direct lance le lapin et conserve Moutmout.")
	_test_power_icons(run, stack, bar, model)
	stack.free()
	if not failed:
		print("File des pouvoirs vérifiée avec trois socles, permutation, touches directes, manette et sans commandes tactiles.")
	quit(1 if failed else 0)


func _test_power_icons(run: Run, stack: Stack, bar: Shortcuts, model: Dictionary) -> void:
	var icons: Array[Mesh] = []
	var unlocked := run.powers.inherited.duplicate()
	for kind: String in Run.SPELLS:
		run.start(23, false, 0.0, 0.0, {"direct": 1}, {}, unlocked)
		run.spells.clear() # Libérer la place du cadeau de départ.
		_check(run.store_spell(kind), "Mise en réserve de " + kind)
		stack.render_run(run, true, model)
		var icon := stack._icons[0].mesh
		_check(icon != null and icon not in icons and icon.get_aabb().has_volume()
			and icon == Stack.Models.spell_icon(kind) and kind in Stack.Models.PICKUP_COLORS,
			"Le pouvoir %s a une icône distincte et un anneau coloré." % kind)
		_check(kind in Shortcuts.TITLES and not Shortcuts.TITLES[kind].is_empty(),
			"Le raccourci de %s affiche son libellé français." % kind)
		icons.append(icon)

	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 1})
	run.store_spell("bike")
	run.store_spell("double_jump")
	_check(bar.handle_input(_key(KEY_2), run) and run.can_double_jump()
		and bar.handle_input(_key(KEY_2), run) and run.can_double_jump() and run.attack_spell != null
		and run.attack_spell.kind == "bike" and run.spell_queue == ["jump"],
		"La touche 2 lance le vélo en vol tout en conservant la seconde impulsion.")
	_check(bar.handle_input(_key(KEY_1), run) and not run.can_double_jump(),
		"Le raccourci direct permet de ressauter une fois en vol.")

	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 2})
	for kind in ["bike", "rocket", "magnet"]:
		run.store_spell(kind)
	stack.render_run(run, false, model)
	var first := stack._bases[0].position
	var last := stack._bases[2].position
	_check(run.release_spell(1), "Lancement direct de la fusée entre le vélo et l’aimant.")
	stack.render_run(run, false, model)
	_check(stack._bases[0].position.is_equal_approx(first) and stack._bases[1].position.is_equal_approx(last),
		"Seul l’aimant avance après le lancement de la fusée en milieu de file.")
