extends SceneTree
## Les pilotes choisissent indépendamment leur branche, même après une reprise.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Road := Run.Road
const Median := Run.Median
const STEP := 1.0 / 60.0
const START := Median.FIRST_START

var failures := 0


func _initialize() -> void:
	_check_layout()
	_check_objects()
	_check_late_choice()
	_check_driving()
	_check_outer_lane()
	_check_merge_dodge()
	_check_coop()
	_check_shared_branch()
	if failures == 0:
		print("Terre-plein vérifié sur 100 m, choix tardif, deux voies par branche, esquives et reprise solo et coop.")
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		if failures < 8:
			printerr(message)


func _check_layout() -> void:
	var run := Run.new()
	run.start(41)
	for offset: float in [-0.01, 0.01, 50.0, 99.99, 100.01]:
		var split := Median.factor(run, Road.z_at_distance(START + offset))
		_check((split > 0.0) == (offset > 0.0 and offset < 100.0), "Ouverture sur 100 m de route")
	for marker in [5, 8, 10, 15, 20, 40]:
		_check(Median.start_metres(run, marker) == INF, "Pas de terre-plein au péage, au géant ou au boss")
	var placements := {}
	for marker in range(2, 80):
		var start := Median.start_metres(run, marker)
		if start == INF:
			continue
		var local := start - (marker - 1) * Road.LAP_METRES
		placements[local] = true
		_check(run.biome_for_lap(marker) in Median.BIOMES and local >= 300.0 and local <= 600.0,
			"Une séparation reste dans le paysage naturel du tour, en amont du quai")
	_check(placements.size() > 1, "Les séparations suivantes varient en position")
	var state: Dictionary = bytes_to_var(Snapshot.encode(run))
	state.erase("_first_median_marker")
	var legacy := Snapshot.decode(var_to_bytes(state))
	_check(legacy != null and Median.start_metres(legacy, 1) == INF, "Une sauvegarde antérieure garde ses voies")
	run.set_route(["hills"])
	_check(Median.start_metres(run, 1) == INF, "Respect du parcours imposé")
	run.start_scenic(41)
	_check(Median.start_metres(run, 1) == INF, "La promenade conserve la chaussée entière")


func _check_objects() -> void:
	for wide: bool in [false, true]:
		var run := Run.new(true, true, wide)
		for seed_value in range(1, 17):
			run.start(seed_value)
			run.spawns.fill(520.0)
			var bonuses := {}
			var hazards := {}
			for item in run.objects:
				var split := Median.factor(run, run.road_z + item.z)
				if split <= 0.0:
					continue
				var side := signf(item.lane)
				var offset := absf(item.lane) * Road.LANE_WIDTH
				_check(split == 1.0 and offset > Median.INNER_EDGE and offset < Median.OUTER_EDGE,
					"Les objets se trouvent sur les branches, hors des raccords")
				if item.has("pickup_type"):
					bonuses[side] = item.lane
				else:
					var kinds := ["barrier", "pothole"] if wide else ["cone", Run.RoadHazards.DELIVERY_BOX]
					_check(item.type in kinds and not item.get("shoulder", false),
						"Chaque mode garde ses obstacles, sur la chaussée")
					hazards[side] = item.lane
			for side: float in [-1.0, 1.0]:
				_check(bonuses.has(side) and hazards.has(side) and bonuses[side] != hazards[side]
					and absf(bonuses[side]) in [1.5, 2.5] and absf(hazards[side]) in [1.5, 2.5],
					"Chaque branche propose un bonus et un obstacle contournable")


func _place(run: Run, metres: float, lane: float) -> void:
	run.road_z = Road.z_at_distance(metres)
	run.lane_x = lane
	run.world_heading = atan(Road.road_slope(run.road_z))
	run.guidance_enabled = true
	run.objects.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	run.motion.update_wheel_contact()


