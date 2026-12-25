extends "controls.gd"

const Store := preload("res://ui/cabinet_store.gd")
const Run := preload("res://arcade/run.gd")


func check_start(arcade: Node) -> void:
	var back: Button = arcade.get_node("%PanelBack")
	arcade.get_node("%Sound").pressed.emit()
	_check(AudioServer.is_bus_mute(0), "Son coupé")
	arcade.get_node("%Sound").pressed.emit()
	var show_fps: CheckButton = arcade.get_node("%CabinetOptions").get_node("%ShowFps")
	var fps_counter: Label = arcade.get_node("%FpsCounter")
	_check(not show_fps.button_pressed, "Compteur FPS désactivé par défaut")
	arcade.get_node("%Settings").pressed.emit()
	show_fps.button_pressed = true
	back.pressed.emit()
	_check(not fps_counter.is_visible_in_tree(), "Le relevé FPS reste réservé à la conduite")
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.get_node("%HUD").visible and not arcade.get_node("%Menu").visible, "Départ")
	_check(arcade.get_node("Road")._stage.coach_id == "lagon", "Départ avec le bus disponible sélectionné")
	_check(arcade.run.debug_boss_lap == 0 and arcade.run.lap == 1 and arcade.run.boss == null,
		"Une course normale après le debug reprend au premier tour.")
	var motor: AudioStreamWAV = arcade.get_node("Audio").motor.stream
	_check(motor.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Boucle du moteur")
	_check(arcade.run.phase == "starting", "Séquence de départ")
	var dial = arcade.get_node("%Speed")
	_check(arcade.run.target_speed == 70.0 and not dial.is_visible_in_tree(),
		"La consigne de 70 km/h ne nécessite aucun cadran à l’écran")


func check_driving(arcade: Node) -> void:
	var dial = arcade.get_node("%Speed")
	var title: Label = arcade.get_node("%Title")
	var home_title: TextureRect = arcade.get_node("%HomeTitle")
	var fps_counter: Label = arcade.get_node("%FpsCounter")
	for tick in 193:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.phase == "driving" and arcade.run.distance < 1, "Départ sans mètres cinématiques au score")
	_key(KEY_LEFT, true)
	_key(KEY_UP, true)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.depth_offset == Run.SOLO_DEPTH_OFFSET and arcade.run.target_speed > 70.0,
		"La flèche du haut augmente la consigne dès la première image, même en braquant")
	for tick in 29:
		arcade._physics_process(1.0 / 60.0)
	_key(KEY_LEFT, false)
	_key(KEY_UP, false)
	var advanced_target: float = arcade.run.target_speed
	_check(arcade.run.lane_x < 0.0, "Le clavier conserve le déplacement latéral en diagonale")
	_key(KEY_DOWN, true)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.depth_offset == 0.0 and arcade.run.target_speed < advanced_target,
		"La flèche du bas réduit la consigne dès la première image")
	for tick in 50:
		arcade._physics_process(1.0 / 60.0)
	_key(KEY_DOWN, false)
	_check(arcade.run.depth_offset == 0.0 and arcade.run.target_speed < 70.0 and not arcade.run.braking,
		"Maintenir la flèche du bas réduit la consigne à la butée proche")
	_check(dial._speed == roundi(arcade.run.speed) and dial._target_speed == roundi(arcade.run.target_speed)
		and not dial._rocket_active,
		"Les vitesses réelles et visées restent synchronisées")
	_key(KEY_P, true)
	_key(KEY_P, false)
	var position: float = arcade.run.distance
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%EndRun").visible and arcade.run.distance == position, "Pause")
	_check(title.is_visible_in_tree() and title.text == "En pause" and not home_title.visible, "Titre de pause")
	_check(not fps_counter.is_visible_in_tree() and not arcade.get_node("%HomeVersion").is_visible_in_tree(),
		"La pause masque les relevés de conduite et la version de l’accueil")


