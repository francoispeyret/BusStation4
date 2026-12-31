extends "../support/check_group.gd"

const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const Models := preload("res://view/road_item_models.gd")
const RoadView := preload("res://view/road_view.gd")
const FRAME := 1.0 / 60.0

var _run := Run.new()
var _events: Array = []


func _init(tree: SceneTree, verify: Callable) -> void:
	super(tree, verify)
	_run.event_happened.connect(func(kind: String, points: int): _events.append([kind, points]))


func check_hazards() -> void:
	_test_new_obstacle_contacts()
	_test_road_creatures()
	_test_creature_contacts()
	_test_cow_pat_flies()


func check_pickups_and_penalties() -> void:
	_test_pickups()
	_test_radar()
	_test_radar_jump()
	_test_rockfall()
	_test_hypnosis()
	_test_stop_sign()
	_test_combo()
	_test_lap_combo()
	_test_grounded_props()
	_test_shoulder_hazard()
	_test_shoulder_combo()


func _reset() -> void:
	_run.start(41)
	_run.objects.clear()
	_run.traffic.clear()
	_events.clear()


func _spawn(kind: String, z := 0.1, lane := 0.0) -> Dictionary:
	var object := {"id": _run.objects.size(), "type": kind, "lane": lane, "z": z, "passed": false}
	_run.objects.append(object)
	return object


func _test_new_obstacle_contacts() -> void:
	_reset()
	_run.lane_x = 1.0
	_run.spawns.add_object(0.0, 1.0, "tree_trunk", Hazards.appearance("tree_trunk", "forest", 0))
	_run.step(FRAME, 0.0, false)
	_check(_run.health == Run.MAX_HEALTH, "Le tronc légèrement oblique laisse libre la voie adjacente")
	for tree: String in Hazards.TREES:
		_reset()
		_run.lane_x = 1.0
		_run.spawns.add_object(0.0, 1.0, tree, {"yaw": PI * 0.5})
		_run.step(FRAME, 0.0, false)
		_check(_run.health == Run.MAX_HEALTH - 0.25, "Le bout de %s atteint la voie adjacente" % tree)

	_reset()
	_run.world_heading += 0.2
	_run.spawns.add_object(0.0, 1.0, "duck")
	var duck: Dictionary = _run.objects.front()
	_run.step(FRAME, 0.0, false)
	var origin := _run.lane_x
	_check(_run.dodging and absf(origin) < 0.05 and _run.health == Run.MAX_HEALTH and _run.objects.has(duck)
		and not duck.get("collected", false) and _events.has(["bumper_contact", 0]),
		"Le canard déclenche une esquive sans déplacement instantané et reste sur la route")
	_run.step(Run.DODGE_SECONDS * 0.5, 0.0, false)
	_check(is_equal_approx(_run.lane_x, origin - 0.5) and _run.heading < -0.15,
		"À mi-esquive, le bus se met en travers à l’opposé de son mouvement")
	_run.step(Run.DODGE_SECONDS * 0.5, 0.0, false)
	_check(not _run.dodging and is_equal_approx(_run.lane_x, origin - 1.0)
		and is_zero_approx(_run.heading) and is_zero_approx(_run.steer) and _events.count(["bumper_contact", 0]) == 1,
		"Le bus se redresse une voie plus loin après un seul rebond")

	var coop := CoopRun.new()
	coop.start(98)
	var driver := coop.players[0]
	var partner := coop.players[1]
	partner.lane_x = -2.0
	driver.world_heading += 0.2
	driver.objects.clear()
	driver.spawns.add_object(-1.0, 1.0, "red_fox")
	coop.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_check(driver.dodging and not partner.dodging and driver.lane_x < -0.95,
		"Le renard déclenche le dérapage du seul bus touché")
	for frame in roundi(Run.DODGE_SECONDS / FRAME):
		coop.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_check(not driver.dodging and absf(driver.lane_x) < 0.05 and partner.lane_x < -1.98 and driver.health == Run.MAX_HEALTH,
		"Le rebond change de côté si le deuxième bus occupe la voie préférée")

	_reset()
	_run.spawns.add_object(0.0, 1.0, Hazards.COW_PAT)
	_run.spawns.add_object(0.0, 1.0, Hazards.DELIVERY_BOX)
	_run.step(FRAME, 0.0, false)
	_check(_run.health == Run.MAX_HEALTH and _run.tire_tracks.remaining == 50.0
		and _events.has(["delivery_box_hit", 0]), "Le carton et la bouse sont inoffensifs et seule la bouse salit les pneus")
	for tick in 240:
		_run.step(FRAME, 0.12 if tick < 70 else -0.13, false)
		if _run.tire_tracks.remaining == 0.0:
			break
	var marked_metres := 0.0
	for mark: PackedVector2Array in _run.tire_tracks.marks:
		marked_metres += 0.5 * (mark[0].distance_to(mark[2]) + mark[1].distance_to(mark[3]))
	_check(_run.tire_tracks.remaining == 0.0 and absf(marked_metres - 50.0) < 0.15,
		"Les deux traces suivent les pneus pendant cinquante mètres et s’arrêtent")
	_test_tire_track_view()


