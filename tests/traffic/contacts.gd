extends "../support/check_group.gd"

const CoopRun := preload("res://arcade/coop_run.gd")
const Run := preload("res://arcade/run.gd")
const Traffic := preload("res://arcade/traffic.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const FRAME := 1.0 / 60.0


func check_contacts() -> void:
	_test_passing()
	_test_road_hazards()
	_test_all_road_hazards()
	_test_all_traffic_contacts()
	_test_breakdowns()


func check_car_impact() -> void:
	var slow := _car_impact(30.0, 1, false, false)
	var fast := _car_impact(130.0, -1, false, false)
	var rocket := _car_impact(300.0, 1, true, false)
	_car_impact(60.0, -1, false, true)
	_check(slow > 0.0 and slow < Run.LANE_WIDTH and fast > Run.LANE_WIDTH and rocket > fast,
		"La projection croît avec la vitesse (%.2f, %.2f et %.2f m)" % [slow, fast, rocket])


func _car_impact(speed: float, direction: int, rocket: bool, grace: bool) -> float:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	run.traffic.clear()
	run.speed = speed
	run.rocket_remaining = 100.0 if rocket else 0.0
	run.rocket_grace = 2.0 if grace else 0.0
	run.boost = 1.0
	run.combo_hundredths = 270
	var car: Dictionary = run._traffic.add_vehicle("car", direction, run.lane_x, 1.0)
	var start_lane: float = car.lane
	var hits := []
	run.event_happened.connect(func(kind: String, _points: int):
		if kind == "car_hit": hits.append(kind))
	run.step(FRAME, 0.0, false)
	_check(run.combo_hundredths == (270 if rocket or grace else 100), "Le combo repart seulement si la voiture coûte de la vie")
	for tick in 119:
		run.step(FRAME, 0, false)
	_check(hits.size() == 1 and run.health == (3.0 if rocket or grace else 2.5),
		"Un seul accrochage et le bon nombre de cœurs à %.0f km/h" % speed)
	return absf(car.lane - start_lane) * Run.LANE_WIDTH


func _test_passing() -> void:
	var run := Run.new()
	run.start(27)
	run.speed = Run.ROCKET_SPEED
	run.rocket_remaining = 150.0
	var other := run._traffic.add_vehicle("bus", -1, -1.0, 11.0)
	run.step(0.2, 0, false)
	_check(other.z < -5.0 and run.phase == "driving" and run.health == 3,
		"Un bus croisé dans la voie voisine laisse la course se poursuivre")


func _test_road_hazards() -> void:
	for hazard in ["barrier", "pothole"]:
		var run := Run.new()
		var clear_road := Run.new()
		for course in [run, clear_road]:
			course.start(27)
			course.speed = 105.0
			course.boost = 2.0
		run.objects.append({"id": -1, "type": hazard, "lane": 0.0, "z": 1.0, "passed": false})
		run.step(FRAME, 0.0, false)
		clear_road.step(FRAME, 0.0, false)
		_check(run.health == 2.75 and run.flat == (hazard == "pothole"),
			"Le contact avec %s coûte un quart de cœur" % hazard)
		_check(run.speed == clear_road.speed and run.boost == clear_road.boost,
			"Le contact avec %s préserve la vitesse et le turbo en cours" % hazard)


static func interaction_fixture(index: int) -> Dictionary:
	var coop := CoopRun.new() if index >= 0 else null
	var driver := Run.new() if coop == null else coop.camera_run()
	if coop == null:
		driver.start(27)
	else:
		coop.start(27)
	driver.objects.clear()
	driver.traffic.clear()
	driver.spawns._next_road_item_z = INF
	driver._traffic._next_spawn = INF
	var player := driver if coop == null else coop.players[index]
	var partner := null if coop == null else coop.players[1 - index]
	if partner != null:
		player.depth_offset = 7.0
		player.road_z = player._road_z_at_course(0.0)
		player.world_heading = atan(Run.road_slope(player.road_z))
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	var step := func(frames: int, steer := 0.0) -> void:
		var inputs: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
		if coop != null:
			inputs[index] = Vector4(steer, 0.0, 0.0, 0.0)
		for frame in frames:
			if coop == null:
				driver.step(FRAME, steer, false)
			else:
				coop.step(FRAME, inputs)
	return {"driver": driver, "player": player, "partner": partner, "step": step,
		"events": events, "label": "Solo" if index < 0 else "Joueur %d" % (index + 1)}


func _test_all_road_hazards() -> void:
	for index in [-1, 0, 1]:
		for kind: String in Run.HAZARDS + Run.RARE_HAZARDS + ["rockfall", Run.OIL_SPILL]:
			var state := interaction_fixture(index)
			var driver: Run = state.driver
			var player: Run = state.player
			var partner: Run = state.partner
			var step: Callable = state.step
			var events: Array[String] = state.events
			var label := "%s / %s" % [state.label, kind]
			_check(driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.35, kind), label)
			step.call(1)
			var damage := 0.0
			if kind == "rockfall":
				damage = 0.5
			elif kind in ["barrier", "pothole"]:
				damage = 0.25
			_check(events.count(kind) == 1 and player.health == Run.MAX_HEALTH - damage
				and player.flat == (kind == "pothole"), "%s / événement et dégâts attendus" % label)
			_check(partner == null or (partner.health == Run.MAX_HEALTH and not partner.flat
				and partner.slip == 0.0 and partner.hypnosis_distance_remaining == 0.0),
				"%s / les états du partenaire sont préservés" % label)
			if kind in ["oil", Run.OIL_SPILL]:
				_check_puddle_effect(state, index, label)
			elif kind == "hypnosis":
				var before := player.lane_x
				step.call(10, 1.0)
				_check(player.hypnosis_distance_remaining > 0.0 and player.lane_x < before,
					"%s / la commande de direction est inversée" % label)
			elif kind == "stop_sign":
				step.call(60)
				_check(is_equal_approx(player.speed, Run.INITIAL_TARGET_SPEED * 0.5)
					and (partner == null or player.speed == partner.speed), "%s / arrêt progressif de l’équipe" % label)
				step.call(60)
				_check(is_zero_approx(player.speed) and player._stop_sign_remaining == 0.0, "%s / arrêt au bout de 2 s" % label)
				step.call(8)
				_check(player.speed > 0.0, "%s / reprise automatique" % label)
			step.call(1)
			_check(events.count(kind) == 1, "%s / un seul contact par bus et par objet" % label)


