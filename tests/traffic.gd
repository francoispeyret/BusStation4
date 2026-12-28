extends SceneTree

const Models := preload("traffic/models.gd")
const Driving := preload("traffic/driving.gd")
const Contacts := preload("traffic/contacts.gd")
const Scene := preload("traffic/scene.gd")

const CoopRun := preload("res://arcade/coop_run.gd")
const Run := preload("res://arcade/run.gd")
const Traffic := preload("res://arcade/traffic.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const TrafficModels := preload("res://view/traffic_models.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const TuningCar := preload("res://view/jackie_car.gd")
const FRAME := 1.0 / 60.0

var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)


func _sample_traffic(seed_value: int) -> Dictionary:
	var run := Run.new(true, false)
	run.start(seed_value)
	var seen := {}
	var encounters := []
	var changing_lane := false
	for tick in 3600:
		for i in range(run.traffic.size() - 1, -1, -1):
			var vehicle: Dictionary = run.traffic[i]
			if not seen.has(vehicle.id):
				seen[vehicle.id] = true
				encounters.append([vehicle.type, vehicle.direction, vehicle.variant, vehicle.color_index])
			if vehicle.type == "car" and vehicle.swerve_time >= 0.0 and absf(vehicle.lane - roundf(vehicle.lane)) > 0.1:
				changing_lane = true
			if vehicle.z < 8.0:
				run.traffic.remove_at(i)
		for prop in run.objects:
			prop.passed = true
		run.step(0.1, 0.0, false)
	return {"encounters": encounters, "changing_lane": changing_lane}


func _test_generation() -> void:
	var sample := _sample_traffic(41)
	_check(sample == _sample_traffic(41), "La même graine reproduit le trafic")
	var changing_lane: bool = sample.changing_lane
	for seed_value in [52, 63, 74, 85]:
		if changing_lane:
			break
		changing_lane = _sample_traffic(seed_value).changing_lane
	_check(changing_lane, "Le trafic généré change de voie sur au moins un des parcours échantillonnés")
	var directions := {}
	var shapes := {}
	var colors := {}
	var buses := 0
	for vehicle: Array in sample.encounters:
		if vehicle[0] == "bus":
			buses += 1
			_check(vehicle[1] == -1, "Le bus de trafic arrive en face")
		else:
			directions[vehicle[1]] = true
			shapes[vehicle[2]] = true
			colors[vehicle[3]] = true
	_check(buses > 0 and directions.size() == 2 and shapes.size() >= 2 and colors.size() >= 3,
		"Le trafic généré comprend bus, deux sens, plusieurs silhouettes et couleurs")


