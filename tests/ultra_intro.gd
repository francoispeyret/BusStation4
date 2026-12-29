extends SceneTree
## La scène garde le pouvoir sur le toit pendant toute la projection.

const Arcade := preload("res://arcade.tscn")
const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Session := preload("res://arcade/coop_session.gd")
const STEP := 1.0 / 60.0
var failed := false


func _initialize() -> void:
	_verify.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true


func _verify() -> void:
	var game := Arcade.instantiate()
	var temp := DirAccess.create_temp("bs4-intros-")
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var controls := game.get_node("%DriverControls")
	var options := game.get_node("%CabinetOptions")
	var sound := game.get_node("%Audio")
	var road := game.get_node("%Road")
	var state: Run = game.run
	game._race_coach = "alpin"
	game._start_solo()
	var args := OS.get_cmdline_user_args()
	var capture := not args.is_empty() and DisplayServer.get_name() != "headless"
	if capture:
		# Une autre fenêtre peut prendre le focus pendant le rendu hors temps réel.
		# La perte de focus est déclenchée explicitement au contrôle suivant.
		root.focus_exited.disconnect(game._on_focus_lost)
		DirAccess.make_dir_recursive_absolute(args[0])
	for kind: String in Run.ULTRA_SPELLS:
		state.start(79, false, 0.0, 0.0, {"direct": 1, "capacity": 1})
		var direct := kind == "ultra_eagle"
		if direct:
			state.store_spell("bike")
		state.store_spell(kind)
		game._enter_drive()
		var before := Snapshot.encode(state)
		if direct:
			var key := InputEventKey.new()
			key.keycode = KEY_2
			key.pressed = true
			game._input(key)
		else:
			controls.request_spell()
			game._physics_process(STEP)
		_check(game._ultra != null and sound.motor.stream_paused and not controls._driving,
			"Suspension du moteur et des commandes · " + kind)
		for frame in 239:
			game._physics_process(STEP)
			if capture and frame == 128:
				await process_frame
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_png(args[0].path_join(kind + ".png"))
		_check(game._ultra != null and Snapshot.encode(state) == before,
			"Horloge, score, position, file et effets intacts · " + kind)
		game._physics_process(STEP)
		_check(game._ultra == null and state.spell_completed == 1 and state.time == 0.0
			and not sound.motor.stream_paused and controls._driving and root.get_camera_3d() == road._stage.camera,
			"Retour au volant et lancement unique après quatre secondes · " + kind)
		if direct:
			_check(state.spell_queue == ["bike"] and state.attack_spell.kind == kind, "Raccourci direct sur le deuxième socle")
		else:
			_check(state.epics.has(kind) and state.epics[kind].age == 0.0, "Durée du sort préservée · " + kind)
		game._physics_process(STEP)
		_check(state.time > 0.0, "Reprise du pas de conduite")
		await process_frame
	state.start(79)
	state.store_spell("ultra_turtle")
	state.store_spell("bike")
	controls.request_spell()
	controls.request_spell()
	game._physics_process(STEP)
	game._physics_process(4.0)
	game._physics_process(STEP)
	_check(state.spell_completed == 2, "Un second appui déjà enregistré survit à la projection")
	state.start(79)
	state.store_spell("ultra_cat")
	state.shield_active = true
	_check(state.spells.pending_ultra(0, true).is_empty() and state.request_power(true)
		and not state.shield_active and state.spell_queue == ["ultra_cat"], "Le frein annule d’abord le bouclier")
	controls.request_spell()
	game._physics_process(STEP)
	if capture:
		root.focus_exited.connect(game._on_focus_lost)
	root.focus_exited.emit()
	_check(game._ultra == null and game.screen == game.Screen.PAUSED and state.spell_queue == ["ultra_cat"]
		and sound.motor.stream_paused, "Interrompre la projection conserve le pouvoir en pause")
	options._change("reduced_motion", true)
	game._on_primary()
	controls.request_spell()
	game._physics_process(STEP)
	_check(game._ultra == null and state.epics.has("ultra_cat"), "Lancement immédiat avec animations réduites")
	game._pause()
	game._home()
	await process_frame
	options._change("reduced_motion", false)
	game._open_coop()
	game.coop.select_mode(Session.KEYBOARD)
	var session: Session = game.coop.session
	session.talent_ranks = {"direct": 1}
	for i in 2:
		session.confirm_coach(i)
		session.set_ready(i, true)
	await process_frame
	var driver := session.race.players[1]
	driver.phase = "driving"
	driver.store_spell("ultra_rabbit")
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	key.pressed = true
	game._input(key)
	session.request_action("direct1", 1)
	await process_frame
	_check(game._ultra != null and driver.epics.is_empty(), "La commande directe de J2 lance la projection commune")
	game._physics_process(4.0)
	_check(game._ultra == null and "ultra_rabbit" in driver.epics, "Le lapin de J2 est invoqué à la reprise")
	_check(game.coop.drivers[1].sample(true).x < 0, "La direction maintenue par J2 est conservée")
	await process_frame
	var first := session.race.players[0]
	first.phase = "driving"
	first.store_spell("ultra_whale")
	driver.store_spell("ultra_cat")
	session.tick(STEP, [Vector4.ZERO, Vector4.ZERO], 3)
	await process_frame
	key.pressed = false
	game._input(key)
	game._physics_process(4.0)
	_check(game._ultra != null and game._ultra.modulate.a == 1.0 and game._ultra._image.modulate.a == 0.0
		and first.spell_completed == 0, "Le raccord entre deux géants ne dévoile pas le jeu")
	await process_frame
	game._physics_process(4.0)
	_check(game._ultra == null and "ultra_whale" in first.epics and "ultra_cat" in driver.epics
		and game.coop.drivers[1].sample(true).x == 0, "Reprise commune après relâchement pendant le plan")
	await process_frame
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Neuf introductions ULTRA, interruption, commandes directes, animations réduites et coop vérifiées.")
	quit(1 if failed else 0)
