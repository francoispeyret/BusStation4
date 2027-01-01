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
	var temp := DirAccess.create_temp("bs4-coop-test-")
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	await process_frame
	_check(game.get_node("%Coop").visible, "L’accès coop doit être visible à l’accueil.")
	var style := Vector3i(27, 8, 6)
	var lagon := Vector3i(12, 5, 9)
	var options := game.get_node("%CabinetOptions")
	var ranks := {"capacity": 2, "swap": 1, "direct": 1, "dodge": 5}
	options.set_coach_style("alpin", style)
	options.set_coach_style("lagon", lagon)
	options._store.values.talent_ranks = ranks
	game.get_node("%Coop").pressed.emit()
	var menu: Node = game.coop.menu
	menu.find_child(Session.KEYBOARD, true, false).pressed.emit()
	var action1 := menu.find_child("ActionJ1", true, false) as Button
	var action2 := menu.find_child("ActionJ2", true, false) as Button
	var session: Session = game.coop.session
	var catalogue: Control = menu._catalogue
	_check(catalogue._player_panels[0]._preview._style == style
		and catalogue._player_panels[1]._preview._style == Vector3i.ZERO
		and catalogue._tiles[1]._preview._style == lagon, "Le catalogue garde les livrées propres au profil de J1.")
	catalogue._set_mouse_player(1)
	_check(catalogue._tiles[1]._preview._style == Vector3i.ZERO, "Le second pilote choisit parmi les bus d’origine.")
	catalogue._set_mouse_player(0)
	await _verify_guidance(menu, session, options.coach_styles)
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
	_check(road._stage.daylight == road._partner_stage.daylight and road._stage._contact.visible
		and road._partner_stage._contact.visible and road._partner_stage._contact != road._stage._contact,
		"Les bus partagent le ciel et ont chacun leur ombre de contact.")
	var p1: Run = session.race.players[0]
	var p2: Run = session.race.players[1]
	_check(p1.phase == "starting" and p2.phase == "starting", "Les deux bus jouent la cinématique de départ.")
	for frame in ceili(Run.INTRO_SECONDS * Engine.physics_ticks_per_second) + 2:
		if p1.phase != "starting":
			break
		await physics_frame
	_check(p1.phase == "driving" and p2.phase == "driving" and p2.intro_progress == 1.0,
		"Les deux joueurs prennent le volant à la fin de la cinématique.")
	_check(road._stage._style == style and road._partner_stage._style == Vector3i.ZERO,
		"La livrée est celle du profil local.")
	road.set_partner(p2, "lagon", 1)
	_check(road._stage._style == Vector3i.ZERO and road._partner_stage._style == lagon,
		"Sur le poste de l’invité LAN, seul le bus de J2 reçoit sa livrée.")
	road.set_partner(p2, "lagon", 0)
	# Simuler les deux permutations de caméra sans avancer la simulation.
	for target in [1, 0]:
		session.race._driver_index = target
		game.coop.sync_camera()
		var local: Node3D = road._partner_stage if target else road._stage
		var other: Node3D = road._stage if target else road._partner_stage
		_check(local.coach_id == "alpin" and local._style == style and other._style == Vector3i.ZERO,
			"La livrée de J1 suit son bus lors d’un changement de pilote suivi.")
	# Les contacts contrôlés ci-dessous utilisent les objets ajoutés par le test.
	p1.objects.clear()
	p1.traffic.clear()
	p1.spawns._next_road_item_z = INF
	p1._traffic._next_spawn = INF
	_verify_keypad(game)
	_key(KEY_L, true)
	_key(KEY_L, false)
	for frame in roundi(Run.DODGE_SECONDS * Engine.physics_ticks_per_second):
		game._physics_process(1.0 / Engine.physics_ticks_per_second)
	_check(is_equal_approx(p2.lane_x, 2.0) and p1.lane_x < -0.9, "L envoie seulement J2 sur la cinquième voie.")
	_key(KEY_J, true)
	_key(KEY_J, false)
	for frame in roundi(Run.DODGE_SECONDS * Engine.physics_ticks_per_second):
		game._physics_process(1.0 / Engine.physics_ticks_per_second)
	_check(is_equal_approx(p2.lane_x, 1.1) and p1.lane_x < -0.9, "La seconde esquive de J2 couvre 0,9 voie.")
	_verify_shared_camera(game, p1, p2)
	await _verify_health_hud(game, p1, p2)
	_check(p1.talent_ranks == ranks and p2.talent_ranks == ranks, "Talents du profil actif pour les deux pilotes")
	for pilot: Run in [p1, p2]:
		pilot.store_spell("magnet")
		pilot.store_spell("jump")
	_key(KEY_BACKSPACE, true)
	_key(KEY_BACKSPACE, false)
	_key(KEY_2, true)
	_key(KEY_2, false)
	_check(p1.spell_queue == ["magnet"] and p2.spell_queue == ["jump", "magnet"], "Raccourcis distincts J1 et J2")
	for pilot: Run in [p1, p2]:
		pilot.jumps.reset()
		pilot.spells.clear()
	_verify_spell_controls(game, p1, p2)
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
	_key(KEY_Z, true, KEY_W)
	for frame in 30:
		await physics_frame
	_key(KEY_Z, false, KEY_W)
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
	_verify_boss_dialogue(game, session)
	game._pause()
	_check(session.paused, "La pause doit suspendre toute la course.")
	_check(game.get_node("%SaveRun").is_visible_in_tree(), "La pause propose la sauvegarde en coop locale.")
	_check(game.get_node("%HelpKeys").is_visible_in_tree() and game.get_node("%Quit").is_visible_in_tree()
		and not game.get_node("%More").is_visible_in_tree() and not game.get_node("%CommandsButton").is_visible_in_tree()
		and not game.get_node("%Scores").is_visible_in_tree() and not game.get_node("%Credits").is_visible_in_tree(),
		"La pause coop propose directement Aide et Quitter")
	game.menu.show_credits()
	_check(session.paused and not game.has_node("%TrailerButton"), "Les crédits gardent la coop en pause.")
	game._request_finish()
	_check(road.visible and not game.get_node("%Menu").visible, "La reprise retrouve la route partagée.")
	for frame in 300:
		await physics_frame
		if session.finished:
			break
	_check(session.finished and game.scores.pending_players.size() == 2, "Les deux scores doivent être proposés à la signature.")
	var initials: LineEdit = game.get_node("%Initials")
	_check(game.get_node("%Menu/Layout/Dimmer").is_visible_in_tree()
		and game.get_node("%More").is_visible_in_tree() and game.get_node("%CommandsButton").is_visible_in_tree()
		and "Difficulté %d %%" % session.race.camera_run().difficulty_percent in game.get_node("%Summary").text,
		"Le bilan coop reprend les actions et la difficulté finale du bilan solo.")
	for player in [1, 2]:
		_check(initials.placeholder_text == "J%d" % player and initials.accessibility_name == "Initiales du joueur %d" % player,
			"La signature identifie le joueur %d." % player)
		initials.text = "ABC" if player == 1 else "DEF"
		game.get_node("%SaveScore").pressed.emit()
	_check(game.saved and game.get_node("%CabinetOptions/ScoresPanel").visible, "Les deux scores sont signés.")
	game.get_node("%PanelBack").pressed.emit()
	game._on_primary()
	_check(session.race == null and menu.visible, "Rejouer doit revenir au catalogue coop.")
	game.coop.back()
	game.coop.back()
	_check(game.get_node("%Coop").visible and not menu.visible, "Retour doit restaurer l’accueil de l’arcade.")
	_check(initials.placeholder_text == "ABC" and initials.accessibility_name == "Tes trois initiales",
		"Le retour au solo retire les indications de signature coop.")
	await _verify_solo_spell_controls(game)
	root.remove_child(game)
	game.free()
	await preload("support/audio_cleanup.gd").drain(self)
	if _failures == 0:
		print("Scène coop vérifiée : catalogue, cadrage partagé, PV, conduite, bonus, retour au quai et résultats.")
	quit(0 if _failures == 0 else 1)


