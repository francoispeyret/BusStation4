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
	var initial: Vector2 = Vector2(p1.lane_x, p2.lane_x)
	_key(KEY_D, true)
	_key(KEY_LEFT, true)
	for frame in 90:
		await physics_frame
		if p1.lane_x > p2.lane_x:
			break
	_key(KEY_D, false)
	_key(KEY_LEFT, false)
	_check(p1.lane_x > initial.x and p2.lane_x < initial.y, "Les deux claviers logiques doivent rester indépendants.")
	_check(p1.lane_x > p2.lane_x and p1.health == Run.MAX_HEALTH and p2.health == Run.MAX_HEALTH,
		"Les bus doivent se traverser sans perdre de cœur.")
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
		print("Scène coop vérifiée : catalogue, départ cinématique, deux claviers logiques, traversée, profondeur, pause et résultats.")
	quit(0 if _failures == 0 else 1)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