func _check_late_choice() -> void:
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		for side: int in [-1, 1]:
			run.start(11)
			_place(run, START + 1.0, -side * 0.25)
			_check(Median.factor(run, run.road_z) > 0.0 and run.motion.median_contact_limit(1.0, 0.0) == 0.0,
				"La pointe est visible avant de séparer les deux bus")
			run.request_dodge(side)
			_check(run.dodging, "Une esquive peut encore traverser la pointe")
			for tick in 90:
				run.step(STEP, 0.0, false)
				_check(run.shoulder_contact == 0.0, "Aucune pénalité en changeant de branche sur la pointe")
			_check(is_equal_approx(run.lane_x, side * 1.5), "Le pilote choisit sa branche après la pointe")
			_place(run, START + 7.5, -side * 0.01)
			run.step(STEP, side, false)
			_check(run.lane_x * side > 0.0, "Le braquage reste libre pendant les huit premiers mètres")
			for tick in 80:
				run.step(STEP, -side if tick > 1 else 0.0, false)
				_check(run.lane_x * side > 0.0, "La branche reste choisie après les huit premiers mètres")
			_place(run, START + 4.0, -side * 0.1)
			run.guidance_enabled = false
			run.request_dodge(side)
			for tick in 18:
				run.step(STEP, 0.0, false)
			_check(run.lane_x * side > 0.0, "Sans guidage, une esquive tardive peut aussi franchir la pointe")


func _check_driving() -> void:
	var run := Run.new(false, false)
	for lane: float in [-1.0, 0.0, 1.0]:
		run.start(11)
		_place(run, START - 20.0, lane)
		var side := 1.0 if lane > 0.0 else -1.0
		for tick in 480:
			run.step(STEP, 0.0, false)
			var metres := Road.metres_at_z(run.road_z)
			_check(run.shoulder_contact == 0.0, "Aucune pénalité en suivant la voie à %.2f m" % metres)
			if metres > START + 26.0 and metres < START + 74.0:
				_check(is_equal_approx(run.lane_x, side * 1.5), "Le guidage suit la branche choisie")
		_check(is_equal_approx(run.lane_x, side), "Retour sur la voie ordinaire")
	for side: float in [-1.0, 1.0]:
		for offset: float in [1.1, 2.9]:
			_place(run, START + 50.0, side * offset)
			_check(run.shoulder_contact > 0.0, "Les deux accotements de chaque branche ralentissent le bus")
		_place(run, START - 50.0, side)
		run.transport.warp()
		_check(is_equal_approx(run.lane_x, 1.5 * side), "Le warp atterrit dans la branche choisie")
		run.guidance_enabled = false
		run.request_dodge(-int(side))
		for tick in 60:
			run.step(STEP, -side, false)
			_check(run.lane_x * side * Road.LANE_WIDTH >= Median.HALF_WIDTH + Run.BUS_HALF_WIDTH,
				"Le braquage et l’esquive ne traversent pas le terre-plein")
		_place(run, START + 104.0, -side * 0.01)
		run.motion.guide_median(side * 0.01, STEP)
		_check(run.lane_x * side < 0.0, "Le bus peut traverser le centre dès que son arrière est dégagé")


