extends "controls.gd"

const Store := preload("res://ui/cabinet_store.gd")
const Run := preload("res://arcade/run.gd")


func check_start(arcade: Node) -> void:
	var back: Button = arcade.get_node("%PanelBack")
	_check(not arcade.has_node("%Sound"), "Le bandeau ne propose plus de bouton muet")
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
	_check(arcade.run.target_speed == 70.0, "La consigne initiale est de 70 km/h")


func check_driving(arcade: Node) -> void:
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
	# Le transport par la soucoupe dépasse la plage de vitesse du régulateur.
	var flight := Run.new()
	flight.start(11)
	flight.store_spell("alien")
	flight.release_spell()
	for tick in 35:
		flight.step(0.2, 0.0, false)
	arcade._refresh_hud(flight, 0.0)
	_check(flight.alien_ride.get("phase") == "carry" and flight.speed > 200.0
		and arcade.get_node("%Speed").speed == roundi(flight.speed) and arcade.get_node("%Life").is_visible_in_tree(),
		"Le vol en soucoupe conserve les cœurs et affiche la vitesse réelle")
	arcade._refresh_hud(arcade.run, 0.0)
	_key(KEY_P, true)
	_key(KEY_P, false)
	var position: float = arcade.run.distance
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%EndRun").visible and arcade.run.distance == position, "Pause")
	_check(title.is_visible_in_tree() and title.text == "En pause" and not home_title.visible, "Titre de pause")
	_check(not fps_counter.is_visible_in_tree() and not arcade.get_node("%HomeVersion").is_visible_in_tree(),
		"La pause masque les relevés de conduite et la version de l’accueil")


func _benchmark_at(arcade: Node, seconds: float) -> void:
	# La durée de préparation des scènes sur la machine de test ne décale pas la prise.
	arcade.benchmark.pause()
	arcade.benchmark.sample(seconds)
	arcade._process(1.0 / 60.0)