func _test_special_traffic() -> void:
	var run := Run.new()
	run.start(82)
	var variants := {}
	var kinds := {}
	for lap in [49, 50]:
		for roll in 240:
			var kind := run._traffic._pick_vehicle(lap, "city")
			kinds[kind] = true
			if kind == "jackie_car":
				_check(lap >= 50, "Les voitures du gang attendent le tour 50")
				variants[run._traffic.add_vehicle(kind, 1, 1.0, 80.0).variant] = true
	_check(variants.size() == TuningCar.PROFILES.size() and Traffic.EXTRA_TRAFFIC.all(func(kind: String): return kinds.has(kind)),
		"Toutes les voitures du gang et tous les nouveaux véhicules sont tirés")
	_check(Traffic.SPEEDS.motorcycle.x > Traffic.SPEEDS.chopper.y
		and Traffic.SPEEDS.chopper.x + Traffic.SPEEDS.chopper.y > Traffic.SPEEDS.car.x + Traffic.SPEEDS.car.y
		and Traffic.SPEEDS.tractor.y < Traffic.SPEEDS.car.x,
		"La sportive devance le chopper et le tracteur reste nettement plus lent")
	for kind: String in Traffic.EXTRA_TRAFFIC:
		if kind != "jackie_car":
			_check(TrafficModels.model(kind) != null, "Le modèle de circulation est disponible pour " + kind)

	for kind: String in Traffic.BUMPERS:
		run.start(98)
		run.objects.clear()
		run.world_heading += 0.22
		var vehicle := run._traffic.add_vehicle(kind, -1, 0.0, 2.0)
		var initial_speed: float = vehicle.speed
		run.step(FRAME, 0.0, false)
		_check(run.dodging and absf(run.lane_x) < 0.05, "La moto amorce une esquive progressive")
		for frame in roundi(Run.DODGE_SECONDS / FRAME):
			run.step(FRAME, 0.0, false)
		_check(not run.dodging and run.lane_x < -0.95 and run.health == Run.MAX_HEALTH and run.traffic.has(vehicle)
			and vehicle.lane == 0.0 and vehicle.speed == initial_speed and not vehicle.has("impact"),
			"La moto repousse le bus sans subir de choc : " + kind)

	run.start(98)
	run.speed = 0.0
	run.target_speed = 0.0
	run._traffic.add_vehicle("motorcycle", -1, 0.0, 2.0)
	run.step(FRAME, 0.0, false)
	run.step(Run.DODGE_SECONDS * 0.5, 0.0, false)
	_check(is_equal_approx(absf(run.lane_x), 0.5) and run.speed == 0.0,
		"Une moto peut repousser un bus immobile sans le faire avancer")

	run.start(98)
	run.speed = 90.0
	run.jumps.take_off()
	run._traffic.add_vehicle("motorcycle", -1, 0.0, 2.0)
	run.step(0.10, 0.0, false)
	_check(run.dodging and run.can_spin and run.combo_hundredths == 110,
		"Un rebond au décollage ne déclenche pas une figure sans commande")


func _test_garbage_truck() -> void:
	var run := Run.new(true, false)
	run.start(98)
	for biome: String in ["city", "village", "forest", "beach"]:
		var seen := false
		for sample in 240:
			if run._traffic._pick_vehicle(1, biome) == "garbage_truck":
				seen = true
		_check(seen == (biome in Hazards.URBAN), "Le camion d’éboueur circule en ville et au village")
	run.set_route(["city"])
	var truck := run._traffic.add_vehicle("garbage_truck", 1, 1.0, 30.0)
	run._traffic.advance(run, 0.2, 0.0, false, false)
	_check(truck.z > 30.5 and truck.speed > 0.0, "Le camion d’éboueur avance dans sa voie")


func _test_delivery_drops() -> void:
	for direction: int in [-1, 1]:
		var run := Run.new()
		run.start(13)
		run.objects.clear()
		var start := 155.0 if direction < 0 else 35.0
		var road := Run.Road
		var van := run._traffic.add_vehicle("delivery_van", direction, 1.0, road.z_at_distance(start))
		van.speed = 10.0
		run._traffic.advance(run, 6.99, 0.0, false)
		_check(run.objects.is_empty(), "Aucun carton avant les 70 premiers mètres")
		run._traffic.advance(run, 7.02, 0.0, false)
		_check(run.objects.size() == 2, "Deux cartons tombent pendant les 140 premiers mètres")
		if run.objects.size() != 2:
			continue
		var first: Dictionary = run.objects[0]
		var second: Dictionary = run.objects[1]
		var box: Vector2 = Hazards.DEFINITIONS[Hazards.DELIVERY_BOX].footprint
		var drop_offset := Traffic.SIZES.delivery_van.z + box.y + 0.15
		var first_distance := absf(road.metres_at_z(first.z) - start) + drop_offset
		var spacing := absf(road.metres_at_z(second.z) - road.metres_at_z(first.z))
		_check(absf(first_distance - 70.0) < 0.01, "Le premier carton tombe au seuil exact")
		_check(first.type == Run.RoadHazards.DELIVERY_BOX and second.type == first.type
			and first.lane == van.lane and second.lane == van.lane and absf(spacing - 70.0) < 0.01,
			"Les cartons restent dans la voie de la camionnette, à 70 m dans les deux sens")


