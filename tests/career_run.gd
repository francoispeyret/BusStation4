extends SceneTree
## Quêtes de la course solo, indépendamment du solde et des achats du profil.

const Run := preload("res://arcade/run.gd")
const Career := preload("res://arcade/career.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const FRAME := 1.0 / 60.0
var failed := false


func _initialize() -> void:
	_test_milestones()
	_test_tickets()
	_test_score()
	_test_boarding()
	_test_distance_and_powers()
	_test_jump_length()
	_test_danger()
	_test_giant()
	_test_bosses()
	_test_legacy()
	if not failed:
		print("Quêtes solo vérifiées en conduite, au quai, devant un géant, en combat et à la reprise.")
	quit(1 if failed else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _solo() -> Run:
	var run := Run.new()
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, {})
	run.objects.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	return run


func _advance(run: Run, frames: int) -> void:
	for i in frames:
		run.step(FRAME, 0.0, false)


func _test_milestones() -> void:
	var quests := Career.new()
	quests.begin({}, 0)
	var completed := {}
	for family in Career.TARGETS:
		for mark: int in Career.TARGETS[family]:
			var id := Career.key(family, mark)
			quests.collect(family, mark - 1 - quests.counts[family])
			_check(not quests.reached.has(id) and quests.targets[family] == mark, "Palier prématuré pour " + id)
			quests.collect(family, 1)
			_check(quests.reached.get(id) == Career.Award.PENDING, "Palier absent pour " + id)
			quests.reached[id] = Career.Award.POINT
			completed[id] = true
			_check(quests.targets[family] == Career.next_target(family, completed), "Cible suivante pour " + id)
		quests.collect(family, 1)
		_check(quests.targets[family] == 0 and quests.reached.size() == completed.size(), "Série terminée pour " + family)
	_check(quests.valid() and quests.reached.values().count(Career.Award.POINT) == 35, "Les 35 paliers dans une course")

	# Franchir plusieurs paliers en un pas, puis sauvegarder après une pénalité.
	var run := _solo()
	run.scoring.record("lap", 50000)
	run.scoring.record("radar", -100)
	var ids := ["score_10000", "score_25000", "score_50000"]
	_check(run.quests.reached.keys() == ids and run.quests.targets.score == 100000,
		"Trois paliers dans l’ordre dès la première course")
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null and copy.quests.reached == run.quests.reached, "Reprise de plusieurs paliers")
	if copy == null:
		return
	copy.quests.begin({}, copy.score)
	copy.quests.record_score(50000)
	_check(copy.quests.reached.keys() == ids, "Aucun doublon après une pénalité")
	copy.quests.record_score(200000)
	_check(copy.quests.reached.size() == 5 and copy.quests.targets.score == 500000, "La course reprise continue la série")

	var next := Career.new()
	next.begin({"score_10000": true, "score_25000": true}, 100000)
	_check(next.reached.keys() == ["score_50000", "score_100000"], "Ignorer les paliers déjà validés sur le profil")


func _test_tickets() -> void:
	var run := _solo()
	for i in 9:
		run.spawns.add_object(run.lane_x, 0.1, "ticket")
		run.step(FRAME, 0.0, false)
	_check(run.quests.counts.tickets == 9 and run.quests.reached.is_empty(), "Neuf tickets sur la route")
	run.scoring._bonus = 9900
	run.spawns.add_object(run.lane_x, 0.1, "ticket")
	run.step(FRAME, 0.0, false)
	_check(run.quests.counts.tickets == 10 and run.quests.reached.has_all(["tickets_10", "score_10000"]),
		"Un même ticket peut valider la collecte et le score")
	run.start(24, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {"tickets_10": true, "score_10000": true})
	_check(run.quests.counts.tickets == 0 and run.quests.counts.score == 0 and run.quests.reached.is_empty()
		and run.quests.targets.tickets == 50 and run.quests.targets.score == 25000,
		"Au départ suivant, seuls les paliers progressent")