func _verify_guidance(menu: Control, session: Session, styles: Dictionary) -> void:
	await process_frame
	var first := menu.find_child("GuidageJ1", true, false) as Button
	var second := menu.find_child("GuidageJ2", true, false) as Button
	_check(not first.button_pressed and not second.button_pressed and first.icon is DPITexture,
		"Les deux antennes sont éteintes à l’entrée du salon.")
	for button in [first, second]:
		var header: Control = button.get_parent()
		_check(header.get_global_rect().encloses(button.get_global_rect())
			and header.get_child(0).get_global_rect().end.x < button.global_position.x,
			"Chaque antenne est à côté du nom de son pilote.")
	_key(KEY_E, true, KEY_E)
	_key(KEY_E, false, KEY_E)
	_check(first.button_pressed and not second.button_pressed and session.players[0].guidance
		and not session.players[0].confirmed, "Le drift de J1 règle uniquement son guidage avant le départ.")
	_key(KEY_KP_7, true)
	_key(KEY_KP_7, false)
	_check(first.button_pressed and second.button_pressed and session.players[1].guidance,
		"Le pavé numérique règle le guidage de J2.")
	menu.show_catalogue(Session.JOIN, [1], session.unlocked, session.players, [], "", styles)
	var panels: Array = menu._catalogue._player_panels
	_check(panels[0]._preview._style == Vector3i.ZERO and panels[1]._preview._style == styles.lagon,
		"Rejoindre un salon attribue les livrées locales à J2.")
	_check(first.disabled and first.button_pressed and not second.disabled, "L’antenne distante reste visible en lecture seule.")
	menu.show_catalogue(Session.KEYBOARD, [0, 1], session.unlocked, session.players, [], "", styles)
	first.button_pressed = false
	second.button_pressed = false
	_check(session.players.all(func(p): return not p.guidance and not p.ready),
		"Chaque pilote peut éteindre son antenne sans valider le départ.")