func _test_lane_signals(direction: int) -> void:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	var car := run._traffic.add_vehicle("car", direction, float(direction), 79.0)
	car.swerve_at = 80.0
	_check(car.indicator == 0, "Une voiture en ligne droite démarre clignotants éteints")
	for target: float in [0.0, float(direction)]:
		var origin: float = car.lane
		var side := -1 if target == 0.0 else 1
		for tick in 120:
			run._traffic.advance(run, FRAME, 0.0, false)
			if car.indicator != 0:
				break
		_check(car.indicator == side and car.lane == origin and is_zero_approx(car.yaw),
			"La voiture annonce le bon côté avant de braquer vers la voie %.0f" % target)
		var warning := 0.0
		var flashes := 1
		var previous: int = car.indicator
		var correct_side := true
		var lit_in_motion := false
		for tick in 180:
			run._traffic.advance(run, FRAME, 0.0, false)
			correct_side = correct_side and car.indicator in [0, side]
			if car.lane == target:
				# L'interpolation peut arrondir la position à la cible une image avant la fin.
				run._traffic.advance(run, FRAME, 0.0, false)
				break
			if car.lane == origin:
				warning += FRAME
				if previous == 0 and car.indicator == side:
					flashes += 1
			elif car.indicator == side:
				lit_in_motion = true
			previous = car.indicator
		_check(warning >= Traffic.SIGNAL_LEAD_SECONDS - 2.0 * FRAME and flashes >= 2,
			"Deux éclats préviennent le joueur pendant que la voiture reste dans sa voie")
		_check(correct_side and lit_in_motion and car.lane == target and car.indicator == 0,
			"Le clignotement accompagne le déplacement et s’éteint dans la voie %.0f" % target)


func _test_narrow_passage() -> void:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	run.spawns.add_pattern_row("#-#", 95.0, 1)
	var vehicle := {"z": 152.0, "direction": -1, "speed": 12.0}
	_check(Traffic._meets_at_gate(run.objects, vehicle, 0.0, 72.0)
		and not Traffic._meets_at_gate(run.objects, vehicle, 0.0, 36.0),
		"Le croisement à allure constante tient compte de la vitesse du bus à la porte")
	var car := run._traffic.add_vehicle("car", 1, 1.0, 79.0)
	car.swerve_at = 80.0
	run._traffic.advance(run, FRAME, 0.0, false)
	_check(car.indicator == 0 and car.swerve_time < 0.0,
		"Une voiture renonce au déport vers la seule ouverture d’un mur")
	for wide in [false, true]:
		var road := Run.new(true, false, wide)
		road.start(42)
		for cell in ["o", "c", "#", "~"]:
			road.objects.clear()
			road.spawns.add_pattern_row(cell + ("-#-#" if wide else "-#"), 95.0, 1)
			_check(Traffic._meets_at_gate(road.objects, vehicle, 0.0, 72.0) == (cell in ["#", "~"]),
				"Cônes et cartons offrent un autre passage, les flaques font glisser le bus.")
	_check(not Hazards.blocks_lane("cow_pat") and Hazards.blocks_lane("duck"),
		"La bouse laisse le passage libre, le canard fait rebondir le bus.")


func _test_empty_road() -> void:
	var run := Run.new()
	run.start(41)
	run.objects.clear()
	run._traffic.reset(41)
	run._traffic._next_spawn = 0.0
	run._traffic.advance(run, 0.0, 0.0, true)
	var initial: float = run.traffic[0].z
	run._traffic.reset(41)
	run._traffic._next_spawn = 0.0
	run.spawns.add_pattern_row("#-#", initial, 1)
	run._traffic.advance(run, 0.0, 0.0, true)
	_check(run.traffic.size() == 1 and absf(run.traffic[0].z - initial) >= Traffic.SPAWN_CLEARANCE,
		"Sur route vide, un autre emplacement permet la reprise du trafic hors de la porte.")
	run._traffic.reset(41)
	run._traffic._next_spawn = 0.0
	for z in range(140, 181, 10):
		run.spawns.add_pattern_row("#-#", z, 1)
	run._traffic.advance(run, 0.0, 0.0, true)
	_check(run.traffic.is_empty(), "Aucun véhicule ne force le passage si tous les emplacements sont occupés.")