func _test_tire_track_view() -> void:
	var view := RoadView.TireTrackView.new()
	var camera := Camera3D.new()
	_tree.root.add_child(view)
	_tree.root.add_child(camera)
	view.render_run(_run, camera)
	var marks: Array[PackedVector2Array] = _run.tire_tracks.marks
	var vertices := view._driver.vertices
	_check(view.visible and view._used == marks.size() * 12 and view._used > 12,
		"Chaque paire de traces forme quatre triangles")
	if vertices.size() > 12:
		var mark := marks[0]
		var corner := mark[0] - (mark[1] - mark[0]).normalized() * 0.125
		var height := RoadView.TerrainGrid.road_height(corner.x - Run.Road.road_x(corner.y), corner.y, _run)
		var expected := Vector3(corner.x, height + 0.024, _run.road_z - corner.y)
		_check((view.position + vertices[0]).is_equal_approx(expected),
			"Le premier bord repose juste au-dessus du bitume avant la courbure")
		marks.pop_front()
		view.render_run(_run, camera)
		_check(view._driver.vertices == vertices.slice(12),
			"Le retrait de la première marque conserve tous les appuis suivants")

	var coop := CoopRun.new()
	coop.start(27)
	var driver := coop.players[0]
	var partner := coop.players[1]
	driver.road_z = 131072.0
	var first := PackedVector2Array([Vector2(-1, 131070), Vector2(1, 131070),
		Vector2(-1, 131071), Vector2(1, 131071)])
	var second := PackedVector2Array([Vector2(-1, 131074), Vector2(1, 131074),
		Vector2(-1, 131075), Vector2(1, 131075)])
	driver.tire_tracks.marks.assign([first, second])
	partner.tire_tracks.marks.assign([first])
	view.render_run(driver, camera)
	_check(view._used == 36 and view._driver.vertices.size() == 24 and view._partner.vertices.size() == 12,
		"Les deux pilotes conservent leurs marques sans relier les deux côtés d’un saut")
	driver.road_z += 0.001
	view.render_run(driver, camera)
	_check(is_equal_approx(view.position.z, 0.001), "Les traces défilent au millimètre après 131 km")
	driver.tire_tracks.reset()
	view.render_run(driver, camera)
	_check(view.visible and view._used == 12, "Les traces du partenaire restent seules")
	_check(is_equal_approx(view.custom_aabb.position.z, 1.0) and is_equal_approx(view.custom_aabb.end.z, 2.0),
		"Le tri des transparences ne tient compte que des marques restantes")
	partner.tire_tracks.reset()
	view.render_run(driver, camera)
	_check(not view.visible, "Le maillage est masqué après la dernière marque")
	camera.free()
	view.free()


