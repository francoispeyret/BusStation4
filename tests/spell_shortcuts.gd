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
	root.add_child(bar)
	root.add_child(stack)
	var model: Dictionary = preload("res://view/arcade_meshes.res").get_meta("fleet")[0]

	run.start(23)
	run.store_spell("balloon")
	bar.refresh(run)
	_check(not bar.visible and not bar.handle_input(_key(KEY_1), run), "Pas d’accès direct sans talent")
	run.start(23, false, 0.0, 0.0, {"direct": 1})
	run.store_spell("balloon")
	bar.refresh(run)
	_check(bar._slots[0].visible and not bar._slots[1].visible and not run.store_spell("alien"),
		"L’accès direct seul conserve la place de départ")
	run.start(23, false, 0.0, 0.0, {"swap": 1, "direct": 1, "capacity": 2})
	for spell in ["snowflake", "alien", "balloon"]:
		run.store_spell(spell)
	stack.render_run(run, true, model)
	bar.refresh(run)
	await process_frame
	_check(bar._slots.size() == 3 and bar._slots.back().is_visible_in_tree() and bar._swap.visible,
		"Trois commandes et la permutation")
	for i in Run.MAX_SPELL_CAPACITY:
		_check(stack._bases[i].is_visible_in_tree() and stack._icons[i].mesh == Stack.Models.spell_icon(run.spell_queue[i]),
			"Chaque emplacement suit la file de pouvoirs.")

	var touch := InputEventScreenTouch.new()
	touch.position = bar._swap.get_global_rect().get_center()
	touch.pressed = true
	_check(bar.handle_input(touch, run) and run.spell_queue.front() == "alien", "La permutation tactile décale la file")
	stack.render_run(run, true, model)
	_check(stack._icons[0].mesh == Stack.Models.spell_icon("alien"), "La permutation place l’OVNI sur le socle avant.")
	var mouse := InputEventMouseButton.new()
	mouse.position = touch.position
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	_check(bar.handle_input(mouse, run) and run.spell_queue.front() == "alien", "Un clic émulé ne répète pas la permutation")
	var key := _key(KEY_TAB)
	_check(bar.handle_input(key, run) and run.spell_queue.front() == "balloon", "Tab décale la file")
	key.echo = true
	_check(not bar.handle_input(key, run), "Une touche maintenue ne répète pas l’action")
	var conflict := _key(KEY_2)
	InputMap.action_add_event("brake", conflict)
	_check(not bar.handle_input(conflict, run), "Le raccourci de freinage personnalisé reste prioritaire")
	InputMap.action_erase_event("brake", conflict)
	_check(not bar.handle_input(_key(KEY_4), run), "Pas de quatrième emplacement")
	_check(bar.handle_input(_key(KEY_3), run) and run.active_spell == "alien", "La touche 3 déclenche le dernier pouvoir")

	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 1})
	run.store_spell("balloon")
	run.store_spell("snowflake")
	bar.refresh(run)
	await process_frame
	_check(not bar._swap.visible and not bar.handle_input(_key(KEY_TAB), run), "Pas de permutation sans achat")
	mouse.device = 0
	mouse.position = bar._slots[1].get_global_rect().get_center()
	root.push_input(mouse, true)
	mouse.pressed = false
	root.push_input(mouse, true)
	_check(run.active_spell == "snowflake" and run.spell_queue.back() == "balloon", "Le clic vise le bon pouvoir")
	run.start(23, false, 0.0, 0.0, {"swap": 1, "capacity": 1})
	run.store_spell("balloon")
	run.store_spell("snowflake")
	bar.refresh(run)
	var gamepad := InputEventJoypadButton.new()
	gamepad.button_index = JOY_BUTTON_Y
	gamepad.pressed = true
	_check(bar.handle_input(gamepad, run) and run.spell_queue.front() == "snowflake",
		"Y ou triangle fait tourner la file")
	_check(not bar.handle_input(_key(KEY_2), run), "La permutation seule ne permet pas l’accès direct")
	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 1})
	run.encounters.begin(Run.Surfer)
	run.encounters.finish_intro()
	run.continue_boss_dialogue()
	run.store_spell("balloon")
	run.store_spell(Run.Surfer.BALL)
	bar.refresh(run)
	stack.render_run(run, true, model)
	await process_frame
	_check(bar._slots[1].text == "Ballon de plage" and bar.get_global_rect().end.x <= bar.get_parent_area_size().x - 24.0
		and stack._icons[1].mesh == Stack.Models.SurferBall.projectile()
		and stack._icons[1].mesh != stack._icons[0].mesh, "Le ballon de plage se distingue du ballon de vol.")
	_check(bar.handle_input(_key(KEY_2), run) and run.active_spell == Run.Surfer.BALL
		and run.spell_queue.back() == "balloon" and run.boss.projectiles.size() == 1,
		"L’accès direct renvoie le ballon de plage et conserve le ballon de vol.")
	_test_power_icons(run, stack, bar, model)
	bar.refresh(null)
	_check(not bar.visible, "La barre disparaît en quittant la conduite solo")
	bar.free()
	stack.free()
	if not failed:
		print("File des pouvoirs vérifiée avec trois socles, permutation, touches directes, manette et tactile.")
	quit(1 if failed else 0)


func _test_power_icons(run: Run, stack: Stack, bar: Shortcuts, model: Dictionary) -> void:
	var icons: Array[Mesh] = []
	for kind: String in Run.SPELLS:
		run.start(23, false, 0.0, 0.0, {"direct": 1})
		run.store_spell(kind)
		bar.refresh(run)
		stack.render_run(run, true, model)
		var icon := stack._icons[0].mesh
		_check(icon != null and icon not in icons and icon.get_aabb().has_volume()
			and icon == Stack.Models.spell_icon(kind) and kind in Stack.Models.PICKUP_COLORS,
			"Le pouvoir %s a une icône distincte et un anneau coloré." % kind)
		_check(kind in Shortcuts.TITLES and bar._slots[0].text == Shortcuts.TITLES[kind],
			"Le raccourci de %s affiche son libellé français." % kind)
		icons.append(icon)

	run.start(23, false, 0.0, 0.0, {"direct": 1, "capacity": 1})
	run.store_spell("bike")
	run.store_spell("double_jump")
	bar.refresh(run)
	_check(bar.handle_input(_key(KEY_2), run) and run.can_double_jump()
		and not bar._slots[0].disabled and bar._slots[1].disabled,
		"Après la première impulsion, seul le saut en tête de file reste accessible.")
	_check(bar.handle_input(_key(KEY_1), run) and not run.can_double_jump() and bar._slots[0].disabled,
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
