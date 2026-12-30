extends SceneTree

const Alien := preload("res://arcade/bosses/alien.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failures := 0


func _initialize() -> void:
	_check_shared_road()
	_check_removed_objects()
	_check_released_driver()
	_check_shared_toll()
	_check_lighting_handoff()
	_check_manual_steering()
	_check_guidance()
	_check_dodges()
	_check_depth_placement()
	_check_coach_contacts()
	_check_sustained_side_push()
	_check_shared_controls()
	_check_shared_shoulder_speed()
	_check_shared_rocket_on_shoulder()
	_check_stop_respawn()
	_check_shared_boss()
	_check_boss_attack_targets()
	_check_reproducibility()
	if _failures == 0:
		print("Coop arcade : conduite, contacts, retour au quai, boss partagés et cibles alternées.")
	quit(_failures)


func _check_shared_road() -> void:
	var coop := CoopRun.new()
	coop.start(47)
	var first := coop.players[0]
	var second := coop.players[1]
	_check(first.lanes == [-2, -1, 0, 1, 2] and Run.new().lanes == [-1, 0, 1],
		"Le nombre de voies dépend du mode de jeu.")
	_check(first.lane_x == -1.0 and second.lane_x == 1.0, "Les deux bus démarrent côte à côte.")
	first.objects.clear()
	first._traffic.vehicles.clear()
	first.spawns._next_road_item_z = 410.0
	first._traffic._next_spawn = 410.0
	_place(first, 1.0, 0.0)
	_place(second, 1.0, 2.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.health == 3.0 and second.health == 3.0 and is_equal_approx(first.road_z, second.road_z),
		"Les bus peuvent rouler côte à côte sans perdre de cœurs.")
	_check(second.shoulder_contact == 0.0, "La cinquième voie fait partie de la chaussée.")
	_place(first, 10.0, 2.0)
	_place(second, 10.0, -2.0)
	first.spawns.add_object(-2.0, 1.0, "ticket")
	_check(is_equal_approx(second.objects[0].z, 1.0), "Le même objet a une position commune aux joueurs.")
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.score < 100 and second.score >= 120 and first.objects.is_empty(),
		"Le passager ramasse le bonus une seule fois dans le monde partagé.")
	first.spawns.add_object(-2.0, 3.0, "pothole")
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.health == 2.75 and first.health == 3.0, "Les dégâts du nid-de-poule touchent le bon joueur.")
	_place(first, second.road_z, -2.0)
	_place(second, second.road_z, 0.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.health == 2.75, "Un obstacle persistant peut atteindre les deux joueurs.")
	_place(first, 10.0, -2.0)
	_place(second, 10.0, 2.0, Run.MAX_DEPTH_OFFSET)
	first._traffic.add_vehicle("car", -1, 2.0, second.road_z - first.road_z + 3.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.health == 2.25 and first.health == 2.75 and first.traffic[0].has("impact"),
		"Le trafic partagé percute le second bus placé en profondeur.")
	first.spawns.add_object(0.0, 100.0, "cone")
	var last_object: Dictionary = first.objects.back()
	var absolute_z: float = first.road_z + last_object.z
	first.health = 0.0
	first.end_run()
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.world_driver() == second and not second.finished and not coop.is_finished(),
		"Le survivant poursuit une partie après l’arrêt du premier bus.")
	_check(is_equal_approx(second.road_z + last_object.z, absolute_z),
		"Le changement de pilote du monde conserve la position absolue des obstacles.")


func _check_removed_objects() -> void:
	var coop := CoopRun.new()
	coop.start(47)
	var first := coop.players[0]
	var second := coop.players[1]
	first.objects.clear()
	first.spawns.add_object(-1, 2.0, "cone")
	first.spawns.add_object(1, -10.0, "cone")
	for item in first.objects:
		first.contacts.mark_passed(item)
		second.contacts.mark_passed(item)
	second.contacts.clear_landing_zone()
	_check(first.objects.size() == 1 and first.has_passed_object(first.objects[0])
		and first.contacts._passed_objects.size() == 1 and second.contacts._passed_objects == first.contacts._passed_objects,
		"L’atterrissage oublie uniquement les objets retirés pour les deux joueurs.")
	first.encounters.begin(Taxi)
	_check(first.contacts._passed_objects.is_empty() and second.contacts._passed_objects.is_empty(),
		"Le combat libère l’historique des obstacles disparus pour les deux joueurs.")


func _check_released_driver() -> void:
	var coop := CoopRun.new()
	coop.start(47)
	var partner := coop.players[1]
	coop = null
	_check(partner.world_driver() == partner and partner.biome_for_lap(1) == "hills"
		and partner.giant_for_lap(1).get("id") == "ram",
		"Le partenaire peut encore interroger le parcours après la libération du pilote.")