func _test_road_creatures() -> void:
	var road := RoadView.new()
	_tree.root.add_child(road)
	_reset()
	for kind: String in Hazards.DEFINITIONS:
		if not Hazards.DEFINITIONS[kind].get("bumper", false):
			continue
		_run.objects.clear()
		_run.spawns.add_object(0.0, 12.0, kind, {"yaw": PI * 0.5})
		var item: Dictionary = _run.objects.front()
		_run.time = 0.35
		road.set_reduced_motion(false)
		road._update_props(_run)
		var prop := road._visible_props[item.id] as RoadView.RoadCreature
		_check(prop != null and prop.skin != null and prop.get_node(prop.skeleton) == prop.rig,
			"Le modèle de %s est articulé" % kind)
		if not prop or not prop.skin:
			continue
		var bounds := Transform3D(Basis.from_scale(prop.scale), Vector3.ZERO) * prop.mesh.get_aabb()
		var base := bounds.get_center() - Vector3.UP * 0.5 * bounds.size.y
		_check(prop.mesh == road._props.model(kind) and base.length() < 0.001
			and bounds.size.is_equal_approx(Hazards.visual_size(kind)), "Le gabarit au repos de %s correspond au contact" % kind)
		_check(bounds.size.z >= 0.30 * Run.LANE_WIDTH,
			"%s occupe au moins 30 %% de la voie" % kind)
		var first := SkeletonCheck.poses(prop.rig)
		var place := prop.transform
		_run.time += 0.4
		road._update_props(_run)
		_check(prop.transform == place and first != SkeletonCheck.poses(prop.rig), "%s bouge sur place" % kind)
		_run.time = 0.35
		road._update_props(_run)
		_check(first == SkeletonCheck.poses(prop.rig), "La pose de %s se rejoue à temps égal" % kind)
		for yaw: float in [PI * 0.5, -PI * 0.5]:
			item.yaw = yaw
			if kind == "tuna":
				_check(is_equal_approx(bounds.size.z, Run.LANE_WIDTH)
					and is_equal_approx(2.0 * Hazards.lateral_half_span(kind, yaw), Run.LANE_WIDTH),
					"Le thon de profil et son empreinte occupent exactement une voie au repos")
			for distance: float in [12.0, 52.0]:
				item.z = distance
				road._update_props(_run)
				# Annuler seulement la tangente de la route, en conservant l’échelle et le sens de l’animal.
				var tangent := atan(_run.road_slope(_run.road_z + distance))
				var lateral := Basis(Vector3.UP, tangent) * prop.basis
				var pose := SkeletonCheck.bounds(prop, prop.rig, Transform3D(lateral, Vector3.ZERO))
				if kind == "tuna":
					_check(absf(pose.size.x - Run.LANE_WIDTH) <= 0.04 * Run.LANE_WIDTH,
						"Le battement de la queue du thon préserve la largeur de la silhouette")
				_check(pose.size.x >= Hazards.MIN_CREATURE_WIDTH and absf(pose.position.y) < 0.01,
					"%s couvre au moins 30 %% de la voie et garde un appui sur la chaussée" % kind)
		road.set_reduced_motion(true)
		road._update_props(_run)
		var still := SkeletonCheck.poses(prop.rig)
		_run.time += 1.0
		item.z = 8.0
		road._update_props(_run)
		_check(still == SkeletonCheck.poses(prop.rig) and still != first, "%s respecte les animations réduites" % kind)
	road.free()


func _test_creature_contacts() -> void:
	for kind: String in RoadView.RoadCreature.SCENES:
		var size := Hazards.visual_size(kind)
		for yaw: float in [PI * 0.5, -PI * 0.5]:
			_reset()
			var angle := atan(_run.road_slope(_run.road_z))
			_run.world_heading = angle
			_run.spawns.add_object(0.0, 0.0, kind, {"yaw": yaw})
			var item: Dictionary = _run.objects.front()
			var x := _run.road_x(_run.road_z)
			var edge := Run.BUS_HALF_WIDTH + 0.5 * size.z
			_run.contacts.check_contact(item, x + (edge + 0.01) / cos(angle), 0.0, 0.0)
			_check(not item.passed, "Le bus peut frôler %s sans rebondir" % kind)
			_run.jump_height = size.y + 0.01
			_run.contacts.check_contact(item, x, 0.0, 0.0)
			_check(not item.passed, "Le bus peut sauter au-dessus de %s" % kind)
			_run.jump_height = 0.0
			_run.contacts.check_contact(item, x + (edge - 0.01) / cos(angle), 0.0, 0.0)
			_check(item.passed and _events.has(["bumper_contact", 0]), "Le bord de %s déclenche le rebond" % kind)


func _test_cow_pat_flies() -> void:
	var pat := RoadView.Props.new().make_prop(Hazards.COW_PAT)
	var swarm := pat.get_node("CowPatFlies")
	var fly := swarm.get_child(0) as Node3D
	swarm.render_swarm(0.0, 17, false)
	var start := fly.position
	swarm.render_swarm(0.52, 17, false)
	_check(fly.position != start and fly.position.y > pat.mesh.get_aabb().end.y,
		"Les mouches volent au-dessus de la bouse")
	swarm.render_swarm(8.0, 17, true)
	_check(fly.position == start, "Le réglage d’animations réduites immobilise l’essaim")
	pat.free()


