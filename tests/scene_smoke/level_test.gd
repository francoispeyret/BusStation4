extends "controls.gd"

const Store := preload("res://ui/cabinet_store.gd")
const Run := preload("res://arcade/run.gd")


func check_debug_giants(arcade: Node) -> void:
	var run: Run = arcade.run
	var button: Button = arcade.get_node("%GiantDebug")
	var panel: Control = arcade.get_node("%GiantDebugPanel")
	var list: GridContainer = arcade.get_node("%GiantDebugList")
	var select: Button = arcade.get_node("%GiantDebugSelect")
	_more_button(arcade, "Credits").pressed.emit()
	_check(button.is_visible_in_tree() and button.text == "🗿" and not button.accessibility_name.is_empty(),
		"Le bouton des géants est accessible dans les crédits.")
	button.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await _tree.process_frame
	_check(panel.is_visible_in_tree() and list.get_child_count() == Run.Giants.ALL.size()
		and list.get_child_count() > 0 and list.get_child(0).has_focus(),
		"Le catalogue s’ouvre au clavier sur le premier géant.")
	_check(list.get_child_count() >= 16 and list.get_child(0).accessibility_name == "Le Bélier · Collines"
		and list.get_child(1).accessibility_name == "Le Chat · Village" and list.get_child(2).accessibility_name == "Le Cerf · Forêt"
		and list.get_child(3).accessibility_name == "La Tortue · Mésa" and list.get_child(4).accessibility_name == "Le Fennec · Désert"
		and list.get_child(5).accessibility_name == "Le Bernard-l’ermite · Plage"
		and list.get_child(6).accessibility_name == "La Baleine · Pont"
		and list.get_child(7).accessibility_name == "Le Papillon de nuit · Grande ville"
		and list.get_child(8).accessibility_name == "Le Lapin · Neige"
		and list.get_child(9).accessibility_name == "La Poule · Prairies fleuries"
		and list.get_child(10).accessibility_name == "Le Papillon · Canyon"
		and list.get_child(11).accessibility_name == "La Salamandre · Caldeira"
		and list.get_child(12).accessibility_name == "La Roussette · Géode"
		and list.get_child(13).accessibility_name == "Le Flamant rose · Salines roses"
		and list.get_child(14).accessibility_name == "L’Éléphant · Savane des baobabs"
		and list.get_child(15).accessibility_name == "La Pieuvre · Port des grues",
		"Les crédits proposent les géants dans l’ordre des rencontres.")
	var initial_size := _tree.root.size
	for window_size in [Vector2i(660, 384), Vector2i(660, 720)]:
		_tree.root.size = window_size
		await _tree.process_frame
		await _tree.process_frame
		var bounds := panel.get_global_rect().grow(0.01)
		for item: Button in list.get_children():
			var font := item.get_theme_font("font")
			var width := font.get_string_size(item.accessibility_name.get_slice(" · ", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			var rect := item.get_global_rect()
			_check(width + item.size.x * 0.29 + 26 <= item.size.x
				and rect.position.x >= bounds.position.x and rect.end.x <= bounds.end.x,
				"Le libellé « %s » tient en largeur dans le catalogue à %s." % [item.accessibility_name, window_size])
	_tree.root.size = initial_size
	await _tree.process_frame
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(button.has_focus() and not panel.visible, "Échap revient au bouton des géants.")
	button.pressed.emit()
	for i in Run.Giants.ALL.size():
		var giant: Dictionary = Run.Giants.ALL[i]
		var entry: Button = list.get_child(i)
		_check(entry.accessibility_name.contains(giant.title) and entry.accessibility_name.contains(arcade.Biomes.NAMES[giant.biome]),
			"Chaque entrée nomme le géant et son paysage.")
		entry.pressed.emit()
		_check(arcade.screen == arcade.Screen.DRIVING and run.debug_giant_id == giant.id
			and run.biome == giant.biome and run.boss == null and run.giant_for_lap(run.road_lap()) == giant,
			"La sélection lance le paysage du géant.")
		var ahead := Run.Giants.center_metres(run.road_lap()) - Run.Road.metres_at_z(run.course_z())
		_check(is_equal_approx(ahead, 225.0), "Le test démarre 225 m avant le géant.")
		if giant.id == "whale":
			_check(run.period == "Fin de journée", "Le test de la Baleine démarre au crépuscule.")
			_check_giant_pause(arcade, run, "Baleine", 120.0, 5.0)
		elif giant.id == "rabbit":
			_check(run.period == "Nuit", "Le test du Lapin démarre à minuit.")
			_check_rabbit_pause(arcade, run)
		elif giant.id == "bat":
			_check_giant_pause(arcade, run, "Roussette", 75.0, 1.3)
		elif giant.id == "flamingo":
			_check_giant_pause(arcade, run, "Flamant", 75.0, 1.3)
		elif giant.id == "elephant":
			_check_giant_pause(arcade, run, "Éléphant", 75.0, 1.3)
		elif giant.id == "octopus":
			_check_giant_pause(arcade, run, "Pieuvre", 75.0, 1.3)
		elif giant.id == "salamander":
			_check_giant_pause(arcade, run, "Salamandre", 75.0, 1.3)
		elif giant.id == "butterfly":
			_check(is_equal_approx(run.lighting_hour(), 10.5), "Le Papillon apparaît en fin de matinée.")
			_check_giant_pause(arcade, run, "PapillonDuCanyon", 75.0, 1.3)
		run.boss = Run.BOSS_SCHEDULE[Run.TAXI_BOSS_LAP].new()
		arcade._on_event("boss_defeated", 0)
		run.boss = null
		arcade._results()
		_check(not arcade.get_node("%Signing").visible and select.is_visible_in_tree(),
			"Le choix d’un géant remplace la signature en fin de test.")
		arcade.get_node("%Initials").text = "DBG"
		arcade.get_node("%SaveScore").pressed.emit()
		var reloaded := Store.new(arcade.storage_dir)
		_check(reloaded.top_scores().is_empty() and not reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH),
			"Le test des géants préserve le classement et les récompenses.")
		arcade.get_node("%Primary").pressed.emit()
		_check(arcade.screen == arcade.Screen.DRIVING and run.debug_giant_id == giant.id,
			"Rejouer retrouve le même géant.")
		arcade._results()
		select.pressed.emit()
		_check(panel.is_visible_in_tree(), "Le catalogue se rouvre depuis les résultats.")
	arcade.get_node("Audio").finish_run()
	arcade.get_node("%Home").pressed.emit()
	_check(run.debug_giant_id.is_empty() and not panel.visible, "L’accueil quitte le test des géants.")


func _check_rabbit_pause(arcade: Node, run: Run) -> void:
	var road := arcade.get_node("Road")
	var sky: ShaderMaterial = road._stage.daylight.sky_paint
	_check(sky.get_shader_parameter(&"aurora") == 1.0, "Les aurores apparaissent dès la sélection du Lapin.")
	run.road_z = Run.Road.z_at_distance(Run.Giants.center_metres(run.road_lap()) - 90.0)
	run.time = 2.4
	arcade._render_drive_road(run)
	var rabbit := road.find_child("Lapin", true, false) as Node3D
	_check(rabbit != null, "Le Lapin est chargé depuis les crédits.")
	if not rabbit:
		return
	var ear: Transform3D = rabbit._rig.get_bone_pose(rabbit._left)
	var shot: Transform3D = road._stage.camera.transform
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.PAUSED and sky.get_shader_parameter(&"aurora_time") == run.time
		and run.time == 2.4 and rabbit._rig.get_bone_pose(rabbit._left) == ear and road._stage.camera.transform == shot,
		"Le ciel, le Lapin et la caméra restent figés pendant la pause.")
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.DRIVING and sky.get_shader_parameter(&"aurora_time") > 2.4
		and rabbit._rig.get_bone_pose(rabbit._left) != ear, "Les oreilles et le ciel reprennent leur mouvement.")