func _check_shared_toll() -> void:
	var coop := CoopRun.new()
	coop.start(41)
	var first := coop.players[0]
	var second := coop.players[1]
	var marker := Road.z_for_lap(8)
	first.objects.clear()
	first.spawns._next_road_item_z = INF
	first._traffic._next_spawn = INF
	_place(first, marker - 0.10, -1.0)
	_place(second, marker - 0.10, 1.0, 8.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	var gate := first.toll
	_check(gate != null and gate == second.toll and second.difficulty_percent == 80,
		"Le péage et sa difficulté sont communs aux deux bus.")
	if gate == null:
		return
	var approach := gate.z + Run.Toll.FORK_FROM - 4.0
	_place(first, approach, -1.0)
	_place(second, approach, 1.0, 8.0)
	for _frame in 420:
		var commands: Array[Vector4] = [
			Vector4(-0.4, 0.0, 0.0, 0.0) if not gate.sides.has(0) else Vector4.ZERO,
			Vector4(0.4, 0.0, 0.0, 0.0) if not gate.sides.has(1) else Vector4.ZERO,
		]
		coop.step(1.0 / 60.0, commands)
		if first.road_z > gate.z + 2.0:
			break
	_check(gate.paid and gate.sides == {0: -1, 1: 1} and first.difficulty_percent == 90
		and second.difficulty_percent == 90 and gate.opening(-1, first.time) > 0.99 and gate.opening(1, first.time) > 0.99,
		"Le bus en tête fixe une fois la difficulté alors que les deux barrières peuvent s’ouvrir.")
	_check(first.peak_difficulty == 90 and second.peak_difficulty == 90, "Les deux bus ont le même pic.")
	first.health = 0.0
	first.end_run()
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(coop.camera_run() == second and second.toll == gate and second.difficulty_percent == 90
		and first.peak_difficulty == 90 and second.peak_difficulty == 90,
		"Le changement de pilote du monde conserve le péage déjà payé.")
	_place(second, Road.z_for_lap(Run.ALIEN_BOSS_LAP) - 0.1, 0.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.boss != null and second.boss.id == "alien"
		and first.difficulty_percent == 100 and second.difficulty_percent == 100,
		"Le choix à droite au tour 8 donne 100 % aux deux pilotes à l’arrivée de l’Alien.")


func _check_lighting_handoff() -> void:
	var coop := CoopRun.new()
	coop.start(47)
	var first := coop.players[0]
	var second := coop.players[1]
	first.time = 0.80 * Run.LIGHT_CYCLE_SECONDS - Run.LIGHT_NOON_SECONDS
	second.time = 17.0
	_check(second.period == "Nuit" and is_equal_approx(second.lighting_time(), first.lighting_time()),
		"Les deux joueurs partagent le même cycle lumineux même si leurs animations ont des horloges différentes.")
	var first_time := first.time
	second.set_lighting_hour(22.5)
	var shared_time := first.lighting_time()
	_check(is_equal_approx(first.lighting_hour(), 22.5) and is_equal_approx(second.lighting_hour(), 22.5)
		and is_equal_approx(first.time, first_time) and is_equal_approx(second.time, 17.0),
		"Le réglage de l’heure par le second bus décale seulement l’éclairage commun.")
	first.health = 0.0
	first.end_run()
	var step := 1.0 / 60.0
	coop.step(step, NEUTRAL)
	_check(coop.camera_run() == second and is_equal_approx(second.lighting_time(), shared_time + step)
		and is_equal_approx(second.time, 17.0 + step),
		"Le changement de pilote conserve l’heure du monde et l’horloge des animations du bus.")
	coop.start(47, true)
	for player in coop.players:
		_check(player.period == "Journée" and is_zero_approx(player.time)
			and is_equal_approx(player.lighting_hour(), 12.0),
			"Une nouvelle course coop commence à midi pour les deux joueurs.")


func _check_manual_steering() -> void:
	const STEP := 1.0 / 60.0
	var coop := CoopRun.new()
	coop.start(121)
	var first := coop.players[0]
	var second := coop.players[1]
	first.objects.clear()
	first._traffic.vehicles.clear()
	first.spawns._next_road_item_z = INF
	first._traffic._next_spawn = INF
	_place(first, 45.0, -1.0)
	_place(second, 45.0, 1.0)
	var cap := first.world_heading
	for tick in 60:
		coop.step(STEP, NEUTRAL)
	_check(is_equal_approx(first.world_heading, cap) and is_equal_approx(second.world_heading, cap)
		and first.heading > 0.06 and second.heading > 0.06,
		"Les deux bus gardent leur cap dans une courbe sans braquage.")
	_check(first.lane_x > -0.85 and second.lane_x > 1.15
		and is_equal_approx(second.lane_x - first.lane_x, 2.0),
		"La route se décale sous les deux bus qui roulent en ligne droite.")
	_check(is_equal_approx(first.course_z(), second.course_z()) and first.speed == second.speed,
		"La direction manuelle conserve la progression commune.")
	var commands: Array[Vector4] = [Vector4.ZERO, Vector4(0.35, 0.0, 0.0, 0.0)]
	for tick in 18:
		coop.step(STEP, commands)
	_check(is_equal_approx(first.world_heading, cap) and second.world_heading > cap + 0.025,
		"Le joueur 2 change son cap sans tourner le bus du joueur 1.")


func _check_guidance() -> void:
	for index in 2:
		var coop := CoopRun.new()
		var guided := coop.players[index]
		var manual := coop.players[1 - index]
		guided.guidance_enabled = true
		coop.start(121)
		_place(manual, 45.0, -1.0)
		_place(guided, 45.0, 1.0, 3.0)
		var cap := manual.world_heading
		for tick in 60:
			coop.step(1.0 / 60.0, NEUTRAL)
		_check(is_equal_approx(guided.lane_x, 1.0) and is_zero_approx(guided.heading)
			and manual.lane_x > -0.85 and is_equal_approx(manual.world_heading, cap)
			and is_equal_approx(guided.course_z(), manual.course_z()),
			"Le guidage de J%d laisse son partenaire en conduite manuelle." % (index + 1))
		manual.health = 0.0
		manual.end_run()
		coop.step(0.2, NEUTRAL)
		_check(guided == coop.camera_run() and is_equal_approx(guided.lane_x, 1.0),
			"Le survivant garde son guidage après le relais.")
	var pair := CoopRun.new()
	for player in pair.players:
		player.guidance_enabled = true
	pair.start(121)
	for tick in 45:
		pair.step(1.0 / 60.0, [Vector4(1, 0, 0, 0), Vector4(-1, 0, 0, 0)])
	var gap := (pair.players[1].lane_x - pair.players[0].lane_x) * Run.LANE_WIDTH
	_check(is_equal_approx(gap, pair.players[0].coach_contact_size.x), "Deux bus guidés restent en contact sans se traverser.")


func _check_dodges() -> void:
	var coop := CoopRun.new()
	coop.start(47)
	var first := coop.players[0]
	var second := coop.players[1]
	coop.step(0.15, NEUTRAL, 0, Vector2i(1, -1))
	_check(first.dodging and second.dodging and first.heading > 0.0 and second.heading < 0.0,
		"Les deux pilotes peuvent lancer des esquives opposées au même instant.")
	coop.step(0.15, NEUTRAL)
	_check(not first.dodging and not second.dodging and first.lane_x < second.lane_x
		and (second.lane_x - first.lane_x) * Run.LANE_WIDTH >= first.coach_contact_size.x - 0.001
		and first.health == Run.MAX_HEALTH and second.health == Run.MAX_HEALTH,
		"Le contact interrompt les deux esquives sans traversée ni dégâts.")


func _check_depth_placement() -> void:
	var coop := CoopRun.new()
	coop.start(121)
	var first := coop.players[0]
	var second := coop.players[1]
	first.objects.clear()
	first.spawns._next_road_item_z = 550.0
	first._traffic._next_spawn = 550.0
	_place(first, 10.0, -1.0, 2.0)
	_place(second, 10.0, 1.0, 4.0)
	const STEP := 1.0 / 60.0
	for frame in 16:
		coop.step(STEP, [Vector4(0.0, 0.0, 1.0, 0.0), Vector4(0.0, 0.0, -1.0, 0.0)])
	_check(first.depth_offset > second.depth_offset and first.road_z > second.road_z
		and first.health == 3.0 and second.health == 3.0, "Les bus sur des voies distinctes avancent et reculent indépendamment.")
	_check(first.target_speed == Run.INITIAL_TARGET_SPEED and first.speed == second.speed
		and is_equal_approx(first.course_z(), second.course_z()),
		"Le placement en profondeur reste indépendant de l’allure et de l’avancement communs.")

	_place(first, 10.0, -1.0, Run.MAX_DEPTH_OFFSET)
	_place(second, 10.0, 1.0)
	coop.step(STEP, [Vector4(0.0, 0.0, 1.0, 0.0), Vector4(0.0, 0.0, -1.0, 0.0)])
	_check(first.target_speed == Run.INITIAL_TARGET_SPEED and first.target_speed == second.target_speed,
		"Les commandes opposées aux deux butées s’annulent.")


func _check_coach_contacts() -> void:
	const STEP := 1.0 / 60.0
	var coop := CoopRun.new()
	var first := coop.players[0]
	var second := coop.players[1]
	var half_gap := Run.BUS_HALF_WIDTH / Road.LANE_WIDTH
	var events: Array[String] = []
	first.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	_prepare_contact_case(coop, -half_gap, half_gap)
	first.world_heading += 0.06
	coop.step(STEP, [Vector4(0.25, 0.0, 0.0, 0.0), Vector4.ZERO])
	var gentle_push := second.lane_x - half_gap
	_check(gentle_push > 0.0 and first.lane_x > -half_gap and events == ["coop_bus_contact"],
		"Une poussée analogique faible déplace les deux bus et déclenche un bruit léger.")

	events.clear()
	_prepare_contact_case(coop, -half_gap, half_gap)
	first.world_heading += 0.40
	coop.step(STEP, [Vector4(1.0, 0.0, 0.0, 0.0), Vector4.ZERO])
	_check(second.lane_x - half_gap > 4.0 * gentle_push and second.lane_x - first.lane_x > 2.0 * half_gap
		and events == ["coop_bus_impact"],
		"Une arrivée latérale rapide donne un choc plus marqué et un bruit distinct.")
	_check(first.impacts.size() == 1 and first.impacts[0].type == "coop_bump"
		and first.impacts[0].height == 0.0 and first.impacts[0].strength >= 0.75
		and first.health == Run.MAX_HEALTH and second.health == Run.MAX_HEALTH and first.score == 0 and second.score == 0,
		"La collision alliée crée un impact sans retirer de cœurs ni donner de points.")

	events.clear()
	_prepare_contact_case(coop, -half_gap, half_gap)
	for frame in 20:
		coop.step(STEP, [Vector4(1.0, 0.0, 0.0, 0.0), Vector4(-1.0, 0.0, 0.0, 0.0)])
	_check(is_equal_approx(first.lane_x, -half_gap) and is_equal_approx(second.lane_x, half_gap)
		and first.heading == 0.0 and second.heading == 0.0 and first.steer > 0.0 and second.steer < 0.0,
		"Des commandes de même force bloquent les carrosseries mais braquent encore les roues.")
	_check(first.impacts.size() >= 2 and events == ["coop_bus_contact"],
		"L’égalité entretient les étincelles sans répéter le bruit à chaque image.")

	for stronger in [0, 1]:
		_prepare_contact_case(coop, -half_gap, half_gap)
		var inputs: Array[Vector4] = [Vector4(0.8, 0.0, 0.0, 0.0), Vector4(-0.4, 0.0, 0.0, 0.0)]
		if stronger == 1:
			inputs = [Vector4(0.4, 0.0, 0.0, 0.0), Vector4(-0.8, 0.0, 0.0, 0.0)]
		coop.step(STEP, inputs)
		var direction := 1.0 if stronger == 0 else -1.0
		_check((first.lane_x + half_gap) * direction > 0.0 and (second.lane_x - half_gap) * direction > 0.0,
			"Le joueur qui presse le plus fort entraîne les deux bus, quel que soit son rôle.")

	var half_width := first.motion.coach_contact_limit().x / Road.LANE_WIDTH
	_prepare_contact_case(coop, half_width - 2.0 * half_gap, half_width)
	coop.step(STEP, [Vector4(1.0, 0.0, 0.0, 0.0), Vector4.ZERO])
	_check(is_equal_approx(second.lane_x, half_width) and is_equal_approx(second.lane_x - first.lane_x, 2.0 * half_gap),
		"La poussée ne fait ni sortir le bus de l’accotement ni pénétrer les carrosseries.")

	events.clear()
	_prepare_contact_case(coop, 0.0, 0.0)
	first.coach_contact_size.y = 4.0
	second.coach_contact_size.y = 6.0
	_place(first, 10.0, 0.0, 2.0)
	_place(second, 10.0, 0.0, 7.0)
	coop.step(STEP, [Vector4(0.0, 0.0, 1.0, 0.0), Vector4.ZERO])
	_check(first.depth_offset > 2.0 and second.depth_offset > 7.0
		and second.depth_offset - first.depth_offset > 5.0 and events == ["coop_bus_impact"],
		"Un choc de l’arrière pousse le bus de devant en tenant compte des deux longueurs.")
	_check(first.target_speed == Run.INITIAL_TARGET_SPEED and first.speed == second.speed
		and is_equal_approx(first.course_z(), second.course_z()),
		"Un contact en profondeur ne modifie ni la consigne ni l’avancement commun.")

	_prepare_contact_case(coop, -half_gap, half_gap)
	first.world_heading += 0.40
	first.jump_height = 2.0
	coop.step(STEP, [Vector4(1.0, 0.0, 0.0, 0.0), Vector4.ZERO])
	_check(first.lane_x > -half_gap + 0.025 and absf(second.lane_x - half_gap) < 0.001
		and first.impacts.is_empty(),
		"Un saut sépare les deux carrosseries en hauteur.")


func _prepare_contact_case(coop: CoopRun, first_lane: float, second_lane: float) -> void:
	coop.start(121)
	var first := coop.players[0]
	first.objects.clear()
	first.spawns._next_road_item_z = 550.0
	first._traffic._next_spawn = 550.0
	_place(first, 10.0, first_lane)
	_place(coop.players[1], 10.0, second_lane)


func _check_sustained_side_push() -> void:
	const STEP := 1.0 / 60.0
	var half_gap := Run.BUS_HALF_WIDTH / Road.LANE_WIDTH
	for player_index in 2:
		for direction: float in [-1.0, 1.0]:
			for pressure: float in [0.35, 1.0]:
				var coop := CoopRun.new()
				var pusher := coop.players[player_index]
				var receiver := coop.players[1 - player_index]
				var initial_lane := (half_gap + 0.10) * direction
				var first_lane := -initial_lane if player_index == 0 else initial_lane
				_prepare_contact_case(coop, first_lane, -first_lane)
				var commands := NEUTRAL.duplicate()
				commands[player_index].x = pressure * direction
				var contact := false
				for tick in 90:
					coop.step(STEP, commands)
					contact = not coop.camera_run().impacts.is_empty()
					if contact:
						break
				var label := "J%d vers %s à %.0f %%" % [player_index + 1,
					"la droite" if direction > 0 else "la gauche", 100.0 * pressure]
				_check(contact, "%s atteint le bus partenaire en braquant." % label)
				if not contact:
					continue
				var first_mark := receiver.lane_x
				for tick in 30:
					coop.step(STEP, commands)
				var second_mark := receiver.lane_x
				for tick in 30:
					coop.step(STEP, commands)
				var distance_pushed := (receiver.lane_x - first_mark) * direction * Road.LANE_WIDTH
				var second_half := (receiver.lane_x - second_mark) * direction * Road.LANE_WIDTH
				var minimum_displacement := 0.6 if pressure < 1.0 else 1.4
				_check(distance_pushed > minimum_displacement and second_half > 0.25 * minimum_displacement,
					"%s continue de pousser le bus partenaire après le contact (%.2f m en une seconde)."
					% [label, distance_pushed])
				_check((receiver.lane_x - pusher.lane_x) * direction >= 2.0 * half_gap - 0.001
					and pusher.health == Run.MAX_HEALTH and receiver.health == Run.MAX_HEALTH
					and is_equal_approx(pusher.course_z(), receiver.course_z()),
					"%s pousse sans chevauchement ni dégât en gardant la progression commune." % label)


func _check_shared_controls() -> void:
	var coop := CoopRun.new()
	coop.start(118)
	var first := coop.players[0]
	var second := coop.players[1]
	const STEP := 1.0 / 60.0
	_place(first, 0.0, -1.0, Run.MAX_DEPTH_OFFSET)
	_place(second, 0.0, 1.0, Run.MAX_DEPTH_OFFSET)
	coop.step(STEP, [Vector4(-1.0, 0.0, 1.0, 0.0), Vector4(1.0, 0.0, 1.0, 0.0)])
	_check(is_equal_approx(first.target_speed, Run.INITIAL_TARGET_SPEED + STEP * Run.TARGET_SPEED_RATE)
		and first.target_speed == second.target_speed and first.steer < 0 and second.steer > 0,
		"Accélération commune non cumulative et braquages indépendants.")
	var speed_now := first.speed
	coop.step(STEP, [Vector4.ZERO, Vector4(0.0, 1.0, 0.0, 0.0)])
	_check(first.speed < speed_now and first.speed == second.speed and is_equal_approx(first.course_z(), second.course_z()),
		"Le frein du joueur 2 ralentit les deux bus.")
	second.rocket_remaining = 100.0
	speed_now = first.speed
	coop.step(STEP, NEUTRAL)
	_check(first.speed > speed_now and first.speed == second.speed and is_equal_approx(first.course_z(), second.course_z())
		and first.rocket_remaining == 0.0 and second.rocket_remaining < 100.0,
		"La fusée du joueur 2 propulse les deux bus et ne protège que le joueur qui l'a ramassée.")
	second.rocket_remaining = 0.0
	var approach := Road.stop_z(1) - 70.0
	_place(first, approach, -1.0)
	_place(second, approach, 1.0, 6.0)
	first.health = 2.0
	second.health = 1.0
	coop.step(STEP, [Vector4.ZERO, Vector4(0.0, 0.0, 0.0, 1.0)])
	_check(first.phase == "pulling_in" and second.phase == "pulling_in",
		"Le joueur 2 peut desservir un arrêt avec les deux bus.")
	for _frame in 600:
		coop.step(STEP, NEUTRAL)
	_check(first.health == 3.0 and second.health == 3.0 and first.served_stop_lap == 1
		and second.served_stop_lap == 1 and is_equal_approx(first.course_z(), second.course_z()),
		"Les deux joueurs embarquent et reprennent la conduite au même rythme.")
	_check(first.passengers == second.passengers and first.passengers.leaving.is_empty()
		and first.passengers.aboard == first.passengers.entering
		and first.passengers.aboard.size() == first.stop_passengers(1),
		"La demande du joueur 2 embarque une seule fois le groupe du premier quai.")


func _check_shared_shoulder_speed() -> void:
	const STEP := 1.0 / 60.0
	const TARGET := 80.0
	const SHOULDER_SPEED := 56.0
	for wheels_on_shoulder: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var coop := CoopRun.new()
		coop.start(118)
		var first := coop.players[0]
		var second := coop.players[1]
		first.objects.clear()
		first.spawns._next_road_item_z = INF
		first._traffic._next_spawn = INF
		first.target_speed = TARGET
		first.speed = TARGET
		var first_shoulder := wheels_on_shoulder.x != 0
		var second_shoulder := wheels_on_shoulder.y != 0
		for frame in 60:
			var z := first.course_z()
			_place(first, z, -2.8 if first_shoulder else -1.0)
			_place(second, z, 2.8 if second_shoulder else 1.0)
			coop.step(STEP, NEUTRAL)
		_check((first.shoulder_contact > 0.0) == first_shoulder
			and (second.shoulder_contact > 0.0) == second_shoulder,
			"Les roues détectent les accotements de J1 et J2 indépendamment.")
		_check(is_equal_approx(first.speed, SHOULDER_SPEED) and first.speed == second.speed
			and first.target_speed == TARGET and second.target_speed == TARGET
			and is_equal_approx(first.course_z(), second.course_z()),
			"Un ou deux bus sur l’accotement limitent l’allure commune à 70 %% de la consigne (%s)." % wheels_on_shoulder)
		for frame in 120:
			var z := first.course_z()
			_place(first, z, -1.0)
			_place(second, z, 1.0)
			coop.step(STEP, NEUTRAL)
		_check(first.shoulder_contact == 0.0 and second.shoulder_contact == 0.0
			and is_equal_approx(first.speed, TARGET) and first.speed == second.speed,
			"Le retour des deux bus sur la chaussée rétablit l’allure commune.")


func _check_shared_rocket_on_shoulder() -> void:
	const STEP := 1.0 / 60.0
	var coop := CoopRun.new()
	for rocket_owner in 2:
		for shoulder_owner in 2:
			coop.start(118)
			var first := coop.players[0]
			var second := coop.players[1]
			var rocket := coop.players[rocket_owner]
			first.objects.clear()
			first.spawns._next_road_item_z = INF
			first._traffic._next_spawn = INF
			first.target_speed = 80.0
			first.speed = 56.0
			rocket.rocket_remaining = 50.0
			var label := "Fusée de J%d, accotement de J%d" % [rocket_owner + 1, shoulder_owner + 1]
			for frame in 240:
				var z := first.course_z()
				_place(first, z, -2.8 if shoulder_owner == 0 else -1.0)
				_place(second, z, 2.8 if shoulder_owner == 1 else 1.0)
				coop.step(STEP, NEUTRAL)
				if frame == 59:
					_check(first.speed > 100.0 and first.speed == second.speed
						and is_equal_approx(first.course_z(), second.course_z())
						and is_equal_approx(rocket.rocket_remaining, 50.0 - first.distance),
						"%s : la fusée propulse les deux bus au même rythme." % label)
			_check(rocket.rocket_remaining == 0.0 and is_equal_approx(first.speed, 56.0)
				and first.speed == second.speed and first.target_speed == 80.0 and second.target_speed == 80.0,
				"%s : la vitesse sur l’accotement reprend quand la fusée s’épuise." % label)


func _check_stop_respawn() -> void:
	const STEP := 1.0 / 60.0
	var coop := CoopRun.new()
	coop.start(118)
	var aboard: Array[int] = []
	for lap in [1, 2]:
		var destroyed := coop.camera_run()
		var survivor := coop.players[1 - destroyed.player_index]
		destroyed.objects.clear()
		destroyed.traffic.clear()
		destroyed.spawns._next_road_item_z = Road.stop_z(lap) + 600.0
		destroyed._traffic._next_spawn = Road.stop_z(lap) + 600.0
		for player in coop.players:
			_place(player, Road.stop_z(lap) - 105.0, -1.0 if player.player_index == 0 else 1.0)
			player.lap = lap
		survivor.health = 1.5
		destroyed.health = 0.75
		destroyed.spring_ready = true
		destroyed.flat = true
		destroyed.damage.hit_traffic("bus", 1.0)
		var previous_score := destroyed.score
		var previous_distance := destroyed.distance
		var events: Array[String] = []
		destroyed.event_happened.connect(func(kind: String, _points: int): events.append(kind))
		for frame in 190:
			coop.step(STEP, NEUTRAL)
		_check(destroyed.finished and destroyed.health == 0.0 and coop.camera_run() == survivor,
			"Le bus détruit reste hors course jusqu’au quai et la caméra suit le survivant.")
		_check(survivor.passengers.aboard == aboard,
			"Le changement de pilote conserve les voyageurs du dernier départ.")
		var request := NEUTRAL.duplicate()
		request[survivor.player_index] = Vector4(0.0, 0.0, 0.0, 1.0)
		coop.step(STEP, request)
		_check(survivor.phase == "pulling_in", "Le survivant peut seul demander la desserte.")
		for frame in 600:
			if destroyed.phase == "respawning":
				break
			coop.step(STEP, NEUTRAL)
		_check(survivor.phase == "boarding" and destroyed.phase == "respawning" and not destroyed.finished
			and survivor.road_z - destroyed.road_z >= CoopRun.RESPAWN_DISTANCE - 1.0,
			"À l’arrivée au quai, le bus réapparaît derrière et le survivant attend.")
		_check(events.count("coach_respawning") == 1 and destroyed.health == 0.0 and not coop.is_finished(),
			"La manœuvre commence une seule fois sans mettre fin à la coop.")
		var leaving: int = survivor.passengers.leaving.size()
		_check(leaving >= mini(1, aboard.size()) and leaving <= mini(3, aboard.size())
			and survivor.passengers.leaving == aboard.slice(0, leaving),
			"Les premiers montés descendent au quai du survivant.")
		_check(survivor.passengers.entering.size() == survivor.stop_passengers(lap),
			"Le survivant accueille le groupe prévu pour ce quai.")
		aboard = aboard.slice(leaving)
		aboard.append_array(survivor.passengers.entering)
		var entry_z := destroyed.road_z
		for frame in 60:
			coop.step(STEP, NEUTRAL)
		_check(destroyed.road_z > entry_z + 3.0 and destroyed.road_z < survivor.road_z
			and destroyed.speed > 0.0 and survivor.speed == 0.0,
			"Le bus de retour roule réellement vers le quai pendant l’attente.")
		for frame in 240:
			if destroyed.phase != "respawning":
				break
			coop.step(STEP, NEUTRAL)
		_check(destroyed.phase == "boarding" and is_equal_approx(destroyed.road_z, survivor.road_z)
			and absf(destroyed.lane_x - survivor.lane_x) >= 0.9,
			"Le bus revient à côté de son équipier avant le départ.")
		_check(destroyed.health == Run.MAX_HEALTH and survivor.health == Run.MAX_HEALTH
			and not destroyed.spring_ready and not destroyed.flat and events.count("coach_revived") == 1,
			"Les deux bus sont réparés et les anciens effets du bus détruit sont effacés.")
		_check(destroyed.score == previous_score and destroyed.distance == previous_distance,
			"La manœuvre de réapparition préserve les points et les mètres déjà gagnés.")
		for frame in 360:
			if survivor.phase == "driving":
				break
			coop.step(STEP, NEUTRAL)
		_check(survivor.phase == "driving" and destroyed.phase == "driving"
			and destroyed.served_stop_lap == lap and survivor.served_stop_lap == lap,
			"Les deux joueurs repartent et récupèrent leurs commandes ensemble.")
		_check(survivor.passengers == destroyed.passengers and survivor.passengers.aboard == aboard,
			"Les deux pilotes retrouvent les mêmes voyageurs après la réapparition.")
		_check(destroyed.score - previous_score < 100 and destroyed.score > previous_score,
			"Le bus restauré gagne les mètres de la sortie sans recevoir de prime rétroactive.")
		_check(survivor.cinematic_protection > 49.0 and survivor.cinematic_protection == destroyed.cinematic_protection,
			"Les deux bus sont protégés à partir de la sortie du quai.")
		for frame in 240:
			coop.step(STEP, NEUTRAL)

	# Le taxi apparaît 38 m après le deuxième quai, avant la fin des 50 m de protection.
	# Attendre la fin du dialogue et la reprise de la conduite avant de simuler le choc.
	for frame in 1200:
		if coop.camera_run().phase == "boss_dialogue":
			coop.continue_boss_dialogue()
		if coop.camera_run().phase == "driving" and coop.camera_run().cinematic_protection == 0.0:
			break
		coop.step(STEP, NEUTRAL)
	for player in coop.players:
		_check(player.phase == "driving" and player.cinematic_protection == 0.0, "Protection terminée avant le choc.")
		player.health = 0.75
		player.damage.hit_traffic("bus", 1.0)
	for frame in 190:
		coop.step(STEP, NEUTRAL)
	_check(coop.is_finished(), "Les deux bus détruits mettent toujours fin à la partie.")


func _check_shared_boss() -> void:
	var coop := CoopRun.new()
	coop.start(531)
	var first := coop.players[0]
	var second := coop.players[1]
	var marker_z := Road.z_for_lap(Run.TAXI_BOSS_LAP)
	var approach := marker_z - 180.0
	_place(first, approach, -1.0)
	_place(second, approach, 1.0, Run.MAX_DEPTH_OFFSET)
	first.spawns.clear_objects()
	first.spawns._next_road_item_z = marker_z + 38.0
	first._traffic._next_spawn = approach
	first.spawns.add_object(-2.0, 5.0, "cone")
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.objects.size() == 1 and first.objects[0].type == "cone" and second.objects.size() == 1
		and first.traffic.is_empty() and first._traffic.pattern_queue.is_empty(),
		"Le bus en tête conserve le dernier cône du tour 2 sans charger le trafic ni les motifs du tour 3.")
	_place(first, marker_z - 0.5, -1.0)
	_place(second, first.road_z, 1.0)
	for _frame in 5:
		coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.boss != null and first.boss == second.boss and second.phase == "boss_intro",
		"Les deux joueurs entrent dans le même combat.")
	if first.boss == null:
		return
	for _frame in 750:
		coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.phase == "boss_dialogue" and second.phase == "boss_dialogue",
		"Le dialogue du boss attend les deux joueurs.")
	coop.continue_boss_dialogue()
	for player in coop.players:
		player.damage.hit_boss_projectile()
		_check(player.cinematic_protection == 50.0 and player.health == Run.MAX_HEALTH,
			"Le dialogue du boss rend la conduite avec 50 m de protection à chaque pilote.")
	var boss := first.boss
	first.objects.clear()
	_place(second, first.road_z, 0.0)
	_place(first, first.road_z, -1.0)
	first.spawns.add_object(0.0, 1.0, "boss_bicycle")
	for _frame in 60:
		coop.step(1.0 / 60.0, NEUTRAL)
	_check(boss.health < boss.max_health, "Le deuxième joueur peut toucher le boss avec un objet du solo.")
	boss._next_attack = INF
	boss._next_mark = INF
	var marker := Run.TAXI_BOSS_LAP + 2
	_place(first, Road.z_for_lap(marker) - 0.1, -1.0)
	_place(second, first.road_z, 1.0)
	first.speed = 70.0
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.road_lap() == marker and second.road_lap() == marker
		and first.lap == Run.TAXI_BOSS_LAP and second.lap == first.lap,
		"Les deux compteurs restent synchronisés sur le tour du boss.")
	first.health = 0.0
	first.end_run()
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(coop.camera_run() == second and second.lap == Run.TAXI_BOSS_LAP and second.boss == boss,
		"Le pilote qui reprend la course conserve le tour du combat.")
	boss.active = false
	for frame in ceili((boss.outro_seconds + 0.05) * 60.0):
		coop.step(1.0 / 60.0, NEUTRAL)
	_place(second, Road.z_for_lap(marker + 1) - 0.1, 0.0)
	second.speed = 70.0
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.boss == null and second.lap == Run.TAXI_BOSS_LAP + 1,
		"Le relais en coop préserve le cycle après la victoire.")


