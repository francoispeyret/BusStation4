extends SceneTree
## Parcourt les commandes de la scène depuis l'accueil, en mode headless.

var failed := false

func _initialize() -> void:
	_check_scene.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		printerr("ÉCHEC — " + label)
		failed = true

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _check_scene() -> void:
	var arcade = load("res://arcade.tscn").instantiate()
	var temp := OS.get_temp_dir().path_join("bs4-scene-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	arcade.storage_dir = temp
	root.add_child(arcade)
	await process_frame
	arcade.set_physics_process(false)
	_check(arcade.get_node("%Menu").visible, "Accueil visible")
	var home_title: TextureRect = arcade.get_node("%HomeTitle")
	var title: Label = arcade.get_node("%Title")
	_check(home_title.is_visible_in_tree() and home_title.texture != null and home_title.accessibility_name == "BusStation4" and not title.visible, "Lettrage de l'accueil")
	arcade.get_node("%Next").pressed.emit()
	_check(arcade.get_node("%Coach").text == "Combi Lagon", "Choix du bus")
	arcade.get_node("%Credits").pressed.emit()
	var credits: String = arcade.get_node("%CreditsText").text
	_check(credits.contains("InspectorJ") and credits.contains("Font License") and credits.contains("Godot"), "Crédits embarqués")
	arcade.get_node("%CreditsDialog").hide()
	arcade.get_node("%Sound").pressed.emit()
	_check(AudioServer.is_bus_mute(0), "Son coupé")
	arcade.get_node("%Sound").pressed.emit()
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.get_node("%HUD").visible and not arcade.get_node("%Menu").visible, "Départ")
	var motor: AudioStreamWAV = arcade.get_node("Audio").motor.stream
	_check(motor.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Boucle du moteur")
	_check(arcade.run.phase == "starting", "Séquence de départ")
	for tick in 193:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.phase == "driving" and arcade.run.distance < 1, "Départ sans mètres cinématiques au score")
	_key(KEY_LEFT, true)
	_key(KEY_DOWN, true)
	for tick in 60:
		arcade._physics_process(1.0 / 60.0)
	_key(KEY_LEFT, false)
	_key(KEY_DOWN, false)
	_check(arcade.run.speed <= 34.001 and arcade.run.lane_x < 0, "Direction et frein au clavier")
	_key(KEY_P, true)
	_key(KEY_P, false)
	var position: float = arcade.run.distance
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%EndRun").visible and arcade.run.distance == position, "Pause")
	_check(title.is_visible_in_tree() and title.text == "En pause" and not home_title.visible, "Titre de pause")
	arcade.get_node("%Benchmark").pressed.emit()
	arcade.get_node("%BenchStart").pressed.emit()
	arcade.benchmark.sample(70.0)
	arcade._process(1.0 / 60.0)
	_check(arcade.benchmark.run.biome == "city" and arcade.benchmark.run.rocket_remaining > 0, "Fusée dans la ville du benchmark")
	arcade.get_node("%Pause").pressed.emit()
	arcade.get_node("%EndRun").pressed.emit()
	_check(arcade.get_node("%Menu").visible and arcade.run.distance == position, "Retour à la partie suspendue")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.distance > position, "Reprise")
	for hit in 3:
		arcade.run.objects.clear()
		arcade.run.objects.append({"id": -10 - hit, "type": "barrier", "lane": arcade.run.lane_x, "z": 0.1, "passed": false})
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.phase == "stopping" and not arcade.run.finished, "Freinage au troisième impact")
	for tick in 272:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%Primary").text == "Rejouer", "Résultats après la troisième barrière")
	_check(title.is_visible_in_tree() and title.text == "Fin de course" and not home_title.visible, "Titre des résultats")
	arcade.get_node("%Initials").text = "ABC"
	arcade.get_node("%SaveScore").pressed.emit()
	_check(arcade.saved and not arcade.get_node("%Signing").visible, "Inscription au classement")
	arcade.get_node("%CabinetOptions").get_node("Scores").hide()
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.run.distance == 0 and arcade.run.health == 3, "Nouvelle course")
	arcade.get_node("%Pause").pressed.emit()
	arcade.get_node("%EndRun").pressed.emit()
	for tick in 272:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%Menu").visible and not arcade.get_node("%HUD").visible, "Fin de course à la demande")
	arcade.get_node("%Home").pressed.emit()
	_check(home_title.is_visible_in_tree() and not title.visible, "Lettrage au retour à l'accueil")
	if not failed:
		print("Scène arcade vérifiée : accueil, crédits, son, conduite, pause, reprise et résultats.")
	arcade.queue_free()
	await create_timer(0.35).timeout
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	quit(1 if failed else 0)
