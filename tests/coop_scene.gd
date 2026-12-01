extends SceneTree

const Arcade := preload("res://arcade.tscn")
const Session := preload("res://arcade/coop_session.gd")
const Run := preload("res://arcade/run.gd")

var _failures := 0


func _initialize() -> void:
	_verify.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _verify() -> void:
	var game := Arcade.instantiate()
	var path := OS.get_temp_dir().path_join("bs4-coop-test-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(path)
	game.storage_dir = path
	root.add_child(game)
	await process_frame
	_check(game.get_node("%Coop").visible, "L’accès coop doit être visible à l’accueil.")
	game.get_node("%Coop").pressed.emit()
	var menu: Node = game._coop_menu
	menu.find_child(Session.KEYBOARD, true, false).pressed.emit()
	var action1 := menu.find_child("ActionJ1", true, false) as Button
	var action2 := menu.find_child("ActionJ2", true, false) as Button
	var session: Session = game._coop
	session.select_coach(0, "imperiale")
	_check(session.players[0].coach == "alpin", "Le choix d’un bus verrouillé doit être refusé.")
	session.select_coach(1, "alpin")
	action1.pressed.emit()
	action2.pressed.emit()
	_check(session.players[0].confirmed and not session.players[1].confirmed,
		"Un seul joueur peut confirmer le même bus.")
	session.select_coach(1, "lagon")
	action2.pressed.emit()
	action1.pressed.emit()
	_check(session.race == null, "Le départ doit attendre que les deux joueurs soient prêts.")
	action2.pressed.emit()
	if session.race == null:
		_check(false, "La course doit démarrer après les deux validations.")
		quit(1)
		return
	await physics_frame
	var road := game.get_node("Road")
	_check(root.get_camera_3d() == road._stage.camera and road._partner_stage.camera == null,
		"Les deux bus doivent partager la caméra du jeu.")
	var p1: Run = session.race.players[0]
	var p2: Run = session.race.players[1]
	_check(p1.phase == "starting" and p2.phase == "starting", "Les deux bus jouent la cinématique de départ.")
	for frame in ceili(Run.INTRO_SECONDS * Engine.physics_ticks_per_second) + 2:
		if p1.phase != "starting":
			break
		await physics_frame
	_check(p1.phase == "driving" and p2.phase == "driving" and p2.intro_progress == 1.0,
		"Les deux joueurs prennent le volant à la fin de la cinématique.")
	var initial := Vector2(p1.lane_x, p2.lane_x)
	_key(KEY_D, true)
	_key(KEY_LEFT, true)
	for frame in 40:
		await physics_frame
	var touching := Vector2(p1.lane_x, p2.lane_x)
	_check(touching.x > initial.x and touching.y < initial.y and touching.x < touching.y,
		"Les bus se rapprochent sous les commandes des deux joueurs et restent chacun de leur côté.")
	var sparks := false
	for frame in 20:
		await physics_frame
		var burst: MultiMeshInstance3D = road._effects._contact_sparks
		sparks = sparks or (burst != null and burst.visible and burst.multimesh.visible_instance_count > 0)
	_check(sparks and Vector2(p1.lane_x, p2.lane_x).is_equal_approx(touching),
		"Deux commandes opposées de force égale produisent des étincelles sans déplacer les bus.")
	_key(KEY_LEFT, false)
	for frame in 12:
		await physics_frame
	_key(KEY_D, false)
	_check((p2.lane_x - touching.y) * Run.LANE_WIDTH > 0.30 and p1.lane_x < p2.lane_x
		and p1.health == Run.MAX_HEALTH and p2.health == Run.MAX_HEALTH,
		"Le braquage maintenu pousse visiblement le bus partenaire sans lui retirer de cœur.")
	var partner_lane := p2.lane_x
	_key(KEY_RIGHT, true)
	_key(KEY_UP, true)
	for frame in 30:
		await physics_frame
	_key(KEY_RIGHT, false)
	_key(KEY_UP, false)
	_check(p2.lane_x > partner_lane and p2.depth_offset > 2.0 and p1.depth_offset == 0.0,
		"Les flèches droite et haut déplacent le second bus sans avancer le premier.")
	var advanced_depth := p2.depth_offset
	_key(KEY_DOWN, true)
	for frame in 10:
		await physics_frame
	_key(KEY_DOWN, false)
	_check(p2.depth_offset < advanced_depth and p1.depth_offset == 0.0,
		"La flèche bas recule uniquement le second bus.")
	var partner_depth := p2.depth_offset
	_key(KEY_Z, true)
	for frame in 30:
		await physics_frame
	_key(KEY_Z, false)
	_check(p1.depth_offset > 2.0 and is_equal_approx(p2.depth_offset, partner_depth) and p1.road_z > p2.road_z,
		"La commande de profondeur de J1 avance uniquement son bus.")
	_check(p1.target_speed == Run.INITIAL_TARGET_SPEED and p1.target_speed == p2.target_speed,
		"La consigne reste stable avant la butée.")
	_key(KEY_S, true)
	for frame in 45:
		await physics_frame
	_key(KEY_S, false)
	_check(is_equal_approx(p1.course_z(), p2.course_z()) and is_equal_approx(p1.speed, p2.speed),
		"Les deux bus doivent partager l’avancement de la route et la vitesse.")
	_check(p1.target_speed < Run.INITIAL_TARGET_SPEED, "Le ralentissement de J1 doit modifier l’allure commune.")
	_verify_shared_rocket(game, p1, p2)
	_verify_coop_bumper(game, p1, p2)
	_verify_revival(game, p1, p2)
	game._pause()
	_check(session.paused, "La pause doit suspendre toute la course.")
	game._request_finish()
	for frame in 300:
		await physics_frame
		if session.finished:
			break
	_check(session.finished and game._coop_score_queue.size() == 2, "Les deux scores doivent être proposés à la signature.")
	game._on_primary()
	_check(session.race == null and menu.visible, "Rejouer doit revenir au catalogue coop.")
	game._back_from_coop()
	game._back_from_coop()
	_check(game.get_node("%Coop").visible and not menu.visible, "Retour doit restaurer l’accueil de l’arcade.")
	root.remove_child(game)
	game.free()
	await create_timer(0.35).timeout
	DirAccess.remove_absolute(path)
	if _failures == 0:
		print("Scène coop vérifiée : catalogue, conduite, fusée et pare-choc des deux pilotes, retour au quai et résultats.")
	quit(0 if _failures == 0 else 1)


func _verify_shared_rocket(game: Node, driver: Run, partner: Run) -> void:
	const STEP := 1.0 / 60.0
	var meter := game.get_node("%Speed")
	var audio := game.get_node("Audio")
	driver.objects.clear()
	driver.traffic.clear()
	for pilot: Run in [driver, partner]:
		game.get_node("%Notice").reset_notices()
		driver._add_object(pilot.lane_x, pilot.road_z - driver.road_z + 1.0, "rocket")
		game._physics_process(STEP)
		_check(pilot.rocket_remaining > 0.0 and pilot.teammate().rocket_remaining == 0.0,
			"J%d ramasse la fusée sur sa voie." % (pilot.player_index + 1))
		_check(meter._rocket_active and audio.rocket.playing and audio.motor.playing,
			"La fusée de J%d allume le compteur et déclenche la propulsion sonore commune." % (pilot.player_index + 1))
		_check(game.get_node("%Notice").text.begins_with("J%d · Fusée" % (pilot.player_index + 1)),
			"Le HUD identifie le joueur qui ramasse la fusée.")
		pilot.rocket_remaining = 0.0
		game._physics_process(STEP)
		_check(not meter._rocket_active and not audio.rocket.playing,
			"La fin de la fusée coupe ses effets communs.")


func _verify_coop_bumper(game: Node, driver: Run, partner: Run) -> void:
	const STEP := 1.0 / 60.0
	var notice := game.get_node("%Notice")
	for pilot: Run in [driver, partner]:
		driver._add_object(pilot.lane_x, pilot.road_z - driver.road_z + 1.0, "bumper")
		game._physics_process(STEP)
		var combo := pilot.combo_hundredths
		var other: Run = pilot.teammate()
		var other_protection := other.bumper_health
		notice.reset_notices()
		driver._add_object(pilot.lane_x, pilot.road_z - driver.road_z + 1.0, "barrier")
		game._physics_process(STEP)
		_check(pilot.bumper_health == 0.75 and other.bumper_health == other_protection
			and pilot.health == Run.MAX_HEALTH and pilot.combo_hundredths == combo,
			"Le pare-choc de J%d absorbe sa collision sans transférer les dégâts ni supprimer son combo." % (pilot.player_index + 1))
		_check(notice.text == "J%d · Barrière · Pare-choc touché" % (pilot.player_index + 1),
			"Le HUD affiche quel pare-choc a absorbé le choc.")
		pilot.bumper_health = 0.0


func _verify_revival(game: Node, survivor: Run, destroyed: Run) -> void:
	const STEP := 1.0 / 60.0
	var approach := Run.Road.stop_z(survivor.lap) - 65.0
	for player: Run in [survivor, destroyed]:
		player.road_z = approach
		player.depth_offset = 0.0
		player.world_heading = atan(Run.road_slope(approach))
		player.heading = 0.0
		player.speed = Run.INITIAL_TARGET_SPEED
		player.target_speed = Run.INITIAL_TARGET_SPEED
	survivor.objects.clear()
	survivor._traffic.vehicles.clear()
	survivor._next_wave = approach + 400.0
	survivor._traffic._next_spawn = approach + 400.0
	survivor.health = 1.25
	destroyed.health = 1.0
	destroyed._hit_traffic("bus", 1.0)
	var road := game.get_node("Road")
	var hud := game.get_node("%CoopHUD")
	game._physics_process(STEP)
	_check(hud._effects[destroyed.player_index].text == "Retour au prochain quai desservi",
		"Le joueur détruit est informé qu'il peut revenir au quai.")

	_key(KEY_S, true)
	game._physics_process(STEP)
	_key(KEY_S, false)
	for frame in 600:
		if destroyed.phase == "respawning":
			break
		game._physics_process(STEP)
	_check(destroyed.phase == "respawning" and survivor.phase == "boarding",
		"La réapparition commence à l'arrivée du survivant au quai.")
	if destroyed.phase != "respawning":
		return

	var camera: Camera3D = road._stage.camera
	var model: Node3D = road._partner_stage.coach
	_check(road._partner_stage.visible and camera.is_position_behind(model.global_position + Vector3.UP),
		"Le modèle du bus réapparaît derrière la caméra.")
	_check(hud._effects[destroyed.player_index].text == "Retour en cours…",
		"Le HUD annonce la manœuvre de réapparition.")

	var entered_view := false
	for frame in 300:
		game._physics_process(STEP)
		entered_view = entered_view or camera.is_position_in_frustum(model.global_position + Vector3.UP)
		if destroyed.phase != "respawning":
			break
	_check(entered_view and absf(destroyed.road_z - survivor.road_z) < 0.25
		and absf(destroyed.lane_x - survivor.lane_x) > 0.65,
		"Le bus entre dans le cadre et se gare à côté du survivant.")

	for frame in 360:
		if survivor.phase == "driving" and destroyed.phase == "driving":
			break
		game._physics_process(STEP)
	_check(survivor.phase == "driving" and destroyed.phase == "driving"
		and survivor.health == Run.MAX_HEALTH and destroyed.health == Run.MAX_HEALTH,
		"Les deux joueurs repartent avec tous leurs cœurs.")


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