func _test_score() -> void:
	# La distance suffit à atteindre le palier, même sans événement de collecte.
	for radar in [false, true]:
		var run := _solo()
		run.distance = 9999.9
		if radar:
			run.spawns.add_object(0.0, 0.1, "radar", {"speed_limit": 40})
		run.step(FRAME, 0.0, false)
		_check(run.score == (9900 if radar else 10000) and run.quests.counts.score == 10000
			and run.quests.reached.has("score_10000"), "Le pic de score précède une éventuelle amende")


func _test_boarding() -> void:
	var run := _solo()
	run.quests.collect("passengers", 9)
	# Au moins un voyageur reste à bord, il ne doit pas compter une deuxième fois.
	run.passengers.aboard.assign([0, 1, 2, 3])
	run.road_z = Run.Road.stop_z(1) - 62.0
	run.world_heading = atan(Run.road_slope(run.road_z))
	run.step(FRAME, 0.0, true)
	_advance(run, ceili((run.stops._service_duration - run._phase_time) / FRAME) + 1)
	for i in 300:
		if run.passengers.boarded > 0.0:
			break
		run.step(FRAME, 0.0, false)
	_check(run.phase == "boarding" and run.passengers.boarded > 0.0 and run.quests.counts.passengers == 9,
		"La desserte en cours n’a pas encore crédité les montées")
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null, "Reprise au milieu de l’embarquement")
	if copy == null:
		return
	_advance(copy, 600)
	_check(copy.served_stop_lap == 1 and copy.quests.counts.passengers == 9 + run.stop_passengers(1)
		and copy.quests.reached.has("passengers_10"), "Seuls les nouveaux voyageurs comptent au départ du quai")


func _test_distance_and_powers() -> void:
	var run := _solo()
	for mark in [2000, 5000]:
		run.distance = mark - 0.01
		run.scoring.update_score()
		var id := Career.key("distance", mark)
		_check(not run.quests.reached.has(id), "Avant le palier " + id)
		run.distance = mark
		run.scoring.update_score()
		_check(run.quests.reached.has(id), "Au palier " + id)
	run.distance = 9999.99
	run.scoring.update_score()
	_check(not run.quests.reached.has("distance_10000"), "Ne pas arrondir la distance au palier supérieur")
	run.distance = 100000
	run.scoring.update_score()
	for mark in Career.TARGETS.distance:
		_check(run.quests.reached.has(Career.key("distance", mark)), "Distance franchie %d" % mark)
	run = _solo()
	run.quests.merge_progress(PackedStringArray(), {"airstyle": 28, "epic": 9, "distance": 100000})
	run.contacts.encounter({"type": "spring"})
	_check(run.quests.counts.distance == 0 and run.quests.counts.airstyle == 28, "Distance remise à zéro et pouvoir routier exclu")
	run.jumps.grant_airstyle(8)
	_check(run.quests.counts.airstyle == 29 and run.quests.counts.epic == 9, "Un tirage épique verrouillé compte seulement pour le total")
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, [Run.EpicSpell.GIGA])
	run.quests.merge_progress(PackedStringArray(), {"airstyle": 29, "epic": 9})
	run.jumps.grant_airstyle(8)
	_check(run.quests.reached.has_all(["airstyle_30", "epic_10"]), "Le GIGA valide les deux objectifs à la réception")


