extends SceneTree
## Parcours pause → sauvegarde → nouveau garage → reprise. Avec une fenêtre,
## vérifie aussi la capture et accepte un dossier d'images après --.

const Store := preload("res://ui/run_store.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Run := preload("res://arcade/run.gd")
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


func _tap(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _save() -> void:
	var save: Button = game.get_node("%SaveRun")
	var frozen := Snapshot.encode(game.run)
	save.pressed.emit()
	_check(game.screen == game.Screen.SAVING and not game.get_node("%DriverControls")._driving,
		"Mode de sauvegarde sans commandes de conduite")
	save.pressed.emit()
	_tap(JOY_BUTTON_START)
	_tap(JOY_BUTTON_B)
	game._request_finish()
	game._physics_process(FRAME)
	_check(game.screen == game.Screen.SAVING, "La pause, la fin de course et le retour sont bloqués")
	for i in 12:
		await process_frame
		if game.screen != game.Screen.SAVING:
			break
	_check(game.screen == game.Screen.PAUSED and Snapshot.encode(game.run) == frozen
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
	_check(game.get_node("%RunSaves/Notice").is_visible_in_tree(), "Liste vide expliquée")
	_tap(JOY_BUTTON_B)
	_check(root.gui_get_focus_owner() == game.get_node("%LoadRun"), "Retour à la disquette")
	game.get_node("%Primary").pressed.emit()
	var run: Run = game.run
	run.start(0xfedcba98)
	for i in 480:
		run.step(FRAME, sin(i * 0.04) * 0.08, false)
	run.store_spell("balloon")
	run.health = 1.75
	run._add_object(run.lane_x, 0.0, "ticket")
	game._physics_process(FRAME)
	game._pause()
	await _capture("pause")
	var frozen := Snapshot.encode(run)
	var notice: String = game.get_node("%Notice").text
	var combo: Dictionary = game.get_node("%Combo").snapshot()
	_check(not notice.is_empty(), "La notification doit être en cours")
	await _save()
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
	game.get_node("%LoadRun").pressed.emit()
	await _capture("sauvegardes")
	var rows: VBoxContainer = game.get_node("%RunSaves").rows
	var initial := root.size
	for size in [Vector2i(660, 384), Vector2i(660, 720), initial]:
		root.size = size
		await process_frame
		for row: Button in rows.get_children():
			for label: Label in row.find_children("*", "Label", true, false):
				_check(row.get_global_rect().encloses(label.get_global_rect()), "Fiche lisible à %s" % size)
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
		_tap(JOY_BUTTON_A)
		await process_frame
		_check(game.screen == game.Screen.PAUSED and Snapshot.encode(game.run) == frozen
			and game._race_coach == "lagon" and game.get_node("Road")._stage.coach_id == "lagon"
			and game.get_node("Audio").motor.stream_paused, "Reprise du bus et de la course exacte en pause")
		game.get_node("%Primary").pressed.emit()
		_check(game.get_node("%Notice").text == notice and game.get_node("%DriverControls")._driving
			and game.get_node("%Combo").snapshot() == combo and not game.get_node("Audio").motor.stream_paused,
			"Reprise du HUD, des commandes et du son")
		game._physics_process(FRAME)
		_check(game.run.time > run.time and game.run.event_happened.is_connected(game._on_event)
			and game.run.radar_speeding.is_connected(game._on_radar_speeding), "La course reprend avec ses événements")
		game._pause()
		game._home()
		game.get_node("%LoadRun").pressed.emit()
		rows.get_child(0).pressed.emit()
		_check(game.run.boss != null and game._level_test_laps == Run.ALIEN_BOSS_LAP - 1
			and game._is_test_run(game.run) and game.get_node("Audio").boss_music.stream_paused
			and game.get_node("Audio").boss_music_position() >= 0.0,
			"Le combat et le statut hors classement du Level Test sont préservés")
		game.get_node("%Primary").pressed.emit()
		_check(game.get_node("%BossDialogue").is_visible_in_tree()
			and game.get_node("%BossDialogue").snapshot() == speech, "Le dialogue reprend au même caractère")
	game.queue_free()
	await create_timer(0.35).timeout
	if not failed:
		print("Menu de sauvegarde, verrouillage, relance et reprise vérifiés.")
	quit(1 if failed else 0)
