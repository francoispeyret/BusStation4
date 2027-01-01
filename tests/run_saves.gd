extends SceneTree
## Victoire, checkpoint automatique, redémarrage du jeu et reprise directe.
const Store := preload("res://ui/run_store.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Run := preload("res://arcade/run.gd")
const Session := preload("res://arcade/coop_session.gd")
const FRAME := 1.0 / 60.0

var failed := false
var game
var temp := DirAccess.create_temp("bs4-save-menu-")
var graphical := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)


func _garage() -> void:
	game = load("res://arcade.tscn").instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame


func _capture(label: String) -> void:
	await process_frame
	if graphical and OS.get_cmdline_user_args().size() == 1:
		await RenderingServer.frame_post_draw
		var path := OS.get_cmdline_user_args()[0].path_join(label + ".png")
		_check(root.get_texture().get_image().save_png(path) == OK, "Écriture de " + label)


func _tap(button: JoyButton, device := 0) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _snapshot() -> PackedByteArray:
	return Snapshot.encode_coop(game.coop.session.race) if game.coop.active() else Snapshot.encode(game.run)


func _victory(driver: Run) -> void:
	# La capture a lieu au retour du volant, une fois que les deux bus de
	# la coop ont reçu la scène de victoire et repris la route.
	driver.encounters.finish_intro()
	game._physics_process(FRAME)
	if game.coop.active():
		game.coop.session.race.continue_boss_dialogue()
	else:
		driver.continue_boss_dialogue()
	driver.boss.health = 1
	driver.boss._take_hit(driver, 0.0)
	game._physics_process(FRAME)
	_check(driver.phase == "boss_outro", "La victoire précède le checkpoint")
	driver._phase_time = driver.boss.outro_seconds - FRAME * 0.5
	game._physics_process(FRAME)
	_check(driver.phase == "driving" and driver.boss == null and driver.cinematic_protection > 0.0,
		"Reprise de la conduite protégée")


func _test() -> void:
	var profile := preload("res://ui/cabinet_store.gd").new(temp.get_current_dir())
	profile.set_value("fullscreen", false)
	profile.set_value("sound", false)
	profile.set_value("reduced_motion", true)
	profile.set_value("coach", "lagon")
	profile.unlock_coach(profile.TAXI_REWARD_COACH)
	profile.acknowledge_coach_reveal(profile.TAXI_REWARD_COACH)
	var store := Store.new(temp.get_current_dir())
	await _garage()
	await _capture("accueil")
	_check(game.get_node("%LoadRun").disabled and game.get_node("%LoadCoopRun").disabled,
		"Aucune reprise avant le premier checkpoint")
	game.get_node("%Primary").pressed.emit()
	var run: Run = game.run
	run.store_spell("balloon")
	run.health = 1.75
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.10
	game._physics_process(FRAME)
	_check(run.boss != null and store.checkpoints().is_empty(), "Aucune capture à l’arrivée au tour 10")
	if run.boss == null:
		quit(1)
		return
	_victory(run)
	var slots := store.checkpoints()
	_check(slots.size() == 1 and slots.has(Store.Mode.SOLO) and slots[Store.Mode.SOLO].lap == 10,
		"Checkpoint automatique à la sortie du taxi")
	var frozen := _snapshot()
	var saved_time := run.time
	_check(game.screen == game.Screen.DRIVING and not game.scores.resumed, "La capture ne suspend ni ne reclasse la course")
	game._pause()
	_check(not game.has_node("%SaveRun") and not game.has_node("%RunSaves"), "Ni sauvegarde manuelle ni liste")
	game._on_primary()
	game._physics_process(FRAME)
	_check(not game.scores.resumed and frozen != _snapshot(), "Continuer depuis la pause reste un départ direct")
	game.queue_free()
	await process_frame
	await _garage()
	var button: Button = game.get_node("%LoadRun")
	_check(not button.disabled and "10" in button.tooltip_text and game.get_node("%LoadCoopRun").disabled,
		"Le dossier identifie le checkpoint du tour 10 après redémarrage")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(button.has_focus(), "La manette cible le checkpoint")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(game.screen == game.Screen.PAUSED and game.scores.resumed and game._race_coach == "lagon"
		and game.get_node("Audio").motor.stream_paused and game.run.health == 1.75
		and game.run.course_seed == run.course_seed and game.run.time == saved_time
		and game.run.spell_queue == run.spell_queue, "Reprise du bus et de la course en pause")
	await _capture("reprise")
	game._on_primary()
	game._physics_process(FRAME)
	_check(game.run.time > 0 and game.run.event_happened.is_connected(game._on_event)
		and not game.get_node("Audio").motor.stream_paused, "Reprise de la conduite, du son et des événements")
	var before := FileAccess.get_file_as_bytes(temp.get_current_dir().path_join(Store.SLOTS[Store.Mode.SOLO]))
	game._home()
	game._start_level_test(Run.TAXI_BOSS_LAP - 1)
	_victory(game.run)
	_check(FileAccess.get_file_as_bytes(temp.get_current_dir().path_join(Store.SLOTS[Store.Mode.SOLO])) == before,
		"Une victoire en Level Test ne remplace jamais la carrière")
	game._home()
	game._on_primary()
	_check(not game.scores.resumed, "Un nouveau départ réinitialise la catégorie")
	for i in Run.MICHU_INFRACTIONS:
		game.run.encounters.record_infraction()
	game.run.road_z = Run.Road.z_for_lap(2) - 0.05
	game._physics_process(FRAME)
	_check(game.run.boss is Run.Michu, "Michu arrive hors des tours multiples de dix")
	if game.run.boss is Run.Michu:
		_victory(game.run)
		_check(store.checkpoints()[Store.Mode.SOLO].lap == 2, "Michu donne son propre checkpoint")
	game._home()
	game._on_primary()
	for marker in [79, 80]:
		game.run.road_z = Run.Road.z_for_lap(marker) - 0.05
		game.run.speed = 70.0
		game._physics_process(FRAME)
		_check(store.checkpoints()[Store.Mode.SOLO].lap == (2 if marker == 79 else 80),
			"Après Gwen le prochain checkpoint est au tour 80")
	game._home()
	button.pressed.emit()
	_check(game.screen == game.Screen.PAUSED and game.run.lap == 80, "Le checkpoint du tour 80 est jouable")
	game.queue_free()
	await process_frame
	await _test_coop(Session.KEYBOARD)
	await _test_coop(Session.GAMEPADS)
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Checkpoints après victoire et reprise directe en solo, au clavier partagé et à deux manettes vérifiés.")
	quit(1 if failed else 0)