func _test_pattern_traffic() -> void:
	var run := Run.new()
	run.start(0xfedcba98)
	run.set_route(["hills"]) # Le rendez-vous imposé à 440 m exige une chaussée sans séparation.
	run.objects.clear()
	run._traffic.reset(run.course_seed)
	run._traffic._next_spawn = INF
	var target := Run.Road.z_at_distance(440.0)
	run._traffic.plan_pattern_vehicle(1.0, target, -1)
	run._traffic.advance(run, FRAME, 0.0, true)
	_check(run.traffic.is_empty() and run._traffic.pattern_queue.size() == 1,
		"Un véhicule planifié à 440 m attend hors de la zone de suppression")
	var resumed := Snapshot.decode(Snapshot.encode(run))
	_check(resumed != null and resumed._traffic.pattern_queue == run._traffic.pattern_queue,
		"Le rendez-vous est sauvegardé avant l’apparition du véhicule")
	if resumed == null:
		return
	var rng := run._traffic._rng.state
	var kinds := run._traffic._kind_rng.state
	for copy in [run, resumed]:
		copy.road_z = Run.Road.z_at_distance(350.0)
		copy._traffic.advance(copy, FRAME, 0.0, true)
	_check(run.traffic.size() == 1 and run.traffic == resumed.traffic
		and run._traffic._rng.state == rng and run._traffic._kind_rng.state == kinds,
		"Le même véhicule apparaît sans consommer les tirages de la circulation ordinaire")
	if run.traffic.size() == 1:
		var car := run.traffic[0]
		_check(car.direction == -1 and car.lane == 1.0 and car.swerve_at < 0.0 and car.speed > 0.0,
			"Une voiture en sens inverse à droite conserve sa voie réservée")
		car.z = 2.0
		run.lane_x = 1.0
		run.world_heading = atan(Run.road_slope(run.road_z))
		run._traffic.advance(run, FRAME, 0.0, true)
		_check(car.has("impact") and run.health == Run.MAX_HEALTH - 0.5,
			"Le choc avec un véhicule du motif emploie les règles de la circulation")
	run._traffic.plan_pattern_vehicle(-1.0, target, 1)
	run._traffic.reset(123)
	_check(run._traffic.pattern_queue.is_empty(), "Un redémarrage annule les anciens rendez-vous")


func _test_pattern_exclusions() -> void:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	run._traffic.reset(27)
	run._traffic._next_spawn = INF
	run._traffic.plan_pattern_vehicle(-1.0, 85.0, 1)
	run.spawns.add_pattern_row("#-#", 60.0, 1)
	run._traffic.advance(run, FRAME, 0.0, true)
	_check(run.traffic.is_empty() and run._traffic.pattern_queue.size() == 1,
		"Un mur empêche le départ du véhicule dans son couloir")
	run.objects.clear()
	run._traffic.advance(run, FRAME, 0.0, true)
	_check(run.traffic.size() == 1 and run._traffic.pattern_queue.is_empty(),
		"Le trafic du motif repart si le passage se libère à temps")
	for edge: float in [Run.Road.z_at_distance(Run.Median.FIRST_START), Run.Road.stop_z(1) - Run.Road.STOP_CLEAR_BEFORE,
			Run.Toll.gate_z(8) + Run.Toll.CLEAR_FROM]:
		run.traffic.clear()
		run.road_z = edge - 85.0
		run._traffic.plan_pattern_vehicle(1.0, edge - 8.0, -1)
		run._traffic.advance(run, FRAME, 0.0, true)
		_check(run.traffic.is_empty(), "La projection du départ épargne le terre-plein, le quai et le péage")
		run.road_z = edge - 30.0
		run._traffic.advance(run, FRAME, 55.0, true)
		_check(run.traffic.is_empty() and run._traffic.pattern_queue.is_empty(),
			"Une occasion dépassée ne provoque pas d’apparition tardive")