func _check_boss_attack_targets() -> void:
	var coop := CoopRun.new()
	coop.start(531)
	var first := coop.players[0]
	var second := coop.players[1]
	_place(first, 200.0, -2.0)
	_place(second, 200.0, 2.0, Run.MAX_DEPTH_OFFSET)
	var taxi := Taxi.new()
	taxi.begin(first)
	taxi.begin_combat(first)
	first.time = taxi._next_attack
	taxi._advance_attack(first)
	_check(taxi.attack_target_lanes == [-2.0] and is_zero_approx(taxi.attack_target_offset_z),
		"Le taxi avertit d’abord le premier bus.")
	first.time = taxi._launch_at
	taxi._advance_attack(first)
	first.time = taxi._next_attack
	taxi._advance_attack(first)
	var target_depth := second.road_z - first.road_z
	_check(taxi.attack_target_lanes == [2.0] and is_equal_approx(taxi.attack_target_offset_z, target_depth),
		"Le deuxième avertissement du taxi suit la voie et la profondeur du second bus.")
	second.lane_x = 1.0
	first.time = taxi._launch_at
	taxi._advance_attack(first)
	var shot: Dictionary = taxi.projectiles.back()
	_check(shot.target_lane == 2.0 and is_equal_approx(shot.target_z, target_depth + Taxi.HOTDOG_END_Z),
		"Le hot-dog vise la position annoncée même si le second bus se décale.")
	taxi.rebase(-target_depth)
	_check(is_zero_approx(taxi.attack_target_offset_z) and is_equal_approx(shot.target_z, Taxi.HOTDOG_END_Z),
		"Le changement de pilote du monde garde le point d’arrivée du tir.")

	second.lane_x = 2.0
	var alien := Alien.new()
	alien.begin(first)
	alien._open_beams(first)
	_check(alien.attack_target_lanes == [-2.0], "La première vague de rayons vise le premier bus.")
	alien.stop_attacks()
	alien._open_beams(first)
	_check(alien.attack_target_lanes == [2.0], "La vague suivante vise le second bus sur la cinquième voie.")
	alien.stop_attacks()
	first.health = 0.0
	alien._open_beams(second)
	_check(alien.attack_target_lanes == [2.0], "Après un changement de pilote, le boss vise le survivant.")
	alien.stop_attacks()
	first.health = Run.MAX_HEALTH
	alien._open_beams(second)
	_check(alien.attack_target_lanes == [-2.0], "L’alternance reprend dès que le premier bus revient en jeu.")


