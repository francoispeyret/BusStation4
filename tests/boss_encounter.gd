extends SceneTree

const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const BossView := preload("res://view/boss_view.gd")
const TaxiModel := preload("res://view/taxi_model.gd")
const RoadView := preload("res://view/road_view.gd")
const Section := preload("res://view/biomes/road_section.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const BOSS_LAP := Run.TAXI_BOSS_LAP
const FRAME := 1.0 / 60.0

var _run := Run.new()
var _events: Array[String] = []
var _failed := false


func _initialize() -> void:
	await process_frame
	_run.event_happened.connect(func(kind: String, _points: int): _events.append(kind))
	_test_scheduled_arrival()
	_test_scenery_on_arrival()
	_test_road_and_victory()
	_test_hotdogs()
	_test_launcher()
	_test_barrage()
	if not _failed:
		print("Boss vérifié au tour %d : approche, dialogue, salves, reprise et déblocage des boucliers." % BOSS_LAP)
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _begin(seed_value := 41) -> void:
	_run.start(seed_value)
	var route: Array[String] = []
	route.resize(BOSS_LAP - 1)
	route.fill("hills")
	route.append_array(["city", "forest", "city"])
	_run.set_route(route)
	_events.clear()
	_run.road_z = Run.Road.z_for_lap(BOSS_LAP) - 0.10
	_run._traffic.add_vehicle("car", -1, 0.0, 40.0)
	_drive_for(FRAME, 0.0)


func _drive_for(seconds: float, lane: float) -> void:
	for i in ceili(seconds / FRAME):
		_run.lane_x = lane
		_run.world_heading = atan(Run.road_slope(_run.road_z))
		_run.step(FRAME, 0.0, false)


func _place_marker() -> void:
	_run.spawns.add_object(0.0, 0.8, "boss_bicycle")


func _start_combat() -> void:
	_drive_for(Taxi.ENTRANCE_SECONDS + FRAME, 0.0)
	_run.continue_boss_dialogue()


func _test_scenery_on_arrival() -> void:
	var road := RoadView.new()
	root.add_child(road)
	road.set_detail(0)
	_run.start_level_test(BOSS_LAP - 2, 41)
	_run.spawns.clear_objects()
	_run.road_z = Run.Road.stop_z(BOSS_LAP - 1) - Run.Road.STOP_CLEAR_BEFORE - 1.0
	_run._traffic.advance(_run, FRAME, 0.0, true)
	_check(_run.traffic.is_empty(), "La circulation ne se renouvelle pas au-delà du dernier quai avant le taxi.")
	_check(not _run.spawns.add_object(0.0, 180.0, Run.RoadHazards.DELIVERY_BOX, {}, true),
		"Même les cartons autorisés près des quais restent hors du tour du boss.")
	_run.road_z = Run.Road.z_for_lap(BOSS_LAP) - 0.10
	_run.spawns.fill()
	road.render_run(_run)
	_check(_run.boss == null and road._visible_props.is_empty(),
		"La ville est déjà dégagée avant que le bus franchisse la borne du taxi.")
	# Une sauvegarde antérieure au dégagement des voies contient déjà des rangées.
	var data: Dictionary = bytes_to_var(Snapshot.encode(_run))
	data._objects.append({"type": "cone", "id": 42, "lane": 0.0, "z": 45.0, "passed": false})
	var restored := Snapshot.decode(var_to_bytes(data))
	_check(restored != null and restored.objects.is_empty(), "La reprise dégage la première image avant le taxi.")
	var index := floori(_run.road_z / Section.CHUNK)
	var town: Section = road._chunks[index]
	var ahead := road._next_section
	_drive_for(FRAME, 0.0)
	road.render_run(_run)
	_check(_run.boss != null and town == road._chunks[index] and ahead == road._next_section,
		"L’entrée du taxi conserve la ville et le tronçon en préparation.")
	_run.set_route(["hills"])
	road.render_run(_run)
	_check(town != road._chunks[index] and ahead != road._next_section,
		"Un nouveau parcours invalide aussi le décor en attente.")

	_run.start(41)
	_run.road_z = Run.Road.z_for_lap(Run.ALIEN_BOSS_LAP) - 0.10
	_drive_for(FRAME, 0.0)
	road.render_run(_run)
	index = floori(_run.road_z / Section.CHUNK)
	var mesa: Section = road._chunks[index]
	_run.encounters.finish_outro()
	road.render_run(_run)
	_check(_run.boss == null and road._chunks[index] == mesa,
		"La fin de la rencontre avec la soucoupe conserve le relief déjà visible.")
	road.free()


func _test_scheduled_arrival() -> void:
	for seed_value in [19, 27, 41]:
		_run.start(seed_value)
		_check(_run.lap == 1 and _run.biome == "hills" and _run.boss == null,
			"Le premier tour de la partie se déroule dans les Collines sans boss.")
		_check(_run.biome_for_lap(BOSS_LAP) == "city", "La Grande ville est annoncée quels que soient les tirages.")
	_events.clear()
	var marker := Run.Road.z_for_lap(BOSS_LAP)
	var arrived_early := false
	var early_shield := false
	var early_objects := false
	for i in 7200 * (BOSS_LAP - 1):
		_run.traffic.clear()
		for object in _run.objects:
			early_shield = early_shield or object.type == "shield"
			early_objects = early_objects or _run.road_z + object.z >= marker
			object.passed = true
		_run.step(FRAME, 0.0, false)
		if _run.road_z >= marker:
			break
		arrived_early = arrived_early or _run.boss != null
	_check(not early_shield and not _events.has("shield"), "Aucun bouclier ne jonche la route avant le taxi.")
	_check(not early_objects, "Les motifs ordinaires ne débordent pas sur le tour du taxi.")
	_check(not arrived_early, "Le taxi attend le franchissement de la borne du tour %d." % BOSS_LAP)
	_check(_run.lap == BOSS_LAP and _run.biome == "city" and _run.boss != null and _events.count("boss_started") == 1,
		"La course ordinaire déclenche le taxi au début du tour %d." % BOSS_LAP)


func _test_road_and_victory() -> void:
	_begin()
	_check(_run.boss != null and _run.boss.health == 10 and _events.count("boss_started") == 1,
		"L'entrée en Grande ville déclenche le combat avec dix points de vie.")
	if _run.boss == null:
		return
	_check(_run.phase == "boss_intro" and _run.boss.entrance_progress < 0.01 and _run.objects.is_empty(),
		"L'arrivée commence sur une chaussée libre.")
	var starting_z := _run.road_z
	_drive_for(Taxi.ENTRANCE_DRIFT_AT - 0.10, 0.0)
	_check(_run.road_z > starting_z and not _events.has("boss_drift") and _run.objects.is_empty(),
		"Le bus continue de rouler pendant l'approche silencieuse.")
	_drive_for(Taxi.LAUGH_AT - Taxi.ENTRANCE_DRIFT_AT + 0.20, 0.0)
	_check(_events.count("boss_drift") == 1 and _events.count("boss_laugh") == 1
		and _run.boss.entrance_progress < 1.0
		and _run.boss.projectiles.is_empty(), "Le rire accompagne le drift avant les premiers tirs.")
	_drive_for(Taxi.ENTRANCE_SECONDS - Taxi.LAUGH_AT, 0.0)
	var dialogue_start := _run.time
	var dialogue_z := _run.road_z
	_run.step(0.2, 1.0, true)
	_check(_run.phase == "boss_dialogue" and _run.time == dialogue_start and _run.road_z == dialogue_z
		and _run.speed == 0.0 and _run.boss.projectiles.is_empty() and _run.objects.is_empty(),
		"Le dialogue suspend la conduite et les attaques jusqu'à la confirmation.")
	_run.continue_boss_dialogue()
	_check(_run.phase == "driving", "La confirmation rend les commandes au joueur.")
	_check(_run.traffic.is_empty() and _run.objects.any(func(object): return object.type == "boss_bicycle"),
		"Les premières marques apparaissent après avoir dégagé le trafic.")
	_check(_run.biome_for_lap(BOSS_LAP + 18) == "city", "Le rendu anticipe une ville continue.")
	_run.road_z = Run.Road.stop_z(BOSS_LAP) - 50.0
	_check(not _run.can_request_stop(), "La course ne quitte pas le combat pour un arrêt.")
	var frozen_progress := _run.lap_progress
	var completed := _events.count("lap")
	_run.road_z = Run.Road.z_for_lap(BOSS_LAP + 1) - 0.10
	_run.speed = 48.0
	_drive_for(FRAME, 0.0)
	_check(_run.lap == BOSS_LAP and _run.road_lap() == BOSS_LAP + 1 and _run.biome == "city"
		and _run.biome_for_lap(BOSS_LAP + 1) == "city" and _events.count("lap") == completed
		and _run.lap_progress == frozen_progress, "Une borne physique prolonge la ville et fige le tour du taxi.")
	_check(_run.objects.all(func(object): return object.type in ["boss_bicycle", "pothole", "ramp"]),
		"Seuls les vélos blancs, nids-de-poule et tremplins restent sur la route.")
	_run.boss._next_mark = INF
	_run.boss._next_attack = INF

	_run.objects.clear()
	_place_marker()
	_drive_for(0.15, 1.0)
	_check(not _events.has("boss_bicycle"), "La marque ne se déclenche pas quand le bus passe à côté.")
	_run.objects.clear()
	_place_marker()
	_drive_for(FRAME, 0.0)
	_check(_events.count("boss_bicycle") == 1 and _run.boss.projectiles.size() == 1
		and _run.boss.projectiles[0].kind == "bicycle" and _run.boss.health == 10,
		"Un passage sur la marque lance un seul vélo avant l'impact.")
	_drive_for(0.72, 0.0)
	_check(_run.boss.health == 9 and _run.boss.invulnerability > 5.9
		and _run.boss.invulnerability <= 6.0, "Le premier impact protège le taxi exactement six secondes.")
	_drive_for(5.0, 0.0)
	_place_marker()
	_drive_for(0.74, 0.0)
	_check(_run.boss.health == 9 and _events.count("boss_hit") == 1,
		"Un deuxième vélo lancé pendant la protection ne fait aucun dégât.")

	var crossing_lap := 0
	var scene := RoadView.new()
	root.add_child(scene)
	scene.set_detail(0)
	for strike in range(2, 11):
		_drive_for(_run.boss.invulnerability + FRAME, 1.0)
		_run.objects.clear()
		if strike == 10:
			# La dernière attaque atterrit assez près de la borne pour la franchir pendant le crash.
			crossing_lap = _run.road_lap() + 1
			_run.road_z = Run.Road.z_for_lap(crossing_lap) - 25.0
			_run.speed = 62.0
			scene.render_run(_run)
		_place_marker()
		_drive_for(0.74, 0.0)
		_check(_run.boss.health == 10 - strike, "L'impact %d retire un point de vie." % strike)
	_check(_events.count("boss_defeated") == 1 and not _run.boss.active and _run.boss.projectiles.is_empty(),
		"Le dixième impact termine le combat et retire les projectiles.")
	_check(_run.phase == "boss_outro" and not _run.finished and _run.objects.is_empty()
		and _run.biome_for_lap(_run.lap + 1) == "city", "La caméra reste dans la ville pour filmer le crash.")
	_run.spawns.fill()
	_check(_run.objects.is_empty(), "La génération ordinaire reprend après la scène de victoire.")
	var outro_boss := _run.boss as Taxi
	var lot := outro_boss.crash_lot
	var chunk_index := floori(float(lot.section_start) / Section.CHUNK)
	var section: Section = scene._chunks.get(chunk_index)
	var loft: MultiMeshInstance3D
	if section:
		loft = section.population._crash_lofts.get(lot.row)
	_check(loft != null and loft.visible, "La parcelle visée contient déjà l'immeuble intact avant la finale.")
	scene.render_run(_run)
	_check(section != null and scene._chunks.get(chunk_index) == section and loft != null and not loft.visible,
		"La finale prend en charge ce seul immeuble sans reconstruire le tronçon.")
	var start_pose := outro_boss.outro_taxi_pose(0.0)
	var contact := outro_boss.outro_taxi_pose(Taxi.CRASH_AT)
	_check(is_equal_approx(start_pose.z, outro_boss.crash_start_z) and contact.z > start_pose.z \
		and absf(lot.face_x - contact.x) < absf(lot.face_x - start_pose.x),
		"Le taxi poursuit sa trajectoire du combat vers la façade choisie.")
	var score := _run.score
	var outro_road_z := _run.road_z
	_run.end_run()
	_drive_for(1.05, 0.0)
	_check(not _run.finished and _run.boss.crash_progress == 0.0
		and _events.count("boss_scream") == 1 and not _events.has("boss_crash"),
		"Le taxi hurle pendant sa sortie de route, avant l'impact.")
	_drive_for(1.65, 0.0)
	_check(not _run.finished and _run.boss.crash_progress > 0.0 and _events.count("boss_crash") == 1
		and _events.count("boss_explosion") >= 2, "Le choc déclenche l'effondrement et les explosions successives.")
	_drive_for(2.3, 0.0)
	_check(not _run.finished and _run.phase == "driving" and _run.boss == null
		and outro_boss.exit_progress == 1.0 and outro_boss.crash_progress == 1.0,
		"La conduite reprend seulement après la fin de l'effondrement.")
	_check(_run.boss_for_scenery() == outro_boss, "Les débris restent visibles à la reprise de la conduite.")
	scene.render_run(_run)
	_check(section != null and scene._chunks.get(chunk_index) == section and loft != null and not loft.visible,
		"La reprise conserve le tronçon du crash et l'immeuble reste au sol.")
	_check(_events.count("boss_explosion") == 3 and _events.count("boss_outro_finished") == 1
		and _run.score >= score and _run.road_z - outro_road_z <= 23.0 and _run.health == 3.0
		and _events.count("lap") == completed, "La scène de victoire conserve le tour et ses récompenses.")
	_check(_run.lap == BOSS_LAP and _run.road_lap() == crossing_lap and _run.biome == "city"
		and _run.biome_for_lap(crossing_lap + 1) == "forest"
		and _run.biome_for_lap(crossing_lap + 2) == "city", "La sortie du combat retrouve l'ordre des destinations.")
	_check(_run.objects.any(func(object): return object.type in ["cone", "boost", "oil", "repair"])
		and not _run.objects.any(func(object): return object.type == "boss_bicycle"), "Les objets habituels reviennent.")
	var resumed_at := _run.road_z
	_drive_for(0.5, 0.0)
	_check(_run.road_z > resumed_at and _run.speed > 0.0 and not _run.traffic.is_empty(),
		"Le bus réaccélère et les véhicules reviennent sur la route.")
	_run.road_z = outro_boss.scenery_end_z
	_drive_for(FRAME, 0.0)
	_check(_run.boss_for_scenery() == null, "Les débris sont libérés une fois le crash dépassé.")
	scene.render_run(_run)
	_check(not scene._chunks.has(chunk_index), "Le tronçon est hors du décor quand les débris sont libérés.")
	scene.free()
	_run.road_z = Run.Road.stop_z(crossing_lap) - 60.0
	_check(_run.can_request_stop(), "Le quai reste desservi après le décalage entre la borne et le tour.")
	_run.road_z = Run.Road.z_for_lap(crossing_lap + 1) - 0.10
	_run.speed = 70.0
	_drive_for(FRAME, 0.0)
	_check(_run.lap == BOSS_LAP + 1 and _events.count("lap") == completed + 1 and _run.biome == "forest",
		"La première borne après le combat reprend au tour suivant et récompense une seule fois.")
	_check_shield_loot(true)
	_run.start(41)
	_check(_run.boss == null and not _run.shield_active, "Une nouvelle partie réinitialise le combat et les protections.")
	_check_shield_loot(false)


func _check_shield_loot(after_victory: bool) -> void:
	# Échantillonner le butin loin de la zone de dégagement d’un arrêt.
	_run.road_z = Run.Road.z_for_lap(_run.road_lap()) + 55.0
	var shield: Array[Dictionary] = []
	for draw in 200:
		_run.objects.clear()
		_run.spawns.add_loot(0.0, 1.0)
		shield = _run.objects.filter(func(object): return object.type == "shield")
		if not shield.is_empty():
			break
	_check(after_victory == (not shield.is_empty()),
		"Le tirage peut générer un bouclier uniquement après la victoire dans cette partie.")
	if after_victory and not shield.is_empty():
		_run.objects.assign(shield)
		_run.traffic.clear()
		_drive_for(FRAME, shield[0].lane)
		_check(_run.shield_active and _events.count("shield") == 1, "Le bus peut ramasser le bouclier après le crash.")


func _test_hotdogs() -> void:
	_begin()
	if _run.boss == null:
		return
	_start_combat()
	_run.objects.clear()
	_run.boss._next_mark = INF
	var test_hotdog := {"lane": 0.0, "z": 0.0, "height": 1.0}
	_run.lane_x = 0.68
	_check(_run.boss._touches_bus(test_hotdog, _run), "Un hot-dog couvre le bord de sa voie.")
	_run.lane_x = 1.0
	_check(not _run.boss._touches_bus(test_hotdog, _run), "Le milieu de la voie voisine reste sûr.")
	_drive_for(2.3, 0.0)
	_check(is_zero_approx(_run.boss.lane), "Le taxi géant reste centré sur la chaussée.")
	_check(_run.boss.attack_warning > 0.0 and absf(_run.boss.target_lane) < 0.01,
		"L'annonce choisit la position actuelle du bus.")
	_drive_for(0.85, 1.0)
	_check(_run.boss.projectiles.any(func(shot): return shot.kind == "hotdog" and absf(shot.target_lane) < 0.01),
		"Le hot-dog conserve sa cible lorsque le bus change de voie.")
	_drive_for(1.3, 1.0)
	_check(_run.health == 3.0 and not _events.has("boss_player_hit"), "Un changement de voie permet d'esquiver.")
	_run.combo_hundredths = Run.BASE_COMBO_HUNDREDTHS + 50
	_drive_for(5.2, 1.0)
	_check(_run.health == 2.75 and _events.count("boss_player_hit") == 1
		and _run.combo_hundredths == Run.BASE_COMBO_HUNDREDTHS,
		"Un hot-dog retire un quart de cœur et réinitialise le combo.")
	_run.health = 0.25
	_drive_for(5.2, 1.0)
	_check(_run.phase == "stopping" and _run.boss.attack_warning == 0.0 and _run.boss.projectiles.is_empty(),
		"Le dernier quart de cœur déclenche l'arrêt du bus et termine les attaques.")


func _test_launcher() -> void:
	_begin()
	var view := BossView.new()
	var camera := Camera3D.new()
	root.add_child(camera)
	root.add_child(view)
	camera.position = Vector3(0, 12.9, 13.3)
	view.render_run(_run, camera, false)
	var model := view._actor.get_node("TaxiRig") as TaxiModel
	_check(is_zero_approx(model._lid.rotation.x) and model._wheels.size() == 4,
		"Le taxi arrive coffre fermé sur ses quatre roues.")
	_start_combat()
	_run.objects.clear()
	var boss := _run.boss as Taxi
	boss._next_mark = INF
	_drive_for(0.90, 0.0)
	view.render_run(_run, camera, false)
	_check(is_zero_approx(model._lid.rotation.x), "Le coffre attend les deux dernières secondes.")
	_drive_for(0.60, 0.0)
	view.render_run(_run, camera, false)
	var angle := model._lid.rotation.x
	_check(angle < 0.0 and angle > TaxiModel.OPEN_ANGLE and boss.attack_target_lanes.is_empty(),
		"Le coffre commence à s’ouvrir avant de verrouiller la cible.")
	var saved := Snapshot.encode(_run)
	_drive_for(1.25, 0.1)
	view.render_run(_run, camera, false)
	_check(is_equal_approx(model._lid.rotation.x, TaxiModel.OPEN_ANGLE)
		and model._loaded[0].is_visible_in_tree() and not model._loaded[1].visible,
		"Un tir simple présente un seul hot-dog dans le coffre ouvert.")
	# Placer volontairement les trois cibles à droite, dans un ordre différent des sorties.
	boss.invulnerability = 2.0
	boss.attack_target_lanes.assign([1.0, 0.1, 2.0])
	_run.time = boss._launch_at - 0.00001
	view.render_run(_run, camera, false)
	var slots: Array[Transform3D] = []
	for dog in model._loaded:
		slots.append(dog.global_transform)
	_check(slots[0].origin.distance_to(slots[1].origin) > 1.0 and slots[1].origin.distance_to(slots[2].origin) > 1.0,
		"Une salve dispose de trois sorties distinctes.")
	_run.time = boss._launch_at
	boss._advance_attack(_run)
	view.render_run(_run, camera, false)
	_check(view._projectiles.size() == 3 and not model._loaded[0].visible and model._burst.is_visible_in_tree(),
		"Les projectiles remplacent le chargement à l’instant du tir.")
	for shot in boss.projectiles:
		var slot: int = [0.1, 1.0, 2.0].find(shot.target_lane)
		_check(view._projectiles[shot.id].global_transform.is_equal_approx(slots[slot]),
			"Chaque hot-dog part de sa position dans le coffre.")
	view.reduced_motion = true
	view.render_run(_run, camera, false)
	_check(not model._burst.visible and not view._actor.get_node("TwinExhaust").visible
		and is_equal_approx(model._lid.rotation.x, TaxiModel.OPEN_ANGLE),
		"Les animations réduites conservent le geste utile sans étincelles ni fumée.")
	view.reduced_motion = false
	# Une interception précoce en coop ne doit pas refermer brutalement le coffre.
	boss.projectiles.clear()
	_drive_for(0.45, -1.0)
	view.render_run(_run, camera, false)
	_check(model._lid.rotation.x > TaxiModel.OPEN_ANGLE and model._lid.rotation.x < 0.0,
		"Le coffre se rabat après la salve.")
	_drive_for(0.45, -1.0)
	view.render_run(_run, camera, false)
	_check(is_zero_approx(model._lid.rotation.x) and not model._launcher.visible, "Le coffre se referme entièrement.")
	_check(_events.count("taxi_trunk_open") == 1 and _events.count("taxi_trunk_close") == 1,
		"Un seul son par mouvement du coffre, quel que soit le nombre de tirs.")
	var resumed := Snapshot.decode(saved)
	_check(resumed != null, "Relecture de la sauvegarde en pleine ouverture.")
	if resumed:
		view.render_run(resumed, camera, false)
		model = view._actor.get_node("TaxiRig") as TaxiModel
		_check(is_equal_approx(model._lid.rotation.x, angle), "La reprise restitue l’angle exact du coffre.")
		resumed.boss.stop_attacks()
		view.render_run(resumed, camera, false)
		_check(is_zero_approx(model._lid.rotation.x), "L’arrêt du combat annule aussi l’ouverture.")
	view.free()
	camera.free()


func _protected_attack(seed_value: int) -> Array[float]:
	_begin(seed_value)
	_start_combat()
	_run.objects.clear()
	_run.boss._next_mark = INF
	_place_marker()
	_drive_for(0.74, 0.0)
	var lanes: Array[float] = []
	var warning: Array[float] = []
	for i in 240:
		_drive_for(FRAME, 0.0)
		if _run.boss.attack_warning > 0.0:
			warning.assign(_run.boss.attack_target_lanes)
		if _events.has("boss_barrage") or _events.has("boss_attack"):
			break
	var launched_at := -1.0
	for shot in _run.boss.projectiles:
		if shot.kind != "hotdog":
			continue
		if launched_at < 0.0:
			launched_at = shot.launched_at
		_check(shot.launched_at == launched_at and not lanes.has(shot.target_lane),
			"Une salve envoie tous les hot-dogs en même temps vers des voies distinctes.")
		lanes.append(shot.target_lane)
	_check(not lanes.is_empty() and _run.boss.invulnerability > 0.0, "Le tir testé a lieu pendant la protection.")
	if lanes.size() > 1:
		_check(_events.count("boss_barrage") == 1 and not _events.has("boss_attack") and warning == lanes,
			"Un signal annonce les cibles de la salve avant son départ.")
		var avoidable := false
		for lane: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
			avoidable = avoidable or lanes.all(func(target: float): return absf(target - lane) > 0.85)
		_check(avoidable, "Au moins une voie permet d'éviter la salve.")
	return lanes


func _test_barrage() -> void:
	var single := false
	var barrage_seed := -1
	var barrage: Array[float] = []
	for seed_value in 16:
		var lanes := _protected_attack(seed_value)
		if lanes.size() == 1:
			single = true
		elif lanes.size() >= 2 and barrage_seed < 0:
			barrage_seed = seed_value
			barrage = lanes
	_check(single and barrage_seed >= 0, "La protection alterne entre tirs simples et salves selon la graine.")
	if barrage_seed >= 0:
		_check(_protected_attack(barrage_seed) == barrage, "La même graine reproduit les cibles de la salve.")