func _verify_keypad(game: Node) -> void:
	var first = game.coop.drivers[0]
	var second = game.coop.drivers[1]
	var expected := {
		KEY_KP_4: Vector4(-1, 0, 0, 0),
		KEY_KP_6: Vector4(1, 0, 0, 0),
		KEY_KP_5: Vector4(0, 0, -1, 1),
		KEY_KP_8: Vector4(0, 0, 1, 0),
	}
	for key: Key in expected:
		_key(key, true)
		_check(first.sample(true) == Vector4.ZERO and second.sample(true) == expected[key],
			"%s déplace seulement J2." % OS.get_keycode_string(key))
		_key(key, false)
		_check(second.sample(true) == Vector4.ZERO, "Relâcher le pavé numérique arrête la commande de J2.")
	for key: Key in [KEY_KP_7, KEY_KP_9]:
		_key(key, true)
		_key(key, false)
		var direction := -1 if key == KEY_KP_7 else 1
		_check(first.consume_dodge_request() == 0 and second.consume_dodge_request() == direction,
			"%s fait esquiver seulement J2." % OS.get_keycode_string(key))
	_key(KEY_LEFT, true)
	_key(KEY_KP_4, true)
	_key(KEY_LEFT, false)
	_check(second.sample(true).x == -1.0, "Pavé 4 maintient le braquage de J2 après relâchement de la flèche.")
	_key(KEY_KP_4, false)
	_check(second.sample(true).x == 0.0, "Relâcher la dernière touche libère le braquage de J2.")


func _verify_spell_controls(game: Node, first: Run, second: Run) -> void:
	first.spell_queue.append("balloon")
	second.spell_queue.append("balloon")
	game._render_coop_race(0.0)
	var road := game.get_node("Road")
	var camera: Camera3D = road._stage.camera
	for stage: Node3D in [road._stage, road._partner_stage]:
		var icon: MeshInstance3D = stage._spell_stack._icons[0]
		var centre := icon.global_transform * icon.mesh.get_aabb().get_center()
		var label: Label3D = road._partner_label if stage.partner_view else road._driver_label
		_check(icon.is_visible_in_tree() and camera.unproject_position(label.global_position).y
			< camera.unproject_position(centre + Vector3.UP).y,
			"Le repère %s laisse le premier sort visible sur le toit." % label.text)
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	game._physics_process(1.0 / Engine.physics_ticks_per_second)
	_check(first.balloon_elapsed >= 0.0 and second.balloon_elapsed < 0.0 and not game.coop.session.paused,
		"Espace active le pouvoir de J1 en laissant J2 et la pause indépendants.")
	_key(KEY_0, true)
	_key(KEY_0, false)
	game._physics_process(1.0 / Engine.physics_ticks_per_second)
	_check(second.balloon_elapsed >= 0.0, "0 active le pouvoir de J2.")
	first.spells.clear()
	second.spells.clear()
	for player in [first, second]:
		player.store_spell("magnet")
		player.store_spell("magnet")
	for key: Key in [KEY_SPACE, KEY_0, KEY_SPACE, KEY_0]:
		_key(key, true)
		_key(key, false)
	for remaining in [1, 0]:
		game._physics_process(1.0 / Engine.physics_ticks_per_second)
		_check(first.spell_queue.size() == remaining and second.spell_queue.size() == remaining,
			"Deux frappes par joueur avant le même pas lancent les deux aimants sur deux pas successifs.")
	first.spells.clear()
	second.spells.clear()
	game._render_coop_race(0.0)