func _check_puddle_effect(state: Dictionary, index: int, label: String) -> void:
	var player: Run = state.player
	var partner: Run = state.partner
	_check(player.slip > 1.5, "%s / la flaque fait déraper le bus qui la touche" % label)
	if partner == null:
		_check(is_equal_approx(player.speed, Run.INITIAL_TARGET_SPEED * 0.8),
			"%s / le bus solo perd 20 %% de vitesse au contact" % label)
		return

	var clear_road := interaction_fixture(index)
	var clear_player: Run = clear_road.player
	var clear_partner: Run = clear_road.partner
	clear_road.step.call(1)
	_check(player.speed == clear_player.speed and partner.speed == clear_partner.speed,
		"%s / la flaque préserve l’allure commune dès le contact" % label)
	state.step.call(12)
	clear_road.step.call(12)
	_check(not is_equal_approx(player.world_heading, clear_player.world_heading),
		"%s / le dérapage modifie le cap du bus touché" % label)
	_check(partner.slip == 0.0 and partner.speed == clear_partner.speed
		and is_equal_approx(partner.world_heading, clear_partner.world_heading)
		and is_equal_approx(partner.lane_x, clear_partner.lane_x)
		and is_equal_approx(partner.road_z, clear_partner.road_z)
		and partner.health == Run.MAX_HEALTH and player.health == Run.MAX_HEALTH,
		"%s / le partenaire poursuit sa trajectoire sans dérapage ni dégâts" % label)