func check_benchmark(arcade: Node) -> void:
	var position: float = arcade.run.distance
	var back: Button = arcade.get_node("%PanelBack")
	var benchmark: Button = arcade.get_node("%Benchmark")
	var settings: Button = arcade.get_node("%Settings")
	var options: Control = arcade.get_node("%CabinetOptions/SettingsPanel")
	var show_fps: CheckButton = arcade.get_node("%CabinetOptions").get_node("%ShowFps")
	var fps_counter: Label = arcade.get_node("%FpsCounter")
	arcade.run.combo_hundredths = 300
	arcade.run.health = 1.0
	arcade._refresh_hud(arcade.run, 1.0)
	var saved_gain: Dictionary = arcade.get_node("%Combo").snapshot()
	var saved_ages: Array = arcade.get_node("%Life")._ages.duplicate()
	settings.pressed.emit()
	_check(options.is_visible_in_tree() and benchmark.is_visible_in_tree(), "Performances est accessible depuis les réglages en pause")
	benchmark.pressed.emit()
	_check(arcade.get_node("%BenchmarkPanel").is_visible_in_tree() and back.is_visible_in_tree()
		and not options.is_visible_in_tree(), "Le test de performances s’ouvre dans la pochette")
	arcade.get_node("%BenchStart").pressed.emit()
	_check(not arcade.get_node("%MenuPanel").visible, "Le panneau se ferme au lancement du test")
	_benchmark_at(arcade, 70.0)
	_check(arcade.benchmark.run.biome == "city" and arcade.benchmark.run.rocket_remaining > 0, "Fusée dans la ville du benchmark")
	_check(arcade.benchmark.run.speed > 150 and arcade.benchmark.run.shared_rocket_active(),
		"La fusée propulse le bus au-delà de 150 km/h")
	_check(arcade.get_node("%Readings").distance.begins_with("3,") and
		arcade.get_node("%Readings").unit == "km" and not arcade.get_node("%Combo").visible and not arcade.get_node("%Speed").visible,
		"Le benchmark sépare le chronomètre du score et conserve la distance en kilomètres")
	_benchmark_at(arcade, 74.0)
	_check(arcade.benchmark.run.rocket_grace > 0 and not arcade.benchmark.run.shared_rocket_active(),
		"La protection persiste après la fin de la propulsion")
	var road := arcade.get_node("%Road")
	var stations: TextureRect = arcade.get_node("%BenchmarkStations")
	var hangar: Node3D = arcade._travel.building
	var workshop: Control = arcade._workshop
	var garage: Node3D = workshop.get_node("Scene/Garage")
	var profile := arcade.get_node("%CabinetOptions")
	var coach: String = profile.get_coach()
	var style: Vector3i = profile.coach_style("alpin")
	var lamp: Vector3 = hangar.lamp_center(1)
	_benchmark_at(arcade, 102.5)
	_check(stations.visible and not road.visible and arcade.bench_audio.motor.stream_paused
		and stations.texture == hangar.get_viewport().get_texture() and not arcade._hangar_menu.is_visible_in_tree()
		and arcade.get_node("%Readings").accessibility_name.begins_with("Hangar"),
		"Le hangar remplace la route et le moteur, sous le chronomètre")
	_check(hangar.turntable.rotation.y < -.5 and not hangar.lamp_center(1).is_equal_approx(lamp)
		and hangar.coach._style != style and profile.coach_style("alpin") == style,
		"Le plateau, la lampe et la livrée changent sans modifier le profil")
	_benchmark_at(arcade, 104.7)
	var pose: Transform3D = hangar.coach.transform
	arcade._on_focus_lost()
	await _tree.process_frame
	_check(arcade.screen == arcade.Screen.BENCH_PAUSED and hangar._pending != null
		and hangar.coach.transform == pose and not hangar.can_process(),
		"La perte de focus fige le changement de bus")
	arcade.get_node("%Primary").pressed.emit()
	_benchmark_at(arcade, 106.5)
	_check(hangar.coach.coach_id == "lagon" and arcade.bench_audio.motor.stream_paused,
		"Le Combi rejoint le plateau sans redémarrer le son de la route")
	_key(KEY_P, true)
	_key(KEY_P, false)
	_check(not arcade.get_node("%LoadRun").is_visible_in_tree()
		and not arcade.get_node("%LoadCoopRun").is_visible_in_tree(), "Le benchmark ne propose pas de reprise")
	settings.pressed.emit()
	_check(options.is_visible_in_tree() and not benchmark.is_visible_in_tree(), "Impossible de relancer Performances pendant le test")
	var scale: OptionButton = profile.get_node("%Scale")
	scale.item_selected.emit(Store.SCALES.find(0.5))
	_check(road.get_viewport().scaling_3d_scale == 0.5 and hangar.get_viewport().scaling_3d_scale == 0.5
		and garage.get_viewport().scaling_3d_scale == 0.5 and arcade.get_node("%Cockpit")._view.scaling_3d_scale == 1.0,
		"Réduire le rendu en pause préserve les commandes du cockpit")
	back.pressed.emit()
	arcade.get_node("%EndRun").pressed.emit()
	_check(arcade.get_node("%Menu").visible and arcade.run.distance == position
		and road.visible and not stations.visible and hangar.can_process() and hangar._pending == null
		and hangar.get_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"L’arrêt du test désactive le rendu du hangar et revient à la partie suspendue")
	_check(arcade.get_node("%Combo").snapshot() == saved_gain and arcade.get_node("%Life")._health == 1.0,
		"Interrompre le benchmark préserve le gain de combo et les cœurs en pause.")
	settings.pressed.emit()
	benchmark.pressed.emit()
	arcade.get_node("%BenchStart").pressed.emit()
	var now := Time.get_ticks_usec()
	arcade.benchmark.frame(now - 18_000)
	arcade.benchmark.frame(now)
	_benchmark_at(arcade, 104.7)
	_check(hangar.coach.transform.is_equal_approx(pose), "La même manœuvre se rejoue après un saut de temps")
	var motion: CheckButton = profile.get_node("%ReducedMotion")
	arcade._pause()
	motion.button_pressed = true
	arcade.get_node("%Primary").pressed.emit()
	_benchmark_at(arcade, 106.5)
	_check(hangar.coach.coach_id == "lagon" and hangar._pending == null
		and is_zero_approx(hangar.turntable.rotation.y) and hangar.lamp_center(1).is_equal_approx(lamp),
		"En animations réduites, le changement de clé est immédiat et le plateau reste immobile")
	_benchmark_at(arcade, 111.5)
	_check(workshop._highlighted == workshop.Station.WHEELS and workshop._camera.transform.is_equal_approx(workshop._home)
		and garage._lamps.cables[0].remaining == 0, "Le garage conserve les contours sans travelling ni oscillations")
	arcade._pause()
	motion.button_pressed = false
	arcade.get_node("%Primary").pressed.emit()
	_benchmark_at(arcade, 112.0)
	_check(stations.texture == garage.get_viewport().get_texture() and not workshop.visible
		and workshop._highlighted == workshop.Station.WHEELS and not workshop._camera.transform.is_equal_approx(workshop._home)
		and arcade.get_node("%Readings").accessibility_name.begins_with("Garage"),
		"Le garage cadre les pneus et active le contour sans ouvrir de menu")
	_benchmark_at(arcade, 115.0)
	_check(workshop._highlighted == workshop.Station.ENGINE and garage._lamps.cables[1].remaining > 0
		and workshop._mask_camera.transform == workshop._camera.transform,
		"La lumière oscille et le contour suit le moteur suspendu")
	_benchmark_at(arcade, 118.0)
	_check(workshop._highlighted == workshop.Station.CABIN, "La caméra atteint la cabine")
	_benchmark_at(arcade, 120.0)
	_check(road.visible and not stations.visible and workshop._highlighted == -1
		and workshop._camera.transform.is_equal_approx(workshop._home) and garage._lamps.cables[1].remaining == 0
		and garage.get_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED
		and profile.get_coach() == coach and road._stage.coach_id == coach,
		"Le rapport rend la vue de course au bus choisi et réinitialise le garage")
	_check(arcade.screen == arcade.Screen.PAUSED and arcade.get_node("%BenchSave").is_visible_in_tree()
		and arcade.run.distance == position, "Le rapport s’affiche dans le panneau de la partie suspendue")
	var environment: Dictionary = arcade.last_report.environment
	_check(environment.settings.resolutionScale == 0.5 and Vector2i(environment.width, environment.height) == _tree.root.size,
		"Le rapport distingue la résolution de sortie du facteur de rendu 3D")
	back.pressed.emit()
	_check(options.is_visible_in_tree() and benchmark.is_visible_in_tree() and not settings.is_visible_in_tree(),
		"Retour depuis le rapport rétablit les réglages de la partie suspendue")
	show_fps.button_pressed = false
	scale.item_selected.emit(Store.SCALES.find(1.0))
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
	arcade.run.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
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
	await _tree.create_timer(.45).timeout
	var ranking: Tree = arcade.get_node("%CabinetOptions/%Ranking")
	_check(back.is_visible_in_tree() and arcade.menu_layout._folder._sheet.is_visible_in_tree() and not arcade.get_node("%Cockpit").visible
		and ranking.is_visible_in_tree() and scores.get_global_rect().encloses(ranking.get_global_rect())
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