func _test_jump_length() -> void:
	var run := _solo()
	# À 70 km/h, deux sauts de 48 m ne font pas un saut de 50 m.
	for i in 2:
		run.spring_ready = true
		run.jumps.take_off()
		_advance(run, 30)
		run.transport.warp()
		_advance(run, 125)
	_check(run.quests.counts.jump in [47, 48] and not run.quests.reached.has("jump_50"),
		"Ni les warps ni les sauts distincts ne cumulent les mètres en vol")
	run = _solo()
	run.store_spell("balloon")
	run.release_spell()
	_advance(run, 245)
	_check(run.quests.counts.jump == 0, "Le ballon seul n’est pas un saut")
	for kind in ["jump", "double_jump"]:
		run = _solo()
		run.bonuses.apply("super_spring")
		run.store_spell(kind)
		run.spawns.add_object(run.lane_x, 0.1, "ramp")
		_advance(run, 120)
		var height := run.jump_height
		_check(height > 0.0 and run.request_power(false) and run.jump_height == height,
			"Relance au cours du saut de tremplin avec " + kind)
		_advance(run, 60)
		var copy := Snapshot.decode(Snapshot.encode(run))
		_check(copy != null and copy.quests.reached.has("jump_50") and not copy.quests.reached.has("jump_100"),
			"Le premier palier survit à la reprise en plein saut")
		if copy == null:
			return
		_advance(copy, 60)
		if kind == "double_jump":
			_check(copy.request_power(false), "Seconde impulsion du double saut après reprise")
		_advance(copy, 160)
		_check(copy.jump_height == 0.0 and copy.quests.reached.has("jump_100") == (kind == "double_jump"),
			"Les relances comptent jusqu’à la réception du même saut")


func _test_danger() -> void:
	var run := _solo()
	for i in 98:
		run.contacts.encounter({"type": "cone"})
	run.bonuses.apply("shield")
	run.damage.hit_traffic("car", 1.0)
	run.contacts.encounter({"type": "repair"})
	_check(run.quests.counts.collisions == 99 and not run.quests.reached.has("collisions_100"), "99 chocs dont un protégé")
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null, "Reprise des collisions")
	if copy == null:
		return
	copy.contacts.encounter({"type": "stop_sign"})
	_check(copy.quests.reached.has("collisions_100") and copy.quests.counts.speeding == 0, "Le STOP est une collision sans excès")
	_check(copy.quests.counts.vehicles == 1, "Seul le choc protégé contre la voiture compte comme véhicule")
	copy._traffic.add_vehicle("motorcycle", -1, copy.lane_x, 0.1)
	_advance(copy, 2)
	_check(copy.quests.counts.vehicles == 2, "Un seul choc pendant le contact avec la moto")
	for i in range(3, 16):
		copy.bonuses.apply("shield")
		copy.damage.hit_traffic("bus", -1.0)
		_check(copy.quests.reached.has("vehicles_5") == (i >= 5) and copy.quests.reached.has("vehicles_15") == (i >= 15),
			"Paliers des véhicules percutés à %d chocs" % i)
	run = _solo()
	run.quests.merge_progress(PackedStringArray(["ram"]), {"speeding": 99})
	run.speed = 70
	run.contacts.encounter({"type": "radar", "speed_limit": 70, "lane": 0, "z": 0.0})
	_check(run.quests.counts.collisions == 0 and not run.quests.reached.has("speeding_100"), "Nouvelle course et radar respecté")
	run.contacts.encounter({"type": "radar", "speed_limit": 60, "lane": 0, "z": 0.0})
	_check(run.quests.reached.has("speeding_100"), "Centième excès sur la carrière")
	for giant in Run.Giants.ALL:
		_check(not run.quests.reached.has("all_giants"), "Attendre le dernier géant distinct")
		run.quests.see_giant(giant.id)
	_check("hen" in run.quests.seen_giants and "butterfly" in run.quests.seen_giants
		and run.quests.reached.has("all_giants") and run.quests.valid(),
		"Tous les géants, dont la Poule et le Papillon du Canyon, sans doublon")