func check_benchmark(arcade: Node) -> void:
	var position: float = arcade.run.distance
	var back: Button = arcade.get_node("%PanelBack")
	var dial = arcade.get_node("%Speed")
	var show_fps: CheckButton = arcade.get_node("%CabinetOptions").get_node("%ShowFps")
	var fps_counter: Label = arcade.get_node("%FpsCounter")
	arcade.run.combo_hundredths = 300
	arcade.run.health = 1.0
	arcade._refresh_hud(arcade.run, 1.0)
	var saved_gain: Dictionary = arcade.get_node("%Combo").snapshot()
	var saved_ages: Array = arcade.get_node("%Life")._ages.duplicate()
	_more_button(arcade, "Benchmark").pressed.emit()
	_check(arcade.get_node("%BenchmarkPanel").is_visible_in_tree(), "Le test de performances s’ouvre dans le panneau")
	arcade.get_node("%BenchStart").pressed.emit()
	_check(not arcade.get_node("%MenuPanel").visible, "Le panneau se ferme au lancement du test")
	arcade.benchmark.sample(70.0)
	arcade._process(1.0 / 60.0)
	_check(arcade.benchmark.run.biome == "city" and arcade.benchmark.run.rocket_remaining > 0, "Fusée dans la ville du benchmark")
	_check(arcade.benchmark.run.speed > 150 and dial._speed == 150 and dial._rocket_active and dial._target_speed == -1,
		"Le cadran en fusée atteint sa butée de 150 km/h")
	var fire_meshes: Array[Node] = dial.find_children("*", "MeshInstance3D", true, false)
	_check(fire_meshes.size() > 0 and fire_meshes[0].mesh != null and fire_meshes[0].get_aabb().size.z > 0,
		"Les flammes du compteur possèdent un maillage en volume")
	_check(arcade.get_node("%Readings").distance.begins_with("3,") and
		arcade.get_node("%Readings").unit == "km" and not arcade.get_node("%Combo").visible,
		"Le benchmark sépare le chronomètre du score et conserve la distance en kilomètres")
	arcade.benchmark.sample(74.0)
	arcade._process(1.0 / 60.0)
	_check(arcade.benchmark.run.rocket_grace > 0 and not dial._rocket_active,
		"Le cadran s’éteint dès la fin de la propulsion")
	_key(KEY_P, true)
	_key(KEY_P, false)
	_check(not arcade.get_node("%SaveRun").visible, "Le benchmark ne peut pas être sauvegardé")
	arcade.get_node("%EndRun").pressed.emit()
	_check(arcade.get_node("%Menu").visible and arcade.run.distance == position, "Retour à la partie suspendue")
	_check(arcade.get_node("%Combo").snapshot() == saved_gain and arcade.get_node("%Life")._health == 1.0,
		"Interrompre le benchmark préserve le gain de combo et les cœurs en pause.")
	_more_button(arcade, "Benchmark").pressed.emit()
	arcade.get_node("%BenchStart").pressed.emit()
	var now := Time.get_ticks_usec()
	arcade.benchmark.frame(now - 18_000)
	arcade.benchmark.frame(now)
	arcade.benchmark.sample(120.0)
	arcade._process(0.0)
	_check(arcade.screen == arcade.Screen.PAUSED and arcade.get_node("%BenchSave").is_visible_in_tree()
		and arcade.run.distance == position, "Le rapport s’affiche dans le panneau de la partie suspendue")
	back.pressed.emit()
	if arcade.get_node("%MoreBack").is_visible_in_tree():
		arcade.get_node("%MoreBack").pressed.emit()
	_check(arcade.get_node("%Settings").is_visible_in_tree(), "Les réglages restent accessibles après le rapport")
	arcade.get_node("%Settings").pressed.emit()
	show_fps.button_pressed = false
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.PAUSED and not arcade.get_node("%MenuPanel").visible,
		"Échap revient de Réglages à la pause")
	await _tree.process_frame
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.distance > position, "Reprise")
	_check(arcade.get_node("%Combo").snapshot() == saved_gain and arcade.get_node("%Life")._ages == saved_ages,
		"La reprise après le rapport ne rejoue ni le gain de combo ni la perte de vie.")
	arcade.run.health = Run.MAX_HEALTH
	_check(not fps_counter.is_visible_in_tree(), "Le réglage FPS modifié en pause s’applique à la reprise")


