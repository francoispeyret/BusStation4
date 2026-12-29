extends SceneTree
## Parcours pause → sauvegarde → nouveau garage → reprise. Avec une fenêtre,
## vérifie aussi la capture et accepte un dossier d'images après --.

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


func _save() -> void:
	var save: Button = game.get_node("%SaveRun")
	var frozen := _snapshot()
	_check(save.is_visible_in_tree() and not frozen.is_empty(), "La pause propose une course à sauvegarder")
	_check(not game.get_node("%LoadRun").is_visible_in_tree() and not game.get_node("%LoadCoopRun").is_visible_in_tree(),
		"Les disquettes de chargement restent réservées à l’accueil")
	save.pressed.emit()
	_check(game.screen == game.Screen.SAVING and not game.get_node("%DriverControls")._driving,
		"Mode de sauvegarde sans commandes de conduite")
	save.pressed.emit()
	_tap(JOY_BUTTON_START)
	_tap(JOY_BUTTON_B)
	game._on_primary()
	game._request_finish()
	game._physics_process(FRAME)
	_check(game.screen == game.Screen.SAVING, "La pause, la fin de course et le retour sont bloqués")
	for i in 12:
		await process_frame
		if game.screen != game.Screen.SAVING:
			break
	_check(game.screen == game.Screen.PAUSED and _snapshot() == frozen
		and root.gui_get_focus_owner() == save, "Retour à la pause sans altération de la simulation")


