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
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	return run


func _advance(run: Run, frames: int) -> void:
	for i in frames:
		run.step(FRAME, 0.0, false)


func _test_milestones() -> void:
	var completed := {}
	for family in Career.TARGETS:
		for mark in Career.TARGETS[family]:
			var quests := Career.new()
			quests.begin(completed, 0)
			var id := Career.key(family, mark)
			quests.collect(family, mark - 1)
			_check(quests.reached.is_empty(), "Palier prématuré pour " + id)
			quests.collect(family, 1)
			_check(quests.reached.get(id) == Career.Award.PENDING, "Palier absent pour " + id)
			quests.reached[id] = Career.Award.POINT
			completed[id] = true
			quests.collect(family, 10000000)
			_check(quests.reached.size() == 1 and quests.reached[id] == Career.Award.POINT,
				"Le palier reste unique et validé pour " + id)
		_check(Career.next_target(family, completed) == 0, "Série terminée pour " + family)


func _test_tickets() -> void:
	var run := _solo()
	for i in 9:
		run._add_object(run.lane_x, 0.1, "ticket")
		run.step(FRAME, 0.0, false)
	_check(run.quests.counts.tickets == 9 and run.quests.reached.is_empty(), "Neuf tickets sur la route")
	run._bonus = 9900
	run._add_object(run.lane_x, 0.1, "ticket")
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
			run._add_object(0.0, 0.1, "radar", {"speed_limit": 40})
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
	_advance(run, ceili((run._service_duration - run._phase_time) / FRAME) + 1)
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


func _test_giant() -> void:
	var run := _solo()
	run.speed = 0.0
	run.target_speed = 0.0
	var center := Run.Giants.center_metres(Run.Giants.FIRST_LAP)
	run.road_z = Run.Road.z_at_distance(center - 100.0)
	_advance(run, 65)
	_check(run.quests.stopped == 0.0, "Le tour du Bélier ne suffit pas sans sa proximité")
	run.road_z = Run.Road.z_at_distance(center - 20.0)
	run._encounter({"type": "stop_sign"})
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
	run._encounter({"type": "ticket"})
	_check(not run.career and run.quests.reached.is_empty() and run.quests.counts.tickets == 0
		and run.quests.counts.score == 0, "Les essais hors carrière ne font progresser aucune quête")


func _test_legacy() -> void:
	var run := _solo()
	run.distance = 10001.0
	run.step(FRAME, 0.0, false)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.quests.counts.tickets = -1
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Un compteur négatif invalide la sauvegarde")
	data.erase("quests")
	var copy := Snapshot.decode(var_to_bytes(data))
	_check(copy != null and copy.career and copy.quests.targets.is_empty(), "Reprise d’une carrière sans historique")
	if copy == null:
		return
	copy.quests.begin({"tickets_10": true}, copy.score)
	_check(copy.quests.targets.tickets == 50 and copy.quests.counts.tickets == 0
		and copy.quests.reached.has("score_10000"), "Reprendre le score connu sans inventer des collectes")