func _check_giant_pause(arcade: Node, run: Run, model: String, ahead: float, instant: float) -> void:
	var road := arcade.get_node("Road")
	run.road_z = Run.Road.z_at_distance(Run.Giants.center_metres(run.road_lap()) - ahead)
	run.time = instant
	arcade._render_drive_road(run)
	var giant := road.find_child(model, true, false) as Node3D
	_check(giant != null, "Chargement depuis les crédits de " + model)
	if not giant:
		return
	var pose := _giant_pose(giant)
	var shot: Transform3D = road._stage.camera.transform
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.PAUSED and run.time == instant
		and _giant_pose(giant) == pose and road._stage.camera.transform == shot, "La pause fige la caméra et " + model)
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.DRIVING and run.time > instant and _giant_pose(giant) != pose,
		"Reprise de l’animation de " + model)


func _giant_pose(giant: Node3D) -> Transform3D:
	if giant.name == "Roussette":
		return giant._rig.get_bone_pose(giant._head)
	if giant.name == "Flamant":
		return giant._rig.get_bone_pose(giant._chain[2])
	if giant.name == "Éléphant":
		return giant._rig.get_bone_pose(giant._chain[3])
	if giant.name == "Pieuvre":
		return giant.tug.transform
	if giant.name == "Salamandre":
		return giant._rig.get_bone_pose(giant._chest)
	if giant.name == "PapillonDuCanyon":
		return giant._rig.get_bone_pose(giant._left)
	return giant.get_node("Corps").transform