func _test() -> void:
	var file := FileAccess.open(temp.get_current_dir().path_join("cabinet.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"fullscreen": false, "sound": false, "coach": "lagon"}))
	file.close()
	await _garage()
	await _capture("accueil")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(root.gui_get_focus_owner() == game.get_node("%LoadRun"), "Disquette à droite du départ solo")
	_tap(JOY_BUTTON_A)
	await process_frame
	var empty: Label = game.get_node("%RunSaves/Notice")
	_check(empty.is_visible_in_tree() and "solo" in empty.text and game.get_node("%PanelTitle").text == "Sauvegardes solo",
		"La liste vide indique comment sauvegarder en solo")
	_tap(JOY_BUTTON_B)
	_check(game.get_node("%LoadRun").has_focus(), "Retour à la disquette solo")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(game.get_node("%LoadCoopRun").has_focus(), "La croix descend directement sur la disquette coop")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(empty.is_visible_in_tree() and "coop locale" in empty.text and game.get_node("%PanelTitle").text == "Sauvegardes coop",
		"La liste vide indique comment sauvegarder en coop")
	_tap(JOY_BUTTON_B)
	_check(game.get_node("%LoadCoopRun").has_focus(), "Retour à la disquette coop")
	game.get_node("%Primary").pressed.emit()
	var run: Run = game.run
	run.start(0xfedcba98)
	for i in 480:
		run.step(FRAME, sin(i * 0.04) * 0.08, false)
	run.store_spell("balloon")
	run.health = 1.75
	run.spawns.add_object(run.lane_x, 0.0, "ticket")
	game._physics_process(FRAME)
	run.jumps.grant_airstyle(6)
	game._pause()
	await _capture("pause")
	var frozen := Snapshot.encode(run)
	var notice: String = game.get_node("%Notice").text
	var combo: Dictionary = game.get_node("%Combo").snapshot()
	_check(not notice.is_empty(), "La notification doit être en cours")
	await _save()
	_check(not game.get_node("%Notice")._queue.back().kind.begins_with("airstyle_"),
		"Sauvegarder ne dévoile pas le pouvoir dans la partie en cours")
	var store := Store.new(temp.get_current_dir())
	var entries := store.list_runs()
	_check(entries.size() == 1, "Un seul fichier malgré la seconde demande")
	if graphical and not entries.is_empty():
		_check(entries[0].preview is Image and not entries[0].preview.is_empty(), "Vignette issue de la course")
	game.storage_dir = temp.get_current_dir().path_join("absent")
	await _save()
	_check("impossible" in game.get_node("%Summary").text, "Échec d’écriture affiché, reprise possible")
	game.queue_free()
	await process_frame

	await _garage()
	game.get_node("%Next").pressed.emit()
	game._start_level_test(Run.ALIEN_BOSS_LAP - 1)
	for i in ceili(game.run.boss.entrance_seconds / FRAME) + 1:
		game.run.step(FRAME, 0.0, false)
	game._physics_process(FRAME)
	game.get_node("%BossDialogue").advance(0.45)
	var speech: Dictionary = game.get_node("%BossDialogue").snapshot()
	_check(game.run.phase == "boss_dialogue" and speech.letters > 0, "Dialogue en cours")
	game._on_focus_lost()
	_check(game.get_node("Audio").boss_music_position() >= 0.0, "La musique du boss est suspendue")
	await _save()
	game.queue_free()
	await process_frame

	await _garage()
	game.get_node("%LoadCoopRun").pressed.emit()
	_check(game.get_node("%RunSaves/Notice").is_visible_in_tree() and game.get_node("%RunSaves").rows.get_child_count() == 0,
		"La liste coop reste vide malgré deux sauvegardes solo")
	game.get_node("%LoadRun").pressed.emit()
	await _capture("sauvegardes")
	var rows: VBoxContainer = game.get_node("%RunSaves").rows
	await _check_rows(rows)
	_check(rows.get_child_count() == 2, "Les deux courses sont disponibles après relance")
	if rows.get_child_count() == 2:
		var first: Button = rows.get_child(0)
		var second: Button = rows.get_child(1)
		_check(root.gui_get_focus_owner() == first and "Tour 30" in first.accessibility_name
			and "Combi Lagon" in second.accessibility_name and str(run.course_seed) in second.accessibility_name,
			"La sélection commence sur la plus récente, le bus et la graine figurent dans la liste")
		game._load_run("run-absent.bs4")
		_check(game.screen == game.Screen.HOME and game.get_node("%RunSaves/Notice").is_visible_in_tree(),
			"Une sauvegarde disparue laisse le garage et la liste accessibles")
		_tap(JOY_BUTTON_DPAD_DOWN)
		await process_frame
		# La ligne peut être libérée à la fin du pas physique, avant le prochain
		# rafraîchissement de l’indicateur de manette.
		await physics_frame
		_check(second.has_node("GamepadPrompt"), "La manette cible la seconde sauvegarde")
		_tap(JOY_BUTTON_A)
		await process_frame
		await process_frame
		_check(game.get_node("%Primary").has_node("GamepadPrompt"), "La manette cible Reprendre après chargement")
		_check(game.screen == game.Screen.PAUSED and Snapshot.encode(game.run) == frozen
			and game._race_coach == "lagon" and game.get_node("Road")._stage.coach_id == "lagon"
			and game.get_node("Audio").motor.stream_paused, "Reprise du bus et de la course exacte en pause")
		game.get_node("%Primary").pressed.emit()
		_check(game.get_node("%Notice").text == notice and game.get_node("%DriverControls")._driving
			and game.get_node("%Combo").snapshot() == combo and not game.get_node("Audio").motor.stream_paused,
			"Reprise du HUD, des commandes et du son")
		_check(game.get_node("%Notice")._queue.back().kind == "airstyle_" + run.airstyle_rarity,
			"Une annonce AIRSTYLE encore en attente est conservée à la reprise")
		game._physics_process(FRAME)
		_check(game.run.time > run.time and game.run.event_happened.is_connected(game._on_event)
			and game.run.radar_speeding.is_connected(game._on_radar_speeding), "La course reprend avec ses événements")
		game._pause()
		game._home()
		game.get_node("%LoadRun").pressed.emit()
		await process_frame
		await physics_frame
		_check(rows.get_child(0).has_node("GamepadPrompt"), "La manette cible la sauvegarde la plus récente")
		_tap(JOY_BUTTON_B)
		await process_frame
		await process_frame
		_check(game.get_node("%LoadRun").has_node("GamepadPrompt"), "Retour à la manette sans charger la course")
		_tap(JOY_BUTTON_A)
		rows.get_child(0).pressed.emit()
		_check(game.run.boss != null and game._level_test_laps == Run.ALIEN_BOSS_LAP - 1
			and game._is_test_run(game.run) and game.get_node("Audio").boss_music.stream_paused
			and game.get_node("Audio").boss_music_position() >= 0.0,
			"Le combat et le statut hors classement du Level Test sont préservés")
		game.get_node("%Primary").pressed.emit()
		_check(game.get_node("%BossDialogue").is_visible_in_tree()
			and game.get_node("%BossDialogue").snapshot() == speech, "Le dialogue reprend au même caractère")
	game.queue_free()
	await process_frame
	await _test_coop(Session.KEYBOARD)
	await _test_coop(Session.GAMEPADS)
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Sauvegarde, verrouillage, relance et reprise vérifiés en solo, au clavier partagé et à deux manettes.")
	quit(1 if failed else 0)


func _check_rows(rows: VBoxContainer) -> void:
	var initial := root.size
	for size in [Vector2i(660, 384), Vector2i(660, 720), initial]:
		root.size = size
		await process_frame
		for row: Button in rows.get_children():
			for label: Label in row.find_children("*", "Label", true, false):
				_check(row.get_global_rect().encloses(label.get_global_rect()), "Fiche lisible à %s" % size)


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
	var speech := {}
	if mode == Session.KEYBOARD:
		first.jumps.grant_airstyle(4)
		second.jumps.grant_airstyle(4)
		first.encounters.begin(Run.BOSS_SCHEDULE[Run.TAXI_BOSS_LAP])
		first.encounters.finish_intro()
		game._physics_process(FRAME)
		game.get_node("%BossDialogue").advance(0.45)
		speech = game.get_node("%BossDialogue").snapshot()
	else:
		for pilot in session.race.players:
			pilot.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
		first.health = 0.75
		first.damage.hit_traffic("bus", 1.0)
		game._physics_process(FRAME)
		_check(session.race.camera_run() == second, "J2 mène la course après le choc de J1")
	game._on_focus_lost()
	var frozen := _snapshot()
	var notice: String = game.get_node("%Notice").text
	await _capture("pause-" + mode)
	await _save()
	_check(session.paused and "sauvegardée" in game.get_node("%Summary").text, "Écriture en pause " + mode)
	for lan in [Session.HOST, Session.JOIN]:
		session.mode = lan
		game._show_coop_pause(true)
		game._save_run()
		_check(not game.get_node("%SaveRun").visible and game.screen == game.Screen.PAUSED,
			"Pas de sauvegarde pour le mode " + lan)
	game.queue_free()
	await process_frame

	await _garage()
	var solo: Button = game.get_node("%LoadRun")
	var coop: Button = game.get_node("%LoadCoopRun")
	var rows: VBoxContainer = game.get_node("%RunSaves").rows
	solo.pressed.emit()
	_check(solo.button_pressed and not coop.button_pressed and rows.get_child_count() == 2
		and rows.get_children().all(func(b): return "Coop" not in b.accessibility_name),
		"La disquette solo ne montre que les deux courses solo")
	var entries := Store.new(temp.get_current_dir()).list_runs()
	game._load_run(entries.front().id)
	_check(game.screen == game.Screen.HOME and game.get_node("%RunSaves/Notice").is_visible_in_tree(),
		"La liste solo refuse l’identifiant d’une sauvegarde coop")
	coop.pressed.emit()
	var expected := 1 if mode == Session.KEYBOARD else 2
	_check(coop.button_pressed and not solo.button_pressed and rows.get_child_count() == expected
		and rows.get_children().all(func(b): return "Coop" in b.accessibility_name)
		and not game.get_node("%RunSaves/Notice").is_visible_in_tree(),
		"La disquette coop ne montre que les parties à deux du profil")
	if rows.get_child_count() == 0:
		game.queue_free()
		await process_frame
		return
	await _check_rows(rows)
	await _capture("liste-" + mode)
	var row: Button = rows.get_child(0)
	_check(row.has_focus(), "La partie coop la plus récente est sélectionnée")
	game._load_run(entries.back().id)
	_check(game.screen == game.Screen.HOME and game.get_node("%RunSaves/Notice").is_visible_in_tree(),
		"La liste coop refuse l’identifiant d’une sauvegarde solo")
	var label := "Coop · Clavier" if mode == Session.KEYBOARD else "Coop · Manettes"
	_check(label in row.accessibility_name and "J1 · L’Alpin" in row.accessibility_name
		and "J2 · Combi Lagon" in row.accessibility_name, "Les deux bus figurent sur la fiche " + label)
	row.pressed.emit()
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
		and game.get_node("Audio").motor.stream_paused and game.get_node("%Notice").text == notice,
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
	var overlay := "%BossDialogue" if mode == Session.KEYBOARD else "%CoopHUD"
	_check(not session.paused and game.get_node(overlay).is_visible_in_tree()
		and not game.get_node("Audio").motor.stream_paused, "Reprise du HUD et du son " + mode)
	if mode == Session.KEYBOARD:
		_check(game.get_node("%BossDialogue").snapshot() == speech, "Le dialogue coop reprend au même caractère")
		var notices: Array = game.get_node("%Notice")._queue
		for prefix in ["J1 · AIRSTYLE ×4", "J2 · AIRSTYLE ×4"]:
			_check(notices.filter(func(entry): return entry.message.begins_with(prefix)).size() == 1,
				"Une annonce conservée à la reprise pour " + prefix)
		game._continue_boss_dialogue()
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
	_check(session.finished and game.scores.pending_players == [0, 1] and not game.get_node("%SaveRun").visible,
		"Les deux résultats peuvent être signés après reprise " + mode)
	game._on_primary()
	_check(session.race == null and game.coop.menu.visible, "Retour au choix des bus après reprise " + mode)
	_check(game.coop.menu.find_child("GuidageJ2", true, false).button_pressed,
		"L’antenne de J2 reste allumée lors de la resélection " + mode)
	game.queue_free()
	await process_frame