func _test_pickups() -> void:
	_reset()
	_run.speed = 300.0
	_spawn("ticket", 7.0)
	_run.step(0.2, 0.0, false)
	_check(_run.objects.is_empty() and _events == [["ticket", 126]] and _run.score == floori(_run.distance) + 126,
		"Le ticket est collecté une seule fois à grande vitesse")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.shield_active and _events.back() == ["shield", 55], "Le bouclier est équipé et rapporte 50 points à ×1,1")
	for i in 60:
		_run.objects.clear()
		_run.traffic.clear()
		_run.step(0.2, 0.0, false)
	_check(_run.shield_active, "Le bouclier reste équipé au fil de la course")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_run.rocket_grace = 1.0
	_spawn("pothole", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.shield_active and not _run.flat and _run.health == 3.0, "La fusée protège en priorité")
	_run.rocket_grace = 0.0
	_spawn("pothole", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(not _run.shield_active and _run.health == 3.0 and not _run.flat and _events.back() == ["shield_used", 0],
		"Le bouclier empêche la perte de cœur et la crevaison")
	_spawn("barrier", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 2.75, "Deux boucliers ramassés donnent une seule protection")
	_reset()
	_spawn("shield")
	_run.step(FRAME, 0.0, false)
	_run.health = 0.5
	_run._traffic.add_vehicle("bus", -1, _run.lane_x, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(not _run.shield_active and _run.health == 0.5 and _run.phase == "driving" and _events.back() == ["shield_used", 0],
		"Le bouclier absorbe aussi un choc de bus qui aurait terminé la course")
	_check(_run.combo_hundredths == 105, "Le bouclier préserve le combo avec les cœurs")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_run._traffic.add_vehicle("car", 1, _run.lane_x, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(not _run.shield_active and _run.health == 0.5 and _events.back() == ["shield_used", 0],
		"Le bouclier absorbe aussi un accrochage avec une voiture")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_reset()
	_check(not _run.shield_active and _run.score == 0, "Rejouer réinitialise le bouclier")


func _test_radar() -> void:
	_reset()
	_run.distance = 250.0
	_run.speed = 95.0
	_run.combo_hundredths = 285
	_spawn("radar").speed_limit = 90
	_run.step(0.2, 0.0, false)
	_check(_events == [["speeding", -100]] and _run.score == floori(_run.distance) - 100
		and _run.health == 3.0 and _run.combo_hundredths == 135,
		"Un excès de vitesse retire 100 points et 1,5 au combo une seule fois")
	_reset()
	_run.speed = 92.0
	_spawn("radar", 23.0).speed_limit = 40
	for i in 16:
		_run.step(0.2, 0.0, true)
	_check(_events == [["radar_clear", 100]] and _run.score == floori(_run.distance) + 100
		and _run.combo_hundredths == 125, "Freiner avant le radar rapporte 80 points à ×1,25")
	_reset()
	_run.speed = 65.4
	_spawn("radar", 0.001)
	_run.step(0.001, 0.0, false)
	_check(_events == [["radar_clear", 100]], "Le radar suit la vitesse entière affichée au compteur")
	_reset()
	_run.speed = 92.0
	_spawn("radar", 0.1, 1.0)
	_run.step(0.2, 0.0, false)
	_check(_events.is_empty() and _run.score == floori(_run.distance) and _run.combo_hundredths == 100,
		"Le radar mesure la vitesse de sa propre voie")
	_reset()
	_run.distance = 33.0
	_run.speed = 94.0
	_run.combo_hundredths = 145
	_spawn("radar")
	_run.step(FRAME, 0.0, false)
	_check(_run.score == 0 and _events == [["speeding", -33]] and _run.combo_hundredths == 100,
		"Une amende respecte les planchers du score et du combo et signale les points réellement retirés")
	for lane_count in [2, 3]:
		for lane in Run.LANES:
			_reset()
			_run.lane_x = lane
			_run.speed = 65.0
			var radar := _spawn("radar", 0.1, -0.5 if lane_count == 2 else 0.0)
			radar.lane_count = lane_count
			radar.speed_limit = 70
			_run.step(0.2, 0.0, false)
			var expected := [["radar_clear", 100]] if lane_count == 3 or lane <= 0 else []
			_check(_events == expected, "Un radar de %d voies contrôle la voie %d si elle est couverte" % [lane_count, lane])


func _test_radar_jump() -> void:
	for spring in [false, true]:
		_reset()
		_run.spawns._next_road_item_z = INF
		_run._traffic._next_spawn = INF
		_run.distance = 500.0
		_run.speed = 80.0
		_run.target_speed = 80.0
		_run.spring_ready = spring
		_spawn("ramp")
		var radar := _spawn("radar", 16.0)
		radar.speed_limit = 70
		for tick in 60:
			_run.step(FRAME, 0.0, false)
			if radar.passed:
				break
		var radar_top := Models.model("radar", radar).get_aabb().end.y
		_check(radar.passed and _run.jump_height > 0.0 and (_run.jump_height > radar_top) == spring,
			"Le saut simple et le saut avec ressort passent de part et d’autre du haut du portique")
		var expected := [["spring_jump", 220]] if spring else [["jump", 110], ["speeding", -100]]
		_check(_events == expected, "Le radar sanctionne uniquement le bus qui passe sous le haut du portique")


func _test_rockfall() -> void:
	_reset()
	_run.health = 0.5
	var rock := _spawn("rockfall")
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 0.0 and _run.phase == "stopping" and _events == [["rockfall", 0]],
		"Un éboulis coûte un demi-cœur et peut terminer la course")
	_check(rock.passed and not rock.collected, "L’éboulis reste sur la route après le choc")
	_reset()
	_run.speed = 93.0
	_spawn("ramp")
	rock = _spawn("rockfall", 14.0)
	for i in 12:
		_run.step(0.1, 0.0, false)
	_check(rock.passed and _run.health == 3.0 and ["jump", 110] in _events and ["dodge", 11] in _events
		and _run.combo_hundredths == 110, "Un saut assez haut franchit l’éboulis sans gain de combo supplémentaire")


func _test_hypnosis() -> void:
	_reset()
	_run.spawns._next_road_item_z = INF
	_run._traffic._next_spawn = INF
	_spawn("hypnosis")
	_run.step(FRAME, 0.0, false)
	var contact_distance := _run.distance
	_check(_events == [["hypnosis", 0]] and is_equal_approx(_run.hypnosis_distance_remaining, 150.0),
		"Le premier contact lance 150 mètres d’hypnose")
	_run.step(FRAME, 1.0, false, 1.0)
	_check(_run.steer < 0.0 and _run.depth_offset == 0.0 and _run.target_speed < 70.0 and _run.braking,
		"Droite et avant deviennent gauche et arrière avec freinage à la butée proche")
	var previous_target := _run.target_speed
	_run.step(0.2, -1.0, false, -1.0, true)
	_check(_run.steer > 0.0 and _run.depth_offset == Run.SOLO_DEPTH_OFFSET and _run.target_speed > previous_target
		and not _run.braking, "Gauche et arrière deviennent droite et avant avec hausse de la consigne en butée")
	previous_target = _run.target_speed
	_run.step(FRAME, 0.0, true)
	_check(_run.depth_offset == Run.SOLO_DEPTH_OFFSET and _run.target_speed > previous_target and not _run.braking,
		"Le bouton de frein commande l’avance et augmente la consigne en butée sous hypnose")
	_run.speed = 0.0
	_run.target_speed = 0.0
	var distance_left := _run.hypnosis_distance_remaining
	_run.step(0.2, 0.0, false)
	_check(_run.hypnosis_distance_remaining == distance_left, "Le compteur d’hypnose reste fixe à l’arrêt")
	_run.speed = 70.0
	_run.target_speed = 70.0
	_drive_until_distance(contact_distance + 149.0)
	_check(_run.hypnosis_distance_remaining > 0.0, "L’hypnose dure encore juste avant les 150 mètres")
	_drive_until_distance(contact_distance + 150.0)
	_run.step(FRAME, 1.0, false, 1.0)
	_check(_run.hypnosis_distance_remaining == 0.0 and _run.steer > 0.0 and _run.depth_offset == Run.SOLO_DEPTH_OFFSET
		and not _run.braking and _run.target_speed > 70.0,
		"Les commandes retrouvent leur sens après les 150 mètres")

	_reset()
	_spawn("hypnosis")
	_run.step(FRAME, 0.0, false)
	_run.road_z = Run.Road.stop_z(1) - 80.0
	_run.step(FRAME, 0.0, true, -1.0, true)
	_check(_run.phase == "driving", "Les commandes de frein inversées ne demandent pas l’arrêt au quai")
	_run.step(FRAME, 0.0, false, 1.0)
	_check(_run.phase == "pulling_in", "Sous hypnose, une pression sur l’accélérateur peut demander le quai")
	_reset()
	_check(_run.hypnosis_distance_remaining == 0.0, "Le départ suivant efface l’hypnose")


func _test_stop_sign() -> void:
	_reset()
	_run.spawns._next_road_item_z = INF
	_run._traffic._next_spawn = INF
	_run.speed = Run.ROCKET_SPEED
	_run.rocket_remaining = 100.0
	_spawn("stop_sign")
	_run.step(0.01, 0.0, false)
	_check(_events == [["stop_sign", 0]] and _run.rocket_remaining == 0.0 and _run.braking,
		"Le STOP annule la propulsion et enclenche immédiatement le freinage")
	for i in 119:
		_run.step(FRAME, 0.0, false, 1.0)
	_check(_run.speed > 0.0 and _run.braking, "Le bus roule encore juste avant les deux secondes")
	_run.step(FRAME, 0.0, false, 1.0)
	_check(is_zero_approx(_run.speed) and _run.health == Run.MAX_HEALTH and _run.phase == "driving",
		"Le STOP immobilise le bus en deux secondes même avec l’accélérateur enfoncé")
	_run.step(FRAME, 0.0, false)
	_check(_run.speed > 0.0 and not _run.braking and _events == [["stop_sign", 0]],
		"Le régulateur remet le bus en marche après l’arrêt complet")
	_reset()
	_spawn("stop_sign", 0.1, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(not _run.braking and _events.is_empty(), "Le STOP laisse passer le bus dans une autre voie")


func _test_combo() -> void:
	_reset()
	_run.combo_hundredths = 105
	_spawn("barrier", -4.6, -1.0)
	_spawn("oil", -4.6, 1.0)
	_spawn("ticket", -4.6, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events == [["dodge", 22]],
		"Deux obstacles esquivés dans le même sous-pas rapportent chacun 11 points, sans gain de combo")
	_run.step(0.2, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events.size() == 1 and _run.score == floori(_run.distance) + 22,
		"Chaque obstacle compte une fois et les mètres gardent leur valeur")
	_spawn("cone", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events.back() == ["cone", 0], "Un cône sans perte de vie préserve le combo")

	_spawn("rocket", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.rocket_remaining == 0.0 and _run.combo_hundredths == 110 and _events.back() == ["rocket", 0],
		"La fusée fait monter le combo au ramassage")
	_check(_run.release_spell() and _run.rocket_remaining == 400.0 and _events.back() == ["spell_rocket", 0],
		"La commande déclenche les 400 mètres sans nouveau gain")
	_run.rocket_remaining = 0.0
	_run.scoring._shoulder_metres = 8.0
	var earned_points := _run.score - floori(_run.distance)
	_spawn("barrier", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 2.75 and _run.combo_hundredths == 100 and _run.scoring._shoulder_metres == 0.0
		and _run.score - floori(_run.distance) == earned_points, "Un dégât réinitialise le combo et préserve les points acquis")
	_spawn("ticket", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events.back() == ["ticket", 126], "Le premier bonus après un choc repart de ×1,0")
	_reset()
	_check(_run.combo_hundredths == 100 and _run.score == 0, "Une nouvelle course repart à ×1,0")


func _test_lap_combo() -> void:
	for full_life in [true, false]:
		_reset()
		_run.spawns._next_road_item_z = INF
		_run._traffic._next_spawn = INF
		_run.health = Run.MAX_HEALTH if full_life else Run.MAX_HEALTH - 0.25
		_run.combo_hundredths = 125
		_run.road_z = Run.Road.z_for_lap(2) - 0.1
		_run.world_heading = atan(Run.road_slope(_run.road_z))
		_run.step(FRAME, 0.0, false)
		_run.step(FRAME, 0.0, false)
		var expected_combo := 135 if full_life else 125
		var expected_points := 338 if full_life else 313
		_check(_run.lap == 2 and _run.combo_hundredths == expected_combo and _events == [["lap", expected_points]],
			"La borne rapporte 250 points de base et 0,1 au combo seulement avec tous les cœurs")


func _test_grounded_props() -> void:
	_reset()
	var road := RoadView.new()
	_tree.root.add_child(road)
	var camera := road._stage.camera
	camera.look_at_from_position(Vector3(0, 5, 0), Vector3(0.3, 5, -1))
	for kind: String in ["cone", "barrier", "hypnosis", "stop_sign", "rockfall", "jackie_hotdog", "broken_bus", "broken_car"]:
		_run.spawns.add_object(0.0, 8.0, kind)
	_run.spawns.add_shoulder_hazard(1.0, 8.0, "barrier")
	for distance: float in [8.0, 90.0]:
		for object in _run.objects:
			object.z = distance
		road._update_props(_run)
		for object in _run.objects:
			var prop: MeshInstance3D = road._visible_props[object.id]
			var bounds := RoadView.TrafficView._geometry_bounds(prop)
			var foot := prop.to_global(Vector3.UP * bounds.position.y)
			var level := RoadView.TerrainGrid.GROUND_Y if object.get("shoulder", false) else 0.0
			var normal := Vector3.UP - RoadView.Biomes.ground_bend_gradient(foot, camera)
			_check(absf(foot.y - level - RoadView.Biomes.ground_bend(foot, camera)) < 0.001
				and prop.global_basis.y.angle_to(normal) < 0.001,
				"%s suit la chaussée à %.0f m" % [object.type, distance])
	road.free()


func _test_shoulder_hazard() -> void:
	_reset()
	var shoulder := (_run.road_half_width + _run.drivable_half_width) * 0.5 / Run.LANE_WIDTH
	_run.spawns.add_object(shoulder, -4.6, "barrier", {"shoulder": true})
	var barrier: Dictionary = _run.objects.back()
	_run.step(FRAME, 0.0, false)
	_check(barrier.get("shoulder", false) and barrier.passed and _events.is_empty() and _run.combo_hundredths == 100,
		"Rester sur la chaussée en passant un obstacle d’accotement préserve le combo")
	_run.lane_x = barrier.lane
	barrier.z = 0.1
	barrier.passed = false
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 2.75 and _events == [["barrier", 0]], "Une collision sur l’accotement coûte un quart de cœur")


func _drive_until_distance(target: float) -> void:
	for tick in 600:
		if _run.distance >= target:
			return
		_run.step(FRAME, 0.0, false)
	_check(false, "Le bus atteint %.1f mètres" % target)


func _test_shoulder_combo() -> void:
	_reset()
	_run.spawns._next_road_item_z = INF
	_run._traffic._next_spawn = INF
	_run.combo_hundredths = 130
	_run.lane_x = 1.7
	_drive_until_distance(6.0)
	_check(_run.shoulder_contact > 0.0 and _run.combo_hundredths == 130, "Six mètres sur l’accotement ne suffisent pas")

	_run.lane_x = 0.0
	_run.world_heading = atan(Run.road_slope(_run.road_z))
	_drive_until_distance(_run.distance + 12.0)
	_check(_run.shoulder_contact == 0.0 and _run.combo_hundredths == 130, "Les mètres sur la chaussée ne sont pas comptés")

	_run.lane_x = 1.7
	_run.world_heading = atan(Run.road_slope(_run.road_z))
	_drive_until_distance(_run.distance + 5.0)
	_check(_run.combo_hundredths == 120 and _run.score == floori(_run.distance),
		"Les mètres d’accotement se cumulent et retirent un dixième sans toucher au score")
	_drive_until_distance(_run.distance + 33.0)
	_check(_run.combo_hundredths == 100, "Le combo s’arrête à ×1,0 après plusieurs tranches de dix mètres")

	_reset()
	_run.combo_hundredths = 120
	_run.scoring._shoulder_metres = 9.9
	_run.lane_x = 1.1
	_run.world_heading = atan(Run.road_slope(_run.road_z)) + 0.22
	_run.step(FRAME, 0.0, false)
	_check(_run.shoulder_contact > 0.0 and _run.shoulder_contact < 0.25
		and _run.rear_wheels.all(func(wheel: Dictionary) -> bool: return wheel.contact == 0.0)
		and _run.combo_hundredths == 110, "Un seul pneu avant qui mord sur l’accotement suffit")

	_reset()
	_run.lane_x = 1.7
	_run.speed = Run.ROCKET_SPEED
	_run.rocket_remaining = 100.0
	_run.jumps.take_off()
	_drive_until_distance(20.0)
	_check(_run.jump_height > 0.0 and _run.shoulder_contact == 0.0 and _run.combo_hundredths == 110,
		"Vingt mètres au-dessus de l’accotement ne coûtent aucun dixième")