func _check_reproducibility() -> void:
	var local := CoopRun.new()
	var peer := CoopRun.new()
	for game in [local, peer]:
		game.start(449, true)
	for frame in 600:
		var commands: Array[Vector4] = [
			Vector4(-1.0, 0.0, 0.0, 0.0) if frame % 80 < 22 else Vector4.ZERO,
			Vector4(1.0 if frame % 60 < 19 else -0.5, 0.0, -1.0 if frame % 80 < 25 else 1.0, 0.0)]
		local.step(1.0 / 60.0, commands)
		peer.step(1.0 / 60.0, commands)
	for i in 2:
		var player := local.players[i]
		var replica := peer.players[i]
		_check(player.road_z == replica.road_z and player.lane_x == replica.lane_x
			and player.depth_offset == replica.depth_offset and player.speed == replica.speed and player.score == replica.score,
			"Une partie coop est reproductible à graine et commandes égales.")


func _place(player: Run, course_z: float, lane: float, depth := 0.0) -> void:
	player.depth_offset = depth
	player.road_z = course_z if depth == 0.0 else Road.z_at_distance(Road.metres_at_z(course_z) + depth)
	player.lane_x = lane
	player.world_heading = atan(Road.road_slope(player.road_z))
	player.heading = 0.0
	player.motion.update_wheel_contact()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