func _test_median_traffic() -> void:
	const Median := Run.Median
	for wide in [false, true]:
		var run := Run.new(true, false, wide)
		run.start(24)
		run.objects.clear()
		run.road_z = Run.Road.z_at_distance(Median.FIRST_START - 60.0)
		var middle := Run.Road.z_at_distance(Median.FIRST_START + 50.0)
		_check(not run._traffic._try_spawn(run, run.contact_drivers(), 1, middle, 1, 1, false),
			"Le trafic libre ne surgit pas dans une branche.")
		for direction: int in [-1, 1]:
			var start := Median.FIRST_START + (-30.0 if direction > 0 else Median.LENGTH + 30.0)
			for lane: int in run.lanes:
				run.traffic.clear()
				var car := run._traffic.add_vehicle("car", direction, lane, Run.Road.z_at_distance(start) - run.road_z)
				car.speed = 10.0
				car.weave = -1.0
				car.swerve_time = -FRAME
				var branch := float(direction if lane == 0 else lane)
				var crossed := false
				var clear := true
				# Un mètre par pas, de l’approche jusqu’au-delà de la jonction.
				for step in 142:
					var before: float = car.lane
					run._traffic.advance(run, 0.1, 0.0, false, false)
					var split := Median.factor(run, run.road_z + car.z)
					var offset: float = car.lane * Run.LANE_WIDTH
					clear = clear and absf(car.lane - before) < 0.08 and car.indicator == 0
					if split > 0.0:
						clear = clear and absf(offset) - Traffic.CAR_HALF_WIDTH > Median.INNER_EDGE * split \
							and absf(offset) + Traffic.CAR_HALF_WIDTH < run.road_half_width + Median.WIDENING * split
					if split == 1.0:
						crossed = true
						clear = clear and car.lane == branch + 0.5 * signf(branch)
				var label := "%d voies, sens %d, voie %d" % [run.lanes.size(), direction, lane]
				_check(crossed and clear, "La voiture suit sa branche sans slalomer ni franchir les bords, " + label)
				_check(run.traffic.size() == 1 and car.lane == branch and is_zero_approx(car.yaw),
					"La voiture retrouve une voie entière à la jonction, " + label)


func _test_blockade_braking() -> void:
	var run := Run.new(true, false)
	run._reset_start(47, false, 0.0, Run.LIGHT_NOON_SECONDS, 0)
	run.speed = 0.0
	run._traffic._next_spawn = INF
	var outbound := run._traffic.add_vehicle("car", 1, 1.0, 74.0)
	outbound.weave = -1.0
	outbound.swerve_at = -1.0
	run.spawns.add_pattern_row("BBB", 140.0, 1)
	run.spawns.add_pattern_row("***", 154.0, 1)
	_check(run._traffic._try_spawn(run, run.contact_drivers(), 1, 203.0, -1, -1, true),
		"Un véhicule peut arriver en face après la pose du barrage")
	for i in 200:
		run._traffic.advance(run, 0.1, 0.0, true)
	_check(run.traffic.size() == 2 and is_equal_approx(outbound.z, 140.0 - Traffic.BLOCKADE_CLEARANCE)
		and is_equal_approx(run.traffic[1].z, 154.0 + Traffic.BLOCKADE_CLEARANCE),
		"Les véhicules ordinaires s'arrêtent de part et d'autre du barrage sans le traverser")


func _test_pattern_braking() -> void:
	for direction: int in [-1, 1]:
		var run := Run.new()
		run.start(27)
		run.objects.clear()
		run._traffic.reset(27)
		run._traffic._next_spawn = INF
		var wall := 85.0 + direction * 30.0
		run.spawns.add_pattern_row("#-#", wall, 1)
		run._traffic.plan_pattern_vehicle(1.0, 85.0, direction)
		run._traffic.advance(run, FRAME, 0.0, true)
		run.speed = 0.0
		for i in 200:
			run._traffic.advance(run, 0.1, 0.0, true)
		_check(run.traffic.size() == 1 and run.traffic[0].speed < 0.001
			and is_equal_approx(run.traffic[0].z, wall - direction * 8.0),
			"Si le bus s’arrête, le véhicule du motif freine en amont du mur dans son sens")