func _test_all_traffic_contacts() -> void:
	for index in [-1, 0, 1]:
		for kind: String in ["car"] + Traffic.HEAVY_VEHICLES:
			for defense in ["", "shield", "rocket", "ghost"]:
				var state := interaction_fixture(index)
				var driver: Run = state.driver
				var player: Run = state.player
				var partner: Run = state.partner
				var step: Callable = state.step
				var events: Array[String] = state.events
				var label := "%s / %s / %s" % [state.label, kind, defense]
				player.shield_active = defense == "shield"
				player.rocket_remaining = 100.0 if defense == "rocket" else 0.0
				if defense == "ghost":
					player.bonuses.activate("ghost")
				var vehicle := driver._traffic.add_vehicle(kind, -1, player.lane_x, player.road_z - driver.road_z + 0.35)
				step.call(5)
				var protected: bool = defense in ["shield", "ghost"] or (defense == "rocket" and kind == "car")
				var damage := 0.0 if protected else (1.0 if kind in Traffic.HEAVY_VEHICLES else 0.5)
				var event := "truck_hit" if kind == "garbage_truck" else kind + "_hit"
				var event_count := 0 if defense in ["shield", "ghost"] else 1
				_check(player.health == Run.MAX_HEALTH - damage and not player.shield_active
					and events.count(event) == event_count and events.count("shield_used") == int(defense == "shield")
					and vehicle.has("impact") == (defense != "ghost"), "%s / dégâts, protection et réaction du trafic" % label)
				_check(partner == null or partner.health == Run.MAX_HEALTH, "%s / le partenaire garde ses cœurs" % label)


func _test_breakdowns() -> void:
	for kind: String in Hazards.BREAKDOWNS:
		var damage: float = Hazards.DEFINITIONS[kind].damage
		for index in [-1, 0, 1]:
			var state := interaction_fixture(index)
			var driver: Run = state.driver
			var player: Run = state.player
			var lane := player.lane_x + 0.2
			var z := player.road_z - driver.road_z + 1.0
			driver.spawns.add_object(lane, z, kind, {"yaw": PI})
			var stopped := driver.objects[0]
			var moving := interaction_fixture(index)
			var other: Dictionary = moving.driver._traffic.add_vehicle(Hazards.BREAKDOWNS[kind], -1, lane, z)
			var label := "%s / %s" % [state.label, kind]
			for frames in [1, 4, 9, 15]:
				state.step.call(frames)
				moving.step.call(frames)
				_check(stopped.has("impact") and other.has("impact")
					and is_equal_approx(stopped.lane, other.lane) and is_equal_approx(stopped.yaw - PI, other.yaw)
					and is_equal_approx(stopped.get("height", 0.0), other.height)
					and is_equal_approx(stopped.get("pitch", 0.0), other.pitch)
					and is_equal_approx(stopped.get("roll", 0.0), other.roll),
					"%s / mêmes déport, rotation et envol que dans le trafic" % label)
			_check(player.health == Run.MAX_HEALTH - damage and state.events.count("road_hazard_hit") == 1
				and (state.partner == null or state.partner.health == Run.MAX_HEALTH),
				"%s / un seul choc sur le bus touché" % label)

		for defense in ["shield", "rocket", "grace", "ghost", "boost"]:
			var state := interaction_fixture(-1)
			var player: Run = state.player
			match defense:
				"shield": player.shield_active = true
				"rocket": player.rocket_remaining = 100.0
				"grace": player.rocket_grace = 1.0
				"ghost": player.bonuses.activate("ghost")
				"boost": player.boost = 1.0
			player.spawns.add_object(0.0, 1.0, kind)
			state.step.call(6)
			_check(player.objects[0].has("impact") == (defense != "ghost") and not player.shield_active
				and player.health == Run.MAX_HEALTH - (damage if defense == "boost" else 0.0)
				and (defense != "boost" or player.boost > 0.0), "%s / effet de %s au contact" % [kind, defense])

		var fatal := interaction_fixture(-1)
		var bus: Run = fatal.player
		bus.health = damage
		bus.spawns.add_object(0.0, 1.0, kind)
		fatal.step.call(6)
		if kind == "broken_bus":
			_check(bus.phase == "crashing" and bus.crash_progress > 0.0 and fatal.events == ["bus_crash"],
				"Un dernier choc contre un bus en panne déclenche le vol plané")
		else:
			_check(bus.phase == "stopping" and bus.objects[0].get("height", 0.0) > 0.0,
				"La voiture reste animée pendant le freinage final")