func _verify_solo_spell_controls(game: Node) -> void:
	game.get_node("%Primary").pressed.emit()
	var state: Run = game.run
	for frame in ceili(Run.INTRO_SECONDS * Engine.physics_ticks_per_second) + 2:
		if state.phase != "starting":
			break
		await physics_frame
	var step := 1.0 / Engine.physics_ticks_per_second
	state.spell_queue.append("balloon")
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	game._physics_process(step)
	_check(state.balloon_elapsed >= 0.0 and game.get_node("%HUD").visible,
		"En solo, Espace lance le pouvoir et laisse la course active.")
	state.spells.clear()
	state.spell_queue.append("balloon")
	_press_pad_button(0, JOY_BUTTON_A)
	game._physics_process(step)
	_check(state.balloon_elapsed >= 0.0, "Le bouton d’action principal lance le pouvoir en solo.")


func _verify_shared_camera(game: Node, first: Run, second: Run) -> void:
	var road := game.get_node("Road")
	var camera: Camera3D = road._stage.camera
	var screen_height := camera.get_viewport().get_visible_rect().size.y
	var course_z := first.course_z()
	var limit := Run.MAX_DEPTH_OFFSET
	var rear_framing := Vector2.ZERO
	first.scoring.reward("dodge", 10)
	second.scoring.reward("dodge", 10, 0, 2)
	var gains := game.get_node("%ScoreGains")
	_check(gains.get_child_count() == 2 and gains.get_child(0).total == 10 and gains.get_child(1).total == 20,
		"Les deux pilotes voient leurs gains d’esquive simultanés.")
	for offsets: Vector2 in [Vector2.ZERO, Vector2(limit, limit), Vector2(limit, 0), Vector2(0, limit)]:
		first.depth_offset = offsets.x
		second.depth_offset = offsets.y
		first.road_z = first._road_z_at_course(course_z)
		second.road_z = second._road_z_at_course(course_z)
		game._render_coop_race(0.0)
		var first_centre: Vector3 = road._stage.coach.global_position + Vector3.UP * 1.5
		var second_centre: Vector3 = road._partner_stage.coach.global_position + Vector3.UP * 1.5
		_check(road._partner_stage.visible and camera.is_position_in_frustum(first_centre)
			and camera.is_position_in_frustum(second_centre), "Les deux bus restent visibles aux butées %s." % offsets)
		var framing := Vector2(camera.unproject_position(first_centre).y,
			camera.unproject_position(second_centre).y) / screen_height
		if gains.get_child_count() == 2:
			var left: Rect2 = gains.get_child(0).bounds
			var right: Rect2 = gains.get_child(1).bounds
			_check(left.end.x < camera.unproject_position(first_centre).x and right.position.x > camera.unproject_position(second_centre).x
				and absf(left.get_center().y / screen_height - framing.x) < 0.1
				and absf(right.get_center().y / screen_height - framing.y) < 0.1,
				"Chaque gain reste à l’extérieur du bon bus quelle que soit sa profondeur (%s)." % offsets)
		if offsets == Vector2.ZERO:
			rear_framing = framing
		elif offsets.x == offsets.y:
			_check((framing - rear_framing).length() < 0.07 and minf(framing.x, framing.y) > 0.6,
				"Côte à côte en butée avant, les bus retrouvent leur cadrage en bas de l’écran (%s)." % framing)
			var driving_camera := camera.position
			first.phase = "pulling_in"
			second.phase = "pulling_in"
			game._render_coop_race(0.0)
			_check(camera.position.is_equal_approx(driving_camera),
				"La caméra garde son cadrage au déclenchement de l’arrêt au quai en butée avant.")
			first.phase = "driving"
			second.phase = "driving"
		else:
			var rear := framing.x if offsets.x == 0.0 else framing.y
			var front := framing.y if offsets.x == 0.0 else framing.x
			_check(rear > 0.6 and rear - front > 0.15,
				"Le bus en retrait reste en bas et le bus de tête reste devant (%s)." % framing)
	first.depth_offset = 0.0
	second.depth_offset = 0.0
	first.road_z = course_z
	second.road_z = course_z
	game._render_coop_race(0.0)