func _check_outer_lane() -> void:
	var run := Run.new(false, false)
	for side: int in [-1, 1]:
		run.start(11)
		_place(run, START + 32.0, side * 1.5)
		run.request_dodge(side)
		for tick in 20:
			run.step(STEP, 0.0, false)
		_check(is_equal_approx(run.lane_x, side * 2.5) and run.shoulder_contact == 0.0,
			"La voie extérieure est accessible par esquive en solo")
		var resumed := Snapshot.decode(Snapshot.encode(run))
		_check(resumed != null and resumed.lane_x == run.lane_x, "Reprise solo sur la voie extérieure")
		run.transport.warp()
		_check(is_equal_approx(run.lane_x, side), "Le warp depuis la voie extérieure rejoint les trois voies")
		if resumed == null:
			continue
		resumed.speed = Run.ROCKET_SPEED
		resumed.rocket_remaining = 100.0
		for tick in 52:
			resumed.step(STEP, 0.0, false)
			_check(resumed.shoulder_contact == 0.0, "Retour de la voie extérieure sans toucher l’accotement")
		_check(is_equal_approx(resumed.lane_x, side), "Retour guidé sur les trois voies à 300 km/h")
	# Dans le virage du tour 12, maintenir la direction pendant le rabattement.
	run.start_level_test(11, 27)
	var start := Median.start_metres(run, 12)
	_check(is_finite(start), "Le virage comporte un terre-plein")
	if is_finite(start):
		_place(run, start + 70.0, 2.5)
		for tick in 105:
			run.step(STEP, 1.0, false)
			_check(run.shoulder_contact == 0.0, "L’essieu avant suit le raccord extérieur en virage")


func _check_merge_dodge() -> void:
	var run := Run.new(false, false)
	for side: int in [-1, 1]:
		run.start(11)
		_place(run, START + 40.0, side * 1.5)
		run.damage.bump_from(side * 1.5, 1, true)
		for tick in 20:
			run.step(STEP, 0.0, false)
		_check(is_equal_approx(run.lane_x, side * 2.5), "Le rebond vise la voie libre de la branche")
		_place(run, START + 74.0, side * 1.5)
		run.speed = Run.ROCKET_SPEED
		run.rocket_remaining = 100.0
		run.request_dodge(side)
		for tick in 24:
			var previous := run.lane_x
			run.step(STEP, 0.0, false)
			_check(absf(run.lane_x - previous) < 0.2, "Le raccord reste progressif pendant une esquive en fusée")
		_check(is_equal_approx(run.lane_x, side), "L’esquive accompagne le retour à trois voies")


func _check_coop() -> void:
	var race := Coop.new()
	race.start(42)
	for bus in race.players:
		_place(bus, START - 20.0, bus.lane_x)
		bus.speed = Run.ROCKET_SPEED
		bus.rocket_remaining = 180.0
	var inputs: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	for tick in 40:
		race.step(STEP, inputs)
	var resumed := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(resumed != null, "Reprise en plein terre-plein")
	if resumed == null:
		return
	for model: Coop in [race, resumed]:
		model.step(STEP, inputs, 0, Vector2i(-1, 1))
		for tick in 21:
			model.step(STEP, inputs)
		_check(is_equal_approx(model.players[0].lane_x, -2.5) and is_equal_approx(model.players[1].lane_x, 2.5),
			"Les deux pilotes peuvent esquiver vers la voie extérieure de leur branche")
		for tick in 32:
			model.step(STEP, inputs)
		_check(is_equal_approx(model.players[0].lane_x, -2.0) and is_equal_approx(model.players[1].lane_x, 2.0),
			"Les deux pilotes rejoignent les cinq voies en fusée")
	for index in 2:
		var a := race.players[index]
		var b := resumed.players[index]
		_check(a.road_z == b.road_z and a.lane_x == b.lane_x and a.score == b.score, "Rejeu coop identique")


func _check_shared_branch() -> void:
	for guided: bool in [true, false]:
		var race := Coop.new()
		race.start(27)
		var first := race.players[0]
		var second := race.players[1]
		for bus in race.players:
			_place(bus, START + 35.0, 1.5 + bus.player_index)
			bus.guidance_enabled = guided
		var width := (first.coach_contact_size.x + second.coach_contact_size.x) * 0.5
		for tick in 90:
			race.step(STEP, [Vector4.ZERO, Vector4(-1.0, 0.0, 0.0, 0.0)])
			_check((second.lane_x - first.lane_x) * Road.LANE_WIDTH >= width - 0.0001
				and first.lane_x * Road.LANE_WIDTH >= Median.HALF_WIDTH + Run.BUS_HALF_WIDTH,
				"Une poussée contre le terre-plein laisse les deux carrosseries disjointes")