func check_game_over(arcade: Node) -> void:
	var title: Label = arcade.get_node("%Title")
	var home_title: TextureRect = arcade.get_node("%HomeTitle")
	for hit in 12:
		arcade.run.objects.clear()
		var hazard := "barrier" if hit % 2 == 0 else "pothole"
		arcade.run.objects.append({"id": -10 - hit, "type": hazard, "lane": arcade.run.lane_x, "z": 0.1, "passed": false})
		arcade._physics_process(1.0 / 60.0)
		_check(arcade.run.health == 3.0 - (hit + 1) * 0.25, "Chaque barrière et chaque trou coûtent un quart de cœur")
		if hit < 11:
			_check(arcade.run.phase == "driving", "Le dernier quart de cœur permet encore de conduire")
	_check(arcade.run.phase == "stopping" and not arcade.run.finished, "Freinage au douzième quart perdu")
	for tick in 272:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%Primary").text == "Rejouer", "Résultats après la perte des trois cœurs")
	_check(title.is_visible_in_tree() and title.text == "Fin de course" and not home_title.visible, "Titre des résultats")


func check_ranking_and_replay(arcade: Node, temp: String) -> void:
	var scores: Control = arcade.get_node("%CabinetOptions/ScoresPanel")
	var pages: Control = arcade.get_node("%MenuPanel/Content/Pages")
	var back: Button = arcade.get_node("%PanelBack")
	var title: Label = arcade.get_node("%Title")
	var home_title: TextureRect = arcade.get_node("%HomeTitle")
	arcade.get_node("%Initials").text = "ABC"
	arcade.get_node("%SaveScore").pressed.emit()
	_check(arcade.saved and not arcade.get_node("%Signing").visible, "Inscription au classement")
	await _tree.process_frame
	var ranking: Tree = arcade.get_node("%CabinetOptions/%Ranking")
	_check(ranking.is_visible_in_tree() and scores.get_global_rect().encloses(ranking.get_global_rect())
		and is_equal_approx(ranking.get_parent_control().size.x, pages.size.x)
		and arcade.get_node("%CabinetOptions/%Podium").is_visible_in_tree(), "La signature ouvre le podium et le classement côte à côte")
	back.pressed.emit()
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.run.distance == 0 and arcade.run.health == 3, "Nouvelle course")
	_check(arcade.run.career and arcade.run.talent_ranks.get("speed") == 1,
		"La prochaine course solo reprend les talents du garage")
	_check(arcade.run.spell_capacity() == 1, "La carrière démarre avec une seule place pour les pouvoirs")
	var options: Node = arcade.get_node("%CabinetOptions")
	var before: int = options.talent_points
	arcade.run.road_z = Run.Road.z_for_lap(2) + 1.0
	arcade.run.route.update_lap()
	_check(arcade.run.lap == 2 and options.talent_points == before and Store.new(temp).values.talent_points == before,
		"Changer de tour laisse le solde du garage intact")
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade.get_node("%EndRun").pressed.emit()
	for tick in 272:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%Menu").visible and not arcade.get_node("%HUD").visible, "Fin de course à la demande")
	arcade.get_node("%Home").pressed.emit()
	_check(not home_title.is_visible_in_tree() and not title.visible, "Le logo reste masqué au retour sur Jouer")
	_check(_tree.root.gui_get_focus_owner() == arcade.get_node("%Primary"), "Focus sur le départ au retour à l’accueil")