func _verify_health_hud(game: Node, first: Run, second: Run) -> void:
	var original_size := root.size
	var was_processing := game.is_physics_processing()
	game.set_physics_process(false)
	var hud: Control = game.get_node("%HUD")
	var coop := game.get_node("%CoopHUD")
	var speed: Control = game.get_node("%Speed")
	var left: Control = coop._lives[0]
	var right: Control = coop._lives[1]
	var left_score: Label = coop._scores[0]
	var right_score: Label = coop._scores[1]
	var readings: Control = game.get_node("%Readings")
	_check(readings.accessibility_name.begins_with("Tour 01/9") and "Difficulté 10 % · 0 boss sur 3" in readings.accessibility_name,
		"Le compteur commun reprend les neuf tours et les trois boss de la démo.")
	_check(left.coop and right.coop and not game.get_node("%Status").visible,
		"La coop affiche ses deux jauges et masque la jauge solo.")
	_check(_has_no_health_panel(left, coop) and _has_no_health_panel(right, coop),
		"Les cœurs coop s’affichent directement sur la route sans panneau.")

	for window_size in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(660, 720)]:
		root.size = window_size
		await process_frame
		var bounds := hud.get_global_rect()
		var center := bounds.get_center()
		game._refresh_hud(first, 0.0)
		var dial := speed.get_global_rect()
		_check(speed.is_visible_in_tree() and absf(dial.get_center().x - center.x) < 1.0
			and not coop._effects[0].get_global_rect().intersects(dial)
			and not coop._effects[1].get_global_rect().intersects(dial), "Les messages de chaque pilote dégagent le cadran commun")
		var left_slots := _heart_slots(left)
		var right_slots := _heart_slots(right)
		var left_score_rect := left_score.get_global_rect()
		var right_score_rect := right_score.get_global_rect()
		_check(left.is_visible_in_tree() and right.is_visible_in_tree()
			and bounds.encloses(left_slots) and bounds.encloses(right_slots)
			and left_slots.end.x < center.x and right_slots.position.x > center.x,
			"J1 et J2 occupent des côtés distincts du centre à %s." % window_size)
		_check(absf((left_slots.get_center().x + right_slots.get_center().x) * 0.5 - center.x) <= 1.0
			and is_equal_approx(left_slots.end.y, right_slots.end.y)
			and left_slots.end.y > bounds.end.y - bounds.size.y * 0.1,
			"Les deux groupes de cœurs restent alignés en bas au centre à %s." % window_size)
		_check(left_score.is_visible_in_tree() and right_score.is_visible_in_tree()
			and left_score_rect.end.y <= left_slots.position.y and right_score_rect.end.y <= right_slots.position.y
			and left_score_rect.end.x < center.x and right_score_rect.position.x > center.x
			and left_score_rect.end.y < center.y and right_score_rect.end.y < center.y,
			"Le score de chaque joueur s’affiche dans le coin supérieur du même côté à %s." % window_size)
		first.bumper_health = 1.0
		coop.show_driver(0, first, "1 234 567", "Arrêt demandé · Manœuvre automatique", 0.0, true)
		coop.show_driver(1, second, "120", "", 0.0, true)
		await process_frame
		_check(left_slots.is_equal_approx(_heart_slots(left)) and right_slots.is_equal_approx(_heart_slots(right))
			and left_score_rect.is_equal_approx(left_score.get_global_rect())
			and right_score_rect.is_equal_approx(right_score.get_global_rect())
			and left_score.text.contains("1 234 567") and left.get("_bumper") == 1.0,
			"Le pare-choc de J1 s’affiche et les cœurs restent alignés quand le score et le message changent à %s." % window_size)
		first.bumper_health = 0.0
		second.bumper_health = 1.0
		coop.show_driver(0, first, "100", "", 0.0, true)
		coop.show_driver(1, second, "120", "Retour au prochain quai desservi", 0.0, true)
		await process_frame
		_check(left_slots.is_equal_approx(_heart_slots(left)) and right_slots.is_equal_approx(_heart_slots(right))
			and left_score_rect.is_equal_approx(left_score.get_global_rect())
			and right_score_rect.is_equal_approx(right_score.get_global_rect())
			and right.get("_bumper") == 1.0,
			"Le pare-choc et les messages de J2 laissent les cœurs et les scores en place à %s." % window_size)
		second.bumper_health = 0.0
		game._refresh_hud(first, 0.0)
	root.size = original_size
	await process_frame
	game.set_physics_process(was_processing)