func _check_level_test_layout(arcade: Node) -> void:
	var panel: Control = arcade.get_node("%LevelTestPanel")
	var pages := panel.get_parent_control()
	var field: SpinBox = arcade.get_node("%CompletedLaps")
	var start: Button = arcade.get_node("%LevelTestStart")
	var back: Button = arcade.get_node("%PanelBack")
	var entry: Button = arcade.get_node("%LevelTest")
	var boss: Button = arcade.get_node("%BossDebug")
	var giant: Button = arcade.get_node("%GiantDebug")
	var credits_text: Control = arcade.get_node("%CreditsText")
	var initial_size := _tree.root.size
	for window_size in [Vector2i(3840, 2160), Vector2i(3440, 1440), Vector2i(3000, 2610), Vector2i(660, 384)]:
		_tree.root.size = window_size
		await _tree.process_frame
		await _tree.process_frame
		var selector := panel.get_global_rect()
		_check(panel.is_visible_in_tree() and selector.encloses(field.get_global_rect().grow(2.0))
			and selector.encloses(start.get_global_rect().grow(2.0)),
			"Le champ, le bouton de départ et leurs contours tiennent dans Level Test à %s." % window_size)
		back.pressed.emit()
		await _tree.process_frame
		var content := pages.get_global_rect().grow(0.01)
		_check(entry.is_visible_in_tree() and content.encloses(entry.get_global_rect())
			and content.encloses(boss.get_global_rect()) and content.encloses(giant.get_global_rect())
			and content.encloses(credits_text.get_global_rect()),
			"Le texte et les trois entrées de test tiennent dans les crédits à %s." % window_size)
		entry.pressed.emit()
	_tree.root.size = initial_size
	await _tree.process_frame


func check_level_test(arcade: Node) -> void:
	var entry: Button = arcade.get_node("%LevelTest")
	var panel: Control = arcade.get_node("%LevelTestPanel")
	var field: SpinBox = arcade.get_node("%CompletedLaps")
	var number := field.get_line_edit()
	_check(not entry.is_visible_in_tree() and not panel.visible, "Level Test est accessible depuis les crédits.")
	_more_button(arcade, "Credits").pressed.emit()
	_check(entry.is_visible_in_tree() and arcade.get_node("%BossDebug").is_visible_in_tree(),
		"Les crédits affichent Level Test à côté des combats de boss.")
	entry.pressed.emit()
	await _tree.process_frame
	_check(panel.is_visible_in_tree() and number.has_focus() and field.value == 0.0,
		"Le sélecteur s’ouvre sur zéro tour écoulé.")
	await _check_level_test_layout(arcade)
	var right := InputEventJoypadButton.new()
	right.button_index = JOY_BUTTON_DPAD_RIGHT
	right.pressed = true
	Input.parse_input_event(right)
	Input.flush_buffered_events()
	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_DPAD_RIGHT
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	_check(field.value == 1.0 and number.text == "1" and arcade.get_node("%LevelTestPreview").text == "Départ au tour 2",
		"La croix directionnelle modifie le tour de départ.")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(not panel.visible and entry.has_focus(), "Échap revient à Level Test dans les crédits.")
	entry.pressed.emit()
	number.text = str(Run.TAXI_BOSS_LAP - 1)
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	var run: Run = arcade.run
	_check(arcade.screen == arcade.Screen.DRIVING and run.lap == Run.TAXI_BOSS_LAP
		and is_equal_approx(run.course_z(), Run.Road.z_for_lap(run.lap))
		and run.boss != null and run.boss.id == "nyc_taxi",
		"La saisie de neuf tours lance le dixième tour avec le taxi.")
	_check(run.distance == 0.0 and run.score == 0 and run.debug_boss_lap == 0,
		"Le départ avancé garde une distance et un score à zéro.")
	run.scoring.record("boss_defeated")
	arcade._results()
	_check(not arcade.get_node("%Signing").visible, "Level Test masque la signature.")
	arcade.get_node("%Initials").text = "TST"
	arcade.get_node("%SaveScore").pressed.emit()
	var reloaded := Store.new(arcade.storage_dir)
	_check(reloaded.top_scores().is_empty() and reloaded.unlocked_powers.is_empty()
		and not reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH),
		"Level Test préserve le classement et les récompenses.")
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.screen == arcade.Screen.DRIVING and run.lap == Run.TAXI_BOSS_LAP,
		"Rejouer reprend au même tour.")
	arcade.get_node("Audio").finish_run()
	arcade._home()
