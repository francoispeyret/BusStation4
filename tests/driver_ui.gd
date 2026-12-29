extends SceneTree

const Controls = preload("res://ui/driver_controls.tscn")
const CoopControls = preload("res://ui/coop_driver_input.gd")
const Notices = preload("res://ui/event_notices.gd")
const Lives = preload("res://ui/lives.gd")
var _failed := false

func _initialize() -> void:
	_test.call_deferred()

func _check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		_failed = true

func _mouse(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = pos
	root.push_input(e, true)

func _move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = pos
	root.push_input(e, true)

func _touch(id: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = down
	root.push_input(e, true)

func _drag(id: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = pos
	root.push_input(e, true)

func _key(code: Key, down: bool, physical := KEY_NONE, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = physical
	event.pressed = down
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _test_lives() -> void:
	var lives := Lives.new()
	root.add_child(lives)
	for animate: bool in [true, false]:
		for sample: Array in [[2.75, "2 cœurs et trois quarts"], [2.50, "2 cœurs et demi"],
				[2.25, "2 cœurs et un quart"], [0.25, "un quart de cœur"], [1.25, "1 cœur et un quart"], [3.0, "3 cœurs"]]:
			lives.update_lives(sample[0], 0.0, animate)
			_check(lives.accessibility_name == "Vie du bus, %s sur 3" % sample[1] and lives.tooltip_text == lives.accessibility_name,
				"Le HUD communique immédiatement %s" % sample[1])
	lives.free()

func _test_spell_input(controls: Control) -> void:
	var driver := CoopControls.new()
	driver.keyboard_player = -2
	driver.gamepad = 1
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	driver.observe(event, true)
	_check(not driver.consume_spell_request(), "Le bouton d’action d’une autre manette ne déclenche aucun pouvoir.")
	event.device = 1
	driver.observe(event, true)
	_check(driver.consume_spell_request() and not driver.consume_spell_request(),
		"Le bouton d’action primaire produit une seule demande pour sa manette.")
	driver.observe(event, false)
	_check(not driver.consume_spell_request(), "Aucun pouvoir n’est mis en attente pendant la pause.")

	for press in CoopControls.SpellPresses.LIMIT + 1:
		controls.request_spell()
		event.pressed = false
		driver.observe(event, true)
		event.pressed = true
		driver.observe(event, true)
	for step in CoopControls.SpellPresses.LIMIT:
		_check(controls.consume_spell_request() and driver.consume_spell_request(),
			"Chaque appui rapide est conservé jusqu’à son pas en solo et en coop.")
	_check(not controls.consume_spell_request() and not driver.consume_spell_request(),
		"Une rafale ne peut pas laisser une file de commandes illimitée.")
	controls.request_spell()
	driver.observe(event, true)
	controls.set_driving(false)
	driver.reset()
	controls.set_driving(true)
	_check(not controls.consume_spell_request() and not driver.consume_spell_request(),
		"La pause efface les demandes de pouvoir en attente.")

func _test_dodge_input(controls: Control) -> void:
	var left := CoopControls.new()
	left.keyboard_player = 0
	var right := CoopControls.new()
	right.keyboard_player = 1
	for layout in [[KEY_A, KEY_Q], [KEY_Q, KEY_A]]:
		var event := InputEventKey.new()
		event.keycode = layout[0]
		event.physical_keycode = KEY_Q
		event.pressed = true
		left.observe(event, true)
		right.observe(event, true)
		_check(left.consume_dodge_request() == -1 and right.consume_dodge_request() == 0
			and left.sample(true).x == 0.0, "Sur un clavier partagé, seul J1 esquive avec A ou Q.")
		left.reset()
		right.reset()
		_key(layout[0], true, KEY_Q)
		_check(controls.steering() == 0.0 and controls.consume_dodge_request() == -1,
			"A sur AZERTY et Q sur QWERTY esquivent sans braquer.")
		_key(layout[0], true, KEY_Q, true)
		_check(controls.consume_dodge_request() == 0, "Une touche maintenue ne répète pas l’esquive.")
		_key(layout[0], false, KEY_Q)
		_key(layout[1], true, KEY_A)
		_check(controls.steering() == -1.0 and controls.consume_dodge_request() == 0,
			"Le braquage gauche reste indépendant de l’esquive.")
		_key(layout[1], false, KEY_A)
	_key(KEY_E, true, KEY_E)
	_key(KEY_E, false, KEY_E)
	_check(controls.consume_dodge_request() == 1 and controls.consume_dodge_request() == 0,
		"Une frappe brève de E donne exactement une esquive à droite.")
	_key(KEY_E, true, KEY_E)
	controls.set_driving(false)
	_key(KEY_E, false, KEY_E)
	controls.set_driving(true)
	_check(controls.consume_dodge_request() == 0, "La pause vide l’esquive en attente.")

func _test_right_keyboard(controls: Control) -> void:
	for key: Key in [KEY_LEFT, KEY_KP_4, KEY_RIGHT, KEY_KP_6]:
		_key(key, true)
		var direction := -1.0 if key in [KEY_LEFT, KEY_KP_4] else 1.0
		_check(controls.steering() == direction and controls.depth_input() == 0.0,
			"%s commande le braquage seul." % OS.get_keycode_string(key))
		_key(key, false)
		_check(controls.steering() == 0.0, "Relâcher la touche arrête le braquage.")
	for key: Key in [KEY_J, KEY_KP_7, KEY_L, KEY_KP_9]:
		_key(key, true)
		var direction := -1 if key in [KEY_J, KEY_KP_7] else 1
		_check(controls.steering() == 0.0 and controls.depth_input() == 0.0
			and controls.consume_dodge_request() == direction and controls.consume_dodge_request() == 0,
			"%s déclenche une seule esquive sans braquer." % OS.get_keycode_string(key))
		_key(key, false)

func _test() -> void:
	_test_lives()
	var controls = Controls.instantiate()
	var notices := Notices.new()
	root.add_child(controls)
	root.add_child(notices)
	await process_frame
	controls.set_driving(true)
	_test_spell_input(controls)
	_test_dodge_input(controls)
	_test_right_keyboard(controls)
	_key(KEY_LEFT, true)
	_key(KEY_KP_4, true)
	_key(KEY_LEFT, false)
	_check(controls.steering() == -1, "Le pavé reste actif après relâchement de la flèche en solo.")
	_key(KEY_KP_4, false)
	for layout in [[KEY_Z, KEY_W], [KEY_W, KEY_Z]]:
		_key(layout[0], true, KEY_W)
		_check(controls.depth_input() == 1.0, "La touche au-dessus de S accélère sur AZERTY et QWERTY.")
		_key(layout[0], false, KEY_W)
		_key(layout[1], true, KEY_Z)
		_check(controls.depth_input() == 0.0, "La seconde lettre ne déclenche pas l’accélération de J1.")
		_key(layout[1], false, KEY_Z)
	for key: Key in [KEY_UP, KEY_KP_8, KEY_S, KEY_DOWN, KEY_KP_5]:
		_key(key, true)
		var direction := 1.0 if key in [KEY_UP, KEY_KP_8] else -1.0
		_check(controls.depth_input() == direction and not controls.braking(),
			"%s commande le placement en profondeur" % OS.get_keycode_string(key))
		_check(controls.consume_stop_request() == (direction < 0.0),
			"Seul le ralentissement demande un arrêt.")
		_key(key, false)
		_check(controls.depth_input() == 0, "Relâcher la commande de profondeur")
	_key(KEY_UP, true)
	_key(KEY_S, true)
	_check(controls.depth_input() == 0, "Les commandes de profondeur opposées se compensent")
	_key(KEY_S, false)
	controls.set_driving(false)
	_check(controls.depth_input() == 0, "La pause suspend le placement")
	_key(KEY_UP, false)
	controls.set_driving(true)
	var origin := root.get_visible_rect().size * 0.5
	_mouse(origin, true)
	_move(origin + Vector2(63, -63))
	var span := clampf(controls.size.x * 0.16, 48, 120)
	_check(is_equal_approx(controls.steering(), minf(60 / span, 1)), "Direction analogique avec zone morte de 3 px")
	_check(controls.depth_input() == controls.steering(), "Le glissement diagonal commande les deux axes")
	Input.action_press("drive_left")
	_check(is_equal_approx(controls.steering(), -1 + minf(60 / span, 1)), "Combinaison glisser et clavier")
	Input.action_release("drive_left")
	_mouse(origin, false)
	_check(controls.steering() == 0 and controls.depth_input() == 0, "Relâchement de la souris")
	_touch(1, origin, true)
	_drag(1, origin + Vector2(0, 63))
	_check(is_equal_approx(controls.depth_input(), -minf(60 / span, 1)) and not controls.has_node("Buttons"),
		"Un glissement reste possible sans faire apparaître de boutons tactiles")
	controls.set_driving(false)
	controls.set_driving(true)
	_check(controls.steering() == 0 and controls.depth_input() == 0 and not controls.braking(),
		"Une pause libère toutes les captures")
	var overlay := Button.new()
	overlay.position = origin - Vector2(40, 40)
	overlay.size = Vector2(80, 80)
	root.add_child(overlay)
	_mouse(origin, true)
	_move(origin + Vector2(80, 0))
	_check(controls.steering() == 0, "Un bouton du HUD garde le clic")
	_mouse(origin, false)

	notices.push_notice("Grand saut")
	notices.push_notice("360° !", "spin")
	var notice_origin := notices.position
	notices.advance(0.4)
	_check(notices.text == "Grand saut" and notices.visible, "Premier message conservé")
	_check(notices.position == notice_origin and notices.scale == Vector2.ONE and notices.rotation == 0,
		"La notification reste alignée pendant sa lecture")
	notices.advance(0.72)
	_check(notices.text == "360° !" and notices.get_theme_color("font_color") == Color("#e0c3ff"), "Relais du second message après 1,12 s")
	notices.reduced_motion = true
	notices.advance(0.4)
	_check(notices.scale == Vector2.ONE and notices.rotation == 0 and notices.modulate.a > 0.99, "Animation réduite par fondu")
	notices.advance(1.0)
	_check(not notices.visible and notices.text.is_empty(), "Fin de la file")
	notices.reduced_motion = false
	notices.push_notice("Ticket · +126 pts")
	notices.push_notice("Saut · +110 pts")
	for i in 2:
		notices.advance(0.07)
		_check(notices.scale.y > 1.14 and notices.pivot_offset == notices.size * 0.5,
			"Chaque annonce de score rebondit dès son apparition, y compris dans la file")
		notices.advance(0.2)
		_check(notices.scale == Vector2.ONE, "Le rebond se termine avant la lecture")
		notices.advance(0.85)
	notices.reduced_motion = true
	notices.push_notice("Ticket · +126 pts")
	notices.advance(0.07)
	_check(notices.scale == Vector2.ONE, "Le mode réduit supprime le rebond de score")
	notices.reset_notices()
	var long_notice := "Fusée · Cœurs protégés sur 400 m puis 2 s"
	notices.push_notice(long_notice, "rocket")
	notices.push_notice("Turbo", "boost")
	notices.advance(1.2)
	_check(notices.text == long_notice, "Le temps de lecture tient compte de la longueur du message")
	notices.advance(2.3)
	_check(not notices.visible, "Une avance prolongée dépile tous les messages écoulés")
	notices.push_notice("Barrière")
	notices.push_notice("Barrage mortel", "blockade_balloon")
	_check(notices.text == "Barrage mortel", "Le barrage est annoncé sans attendre la file")
	notices.advance(1.13)
	_check(notices.text == "Barrière", "Les autres messages reprennent après le barrage")
	notices.reset_notices()
	_check(not notices.visible, "Un redémarrage efface les notifications")
	if not _failed:
		print("Commandes, capture du HUD, quarts de cœur et file de notifications vérifiés.")
	quit(1 if _failed else 0)