func _heart_slots(gauge: Control) -> Rect2:
	return gauge.get_global_rect()


func _has_no_health_panel(gauge: Control, hud: Control) -> bool:
	var node := gauge.get_parent()
	while node != null and node != hud:
		if node is PanelContainer:
			return false
		node = node.get_parent()
	return node == hud


func _verify_shared_rocket(game: Node, driver: Run, partner: Run) -> void:
	const STEP := 1.0 / 60.0
	var audio := game.get_node("Audio")
	driver.objects.clear()
	driver.traffic.clear()
	for pilot: Run in [driver, partner]:
		game.get_node("%Notice").reset_notices()
		driver.spawns.add_object(pilot.lane_x, pilot.road_z - driver.road_z + 1.0, "rocket")
		game._physics_process(STEP)
		_check(not driver.shared_rocket_active() and not audio.rocket.playing and pilot.release_spell(),
			"J%d garde la fusée en réserve jusqu’à l’appui." % (pilot.player_index + 1))
		game._physics_process(STEP)
		_check(pilot.rocket_remaining > 0.0 and pilot.teammate().rocket_remaining == 0.0,
			"J%d ramasse la fusée sur sa voie." % (pilot.player_index + 1))
		_check(driver.shared_rocket_active() and audio.rocket.playing and audio.motor.playing,
			"La fusée de J%d déclenche la propulsion sonore commune." % (pilot.player_index + 1))
		_check(game.get_node("%Notice").text.begins_with("J%d · Fusée" % (pilot.player_index + 1)),
			"Le HUD identifie le joueur qui ramasse la fusée.")
		pilot.rocket_remaining = 0.0
		game._physics_process(STEP)
		_check(not driver.shared_rocket_active() and not audio.rocket.playing,
			"La fin de la fusée coupe ses effets communs.")


func _verify_coop_bumper(game: Node, driver: Run, partner: Run) -> void:
	const STEP := 1.0 / 60.0
	var notice := game.get_node("%Notice")
	for pilot: Run in [driver, partner]:
		driver.spawns.add_object(pilot.lane_x, pilot.road_z - driver.road_z + 1.0, "bumper")
		game._physics_process(STEP)
		var combo := pilot.combo_hundredths
		var other: Run = pilot.teammate()
		var other_protection := other.bumper_health
		notice.reset_notices()
		driver.spawns.add_object(pilot.lane_x, pilot.road_z - driver.road_z + 1.0, "barrier")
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
	survivor.spawns._next_road_item_z = approach + 400.0
	survivor._traffic._next_spawn = approach + 400.0
	survivor.health = 1.25
	destroyed.health = 1.0
	destroyed.damage.hit_traffic("bus", 1.0)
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


func _verify_boss_dialogue(game: Node, session: Session) -> void:
	var driver := session.race.camera_run()
	driver.encounters.begin(Run.BOSS_SCHEDULE[Run.TAXI_BOSS_LAP])
	driver.encounters.finish_intro()
	game._physics_process(1.0 / 60.0)
	var message: Label = game.get_node("%BossDialogue/Speech/Contents/Message")
	game.coop.drivers[0].gamepad = 0
	_press_pad_button(1, JOY_BUTTON_A)
	_check(message.visible_characters < message.text.length(),
		"Une manette non attribuée ne peut pas faire avancer le dialogue coop.")
	_press_pad_button(0, JOY_BUTTON_LEFT_SHOULDER)
	_check(game.coop.drivers[0].consume_dodge_request() == 0, "L1 dans le dialogue ne prépare aucune esquive.")
	_check(message.visible_characters == message.text.length() and driver.phase == "boss_dialogue",
		"Un bouton quelconque d’une manette attribuée affiche tout le texte du dialogue coop.")
	_press_pad_button(0, JOY_BUTTON_START)
	_check(not session.paused and session.race.players.all(func(player): return player.phase == "driving"),
		"Start valide le dialogue coop pour les deux joueurs sans mettre la course en pause.")
	game.coop.drivers[0].gamepad = -1


func _press_pad_button(device: int, button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _key(code: Key, pressed: bool, physical := KEY_NONE) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = physical
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