func _test_giant() -> void:
	var run := _solo()
	run.speed = 0.0
	run.target_speed = 0.0
	var center := Run.Giants.center_metres(Run.Giants.FIRST_LAP)
	run.road_z = Run.Road.z_at_distance(center - 100.0)
	_advance(run, 65)
	_check(run.quests.stopped == 0.0, "Le tour du Bélier ne suffit pas sans sa proximité")
	run.road_z = Run.Road.z_at_distance(center - 20.0)
	run.contacts.encounter({"type": "stop_sign"})
	_advance(run, 90)
	_check(run.quests.stopped == 0.0 and not run.quests.reached.has("giant"), "Un STOP imposé ne compte pas")

	run = _solo()
	run.road_z = Run.Road.z_at_distance(center - 40.0)
	run.world_heading = atan(Run.road_slope(run.road_z))
	for i in 150:
		run.step(FRAME, 0.0, false, -1.0)
		if run.speed == 0.0:
			break
	_advance(run, 29)
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null and is_equal_approx(copy.quests.stopped, 0.5), "Reprise à mi-chemin de l’arrêt volontaire")
	if copy == null:
		return
	_advance(copy, 29)
	_check(not copy.quests.reached.has("giant"), "L’arrêt doit durer une seconde complète")
	_advance(copy, 1)
	_check(copy.quests.seen_giants == PackedStringArray(["ram"]), "Bélier vu une seule fois après reprise")
	_check(copy.quests.reached.has("giant"), "L’arrêt volontaire devant le Bélier est reconnu après reprise")
	run.step(FRAME, 0.0, false, 1.0)
	_check(run.quests.stopped == 0.0, "Redémarrer interrompt le décompte")


func _test_bosses() -> void:
	var run := _solo()
	for definition: Script in Run.debug_bosses().values():
		run.boss = definition.new()
		var id := "boss_" + run.boss.id
		run.boss.health = 2
		run.boss._take_hit(run, 0.0)
		_check(not run.quests.reached.has(id), "Le premier impact ne vaut pas victoire pour " + id)
		run.boss._take_hit(run, 0.0)
		_check(run.quests.reached.has(id) and Career.valid_id(id), "Victoire reconnue pour " + id)
	_check(run.quests.reached.size() == 8, "Huit boss distincts, Michu inclus")
	run.start_boss_debug(Run.TAXI_BOSS_LAP, 42)
	run.boss.health = 1
	run.boss._take_hit(run, 0.0)
	run.contacts.encounter({"type": "ticket"})
	_check(not run.career and run.quests.reached.is_empty() and run.quests.counts.tickets == 0
		and run.quests.counts.score == 0, "Les essais hors carrière ne font progresser aucune quête")


func _test_legacy() -> void:
	var run := _solo()
	run.distance = 10001.0
	run.step(FRAME, 0.0, false)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.quests.counts.tickets = -1
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Un compteur négatif invalide la sauvegarde")
	# Ancien format, un seul palier attribué malgré un pic de score supérieur.
	data.erase("_takeoff_distance")
	for family in ["distance", "airstyle", "epic", "figures", "jump", "vehicles"]:
		data.quests.counts.erase(family)
		data.quests.targets.erase(family)
	for mark in Career.TARGETS.distance:
		data.quests.reached.erase(Career.key("distance", mark))
	data.quests.erase("seen_giants")
	for family in ["collisions", "speeding"]:
		data.quests.counts.erase(family)
		data.quests.targets.erase(family)
	data.quests.counts.tickets = 0
	data.quests.counts.score = 55000
	data.quests.targets.score = 10000
	data.quests.reached.score_10000 = Career.Award.POINT
	var legacy := Snapshot.decode(var_to_bytes(data))
	_check(legacy != null, "Reprise du format à cible fixe")
	if legacy != null:
		_check(legacy.quests.counts.jump == 0 and legacy.quests.counts.vehicles == 0,
			"Une ancienne sauvegarde n’invente aucun saut ni choc de véhicule")
		legacy.quests.begin({"score_10000": true}, legacy.score)
		_check(legacy.quests.reached.score_10000 == Career.Award.POINT
			and legacy.quests.reached.values().count(Career.Award.PENDING) == 2
			and legacy.quests.targets.score == 100000, "Rattrapage des paliers selon le pic enregistré")
	data.erase("quests")
	var copy := Snapshot.decode(var_to_bytes(data))
	_check(copy != null and copy.career and copy.quests.targets.is_empty(), "Reprise d’une carrière sans historique")
	if copy == null:
		return
	copy.quests.begin({"tickets_10": true}, copy.score)
	_check(copy.quests.targets.tickets == 50 and copy.quests.counts.tickets == 0
		and copy.quests.reached.has("score_10000"), "Reprendre le score connu sans inventer des collectes")