func _test_pattern_coop() -> void:
	for direction in [-1, 1]:
		var coop := CoopRun.new()
		coop.start(63)
		var first := coop.players[0]
		var second := coop.players[1]
		first.objects.clear()
		first._traffic.reset(63)
		first._traffic._next_spawn = INF
		var target := Run.Road.z_at_distance(4480.0)
		first._traffic.plan_pattern_vehicle(2.0 * direction, target, direction)
		first.road_z = Run.Road.z_at_distance(4380.0)
		second.depth_offset = Run.MAX_DEPTH_OFFSET
		second.road_z = second._road_z_at_course(first.road_z)
		first._traffic.advance(first, FRAME, 0.0, true)
		_check(first.traffic.size() == 1 and second.traffic.size() == 1,
			"Le bus en tête active une seule voiture partagée sur cinq voies")
		if first.traffic.is_empty():
			continue
		var car := first.traffic[0]
		var origin: float = car.z + first.road_z
		second._take_shared_road(first)
		_check(is_equal_approx(car.z + second.road_z, origin) and second._traffic.pattern_queue.is_empty(),
			"La relève conserve la position du véhicule actif sans nouvelle apparition")
		for player in coop.players:
			var start := Run.Road.metres_at_z(origin)
			var bus := Run.Road.metres_at_z(player.road_z)
			var duration: float = (start - bus) / (player.speed / 3.6 - car.speed * direction)
			_check(absf(bus + player.speed / 3.6 * duration - 4480.0) < 4.0,
				"Le rendez-vous de chaque pilote se fait à moins de 4 m de la rangée")


func _test_pattern_catalog() -> void:
	const Patterns := Run.RoadPatterns
	for wide in [false, true]:
		var run := Run.new(true, false, wide)
		for index in Patterns.CATALOG.size():
			for mirror in [false, true]:
				var rows := Patterns.rows(index, wide, mirror)
				if not "v" in "".join(rows).to_lower():
					continue
				for percent in [5, 350]:
					run.start(index + 1)
					run.set_route(["hills"]) # Ici chaque motif est placé sans la réservation des 100 m.
					run.route._difficulty_percent = percent
					run.objects.clear()
					run._traffic.reset(run.course_seed)
					run._traffic._next_spawn = INF
					var offsets := Patterns.offsets(rows, Run.RoadDensity.gaps(percent).x)
					var cones := Patterns.cone_rows(run.spawns._placement_rng, percent)
					run.spawns.place_pattern(rows, offsets, 220.0, 1, cones)
					for i in rows.size():
						var direction := 1 if "v" in rows[i] else -1
						var column := rows[i].find("v" if direction > 0 else "V")
						if column < 0:
							continue
						var target := 220.0 + offsets[i]
						var previous := run.road_z
						run.road_z = Run.Road.z_at_distance(target - 90.0)
						for item in run.objects:
							item.z -= run.road_z - previous
						run._traffic.advance(run, FRAME, run.road_z - previous, true)
						var car: Dictionary = {} if run.traffic.is_empty() else run.traffic.back()
						_check(car.get("direction", 0) == direction and car.lane == run.lanes[column]
							and is_equal_approx(car.pattern_z, Run.Road.z_at_distance(target)),
							"Véhicule absent ou déplacé dans %s (%d voies, miroir %s, %d %%)" % [
								Patterns.CATALOG[index].name, run.lanes.size(), mirror, percent])


func _test_interrupted_signal() -> void:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	var car := run._traffic.add_vehicle("car", 1, 1.0, 79.0)
	car.swerve_at = 80.0
	run.step(FRAME, 0.0, false)
	_check(car.indicator == -1, "La voiture annonce son déplacement avant l’accrochage")
	car.z = 0.5
	run.lane_x = car.lane
	run.step(FRAME, 0.0, false)
	_check(car.has("impact") and car.indicator == 0, "L’accrochage interrompt le clignotement")