func _test_coop(mode: String) -> void:
	await _garage()
	game._open_coop()
	game.coop.select_mode(mode)
	var session: Session = game.coop.session
	session.cinematic = false
	if mode == Session.GAMEPADS:
		game.coop.pads.assign([8, 9])
		game.coop.update_pads()
		_tap(JOY_BUTTON_LEFT_SHOULDER, 9)
		_tap(JOY_BUTTON_RIGHT_SHOULDER, 7)
	else:
		session.set_guidance(1, true)
	for i in 2:
		session.confirm_coach(i)
		session.set_ready(i, true)
	var first := session.race.players[0]
	var second := session.race.players[1]
	_check(not first.guidance_enabled and second.guidance_enabled, "Seul J2 part avec le guidage " + mode)
	first.store_spell("balloon")
	second.health = 1.75
	second.scoring.reward("ticket", 123)
	game._physics_process(FRAME)
	first.encounters.begin(Run.BOSS_SCHEDULE[Run.TAXI_BOSS_LAP])
	_victory(first)
	var frozen := _snapshot()
	var slots := Store.new(temp.get_current_dir()).checkpoints()
	_check(slots.size() == 2 and not session.paused, "Les deux modes conservent leur checkpoint " + mode)
	for lan in [Session.HOST, Session.JOIN]:
		session.mode = lan
		_check(not session.can_save(), "Pas de checkpoint pour le mode " + lan)
	session.mode = mode
	game.queue_free()
	await process_frame

	await _garage()
	game.get_node("%LoadCoopRun").pressed.emit()
	if not game.coop.active():
		_check(false, "Impossible de charger la coop " + mode)
		game.queue_free()
		await process_frame
		return
	session = game.coop.session
	_check(not session.players[0].guidance and session.players[1].guidance,
		"Le salon récupère le guidage de chaque bus après chargement " + mode)
	game._physics_process(FRAME)
	var road: Node = game.get_node("Road")
	var driver := session.race.camera_run()
	_check(game.screen == game.Screen.PAUSED and session.paused and session.mode == mode and _snapshot() == frozen
		and game.get_node("Audio").motor.stream_paused and game.scores.resumed,
		"La coop chargée reste figée avec le son et les notifications " + mode)
	_check(game.coop.camera_run == driver and road._stage.coach_id == session.players[driver.player_index].coach
		and road._partner_stage.coach_id == session.players[1 - driver.player_index].coach,
		"Caméra et modèles des deux bus après relance " + mode)
	if mode == Session.GAMEPADS:
		game.coop.pads.assign([2, -1])
		game.coop.update_pads()
		game._on_primary()
		_check(session.paused and game.get_node("%Primary").disabled and game.get_node("%Home").visible,
			"Retour au garage possible en attendant la seconde manette")
		game.coop.pads.assign([2, 4])
		game.coop.update_pads()
		_check(game.coop.drivers[0].gamepad == 2 and game.coop.drivers[1].gamepad == 4 and not game.get_node("%Home").visible,
			"Les périphériques actuels remplacent ceux de la sauvegarde")
	else:
		_check(game.coop.drivers[0].keyboard_player == 0 and game.coop.drivers[1].keyboard_player == 1,
			"Les commandes du clavier restent séparées")
	game._on_primary()
	_check(not session.paused and game.get_node("%CoopHUD").is_visible_in_tree()
		and not game.get_node("Audio").motor.stream_paused, "Reprise du HUD et du son " + mode)
	var before := driver.time
	game._physics_process(FRAME)
	_check(driver.time > before and session.race.players.all(func(p): return p.radar_speeding.is_connected(game._on_radar_speeding)),
		"La course et les événements des deux joueurs reprennent " + mode)
	game._pause()
	game._request_finish()
	for i in 300:
		game._physics_process(FRAME)
		if session.finished:
			break
	_check(session.finished and game.scores.pending_players == [0, 1],
		"Les deux résultats peuvent être signés après reprise " + mode)
	game._on_primary()
	_check(session.race == null and game.coop.menu.visible, "Retour au choix des bus après reprise " + mode)
	_check(game.coop.menu.find_child("GuidageJ2", true, false).button_pressed,
		"L’antenne de J2 reste allumée lors de la resélection " + mode)
	game.queue_free()
	await process_frame