func _test_weave_rate() -> void:
	var run := Run.new(true, false)
	var previous := -1
	for percent in [55, 60, 130, 200]:
		run._reset_start(41, false, 0.0, Run.LIGHT_NOON_SECONDS, 0)
		run.route._difficulty_percent = percent
		var cars := 0
		var weaving := 0
		for i in 200:
			run.traffic.clear()
			run._traffic._next_spawn = 0.0
			run._traffic.advance(run, FRAME, 0.0, true)
			var vehicle := run.traffic[0]
			if vehicle.type == "car":
				cars += 1
			if vehicle.has("weave"):
				_check(vehicle.type == "car" and vehicle.swerve_at < 0.0, "Seule une voiture signale un slalom")
				weaving += 1
		_check(weaving > previous and (weaving == 0) == (percent < 60) and (weaving == cars) == (percent == 200),
			"La part des voitures en slalom augmente à %d %%" % percent)
		previous = weaving


func _test_weaving() -> void:
	for wide in [false, true]:
		var run := Run.new(true, false, wide)
		run._reset_start(41, false, 0.0, Run.LIGHT_NOON_SECONDS, 0)
		run.route._difficulty_percent = 200
		run.speed = 0.0
		run._traffic._next_spawn = INF
		var edge: float = run.lanes.back()
		var car := run._traffic.add_vehicle("car", 1, edge, 100.0)
		car.speed = 8.0
		car.weave = -1.0
		car.swerve_time = -FRAME
		run.spawns.add_object(edge - 1.0, 116.0, "broken_bus")
		run._traffic.advance(run, FRAME, 0.0, true)
		_check(car.indicator == 0 and car.swerve_time < 0.0, "Une épave retarde la manœuvre")
		run.objects.clear()
		var copy: Run
		for leg in run.lanes.size():
			var origin: float = car.lane
			var heading := 1 if origin == -edge else -1
			for i in 24:
				run._traffic.advance(run, FRAME, 0.0, true)
				if copy != null:
					copy._traffic.advance(copy, FRAME, 0.0, true)
				if car.indicator != 0:
					break
			_check(car.indicator == heading and car.lane == origin, "Clignotant avant chaque changement de voie")
			if not wide and leg == 0:
				copy = Snapshot.decode(Snapshot.encode(run))
				_check(copy != null, "Reprise pendant le clignotement")
			for i in 125:
				run._traffic.advance(run, FRAME, 0.0, true)
				if copy != null:
					copy._traffic.advance(copy, FRAME, 0.0, true)
				if car.swerve_time < 0.0:
					break
			_check(is_equal_approx(car.lane, origin + heading) and car.indicator == 0,
				"Le slalom avance d’une seule voie et repart vers le milieu en bordure")
		if copy != null:
			_check(run.traffic == copy.traffic, "Le slalom reprend à l’identique après sauvegarde")


func _test() -> void:
	_test_weave_rate()
	_test_weaving()
	_test_generation()
	_test_special_traffic()
	Models.new(self, _check).check_models()
	_test_garbage_truck()
	_test_delivery_drops()
	_test_lane_signals(1)
	_test_lane_signals(-1)
	_test_narrow_passage()
	_test_empty_road()
	_test_pattern_traffic()
	_test_pattern_exclusions()
	_test_median_traffic()
	_test_blockade_braking()
	_test_pattern_braking()
	_test_pattern_coop()
	_test_pattern_catalog()
	_test_interrupted_signal()

	var contacts := Contacts.new(self, _check)
	contacts.check_contacts()
	Driving.new(self, _check).check_driving()
	contacts.check_car_impact()
	var scene := Scene.new(self, _check)
	await scene.check_scene()
	if not failed:
		print("Trafic, clignotants, régulateur, accrochages, protection fusée, phares et fin de course vérifiés.")
	quit(int(failed))
