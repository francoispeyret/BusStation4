extends SceneTree

const CoopRun := preload("res://arcade/coop_run.gd")
const Run := preload("res://arcade/run.gd")
const Traffic := preload("res://arcade/traffic.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Car := preload("res://view/traffic_car.gd")
const TrafficModels := preload("res://view/traffic_models.gd")
const TrafficView := preload("res://view/traffic_view.gd")
const Stage := preload("res://view/coach_stage.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const TuningCar := preload("res://view/jackie_car.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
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
			if vehicle.type == "car" and absf(vehicle.lane - roundf(vehicle.lane)) > 0.1:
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
	run._take_off()
	run._traffic.add_vehicle("motorcycle", -1, 0.0, 2.0)
	run.step(0.10, 0.0, false)
	_check(run.dodging and run.can_spin and run.combo_hundredths == 110,
		"Un rebond au décollage ne déclenche pas une figure sans commande")


func _test_model_sizes() -> void:
	var traffic := TrafficView.new()
	for kind: String in Traffic.EXTRA_TRAFFIC:
		var variant_count := TuningCar.PROFILES.size() if kind == "jackie_car" else 1
		for variant in variant_count:
			var model := traffic._make_vehicle({"type": kind, "variant": variant, "color_index": 0})
			var bounds := model.transform * TrafficView._geometry_bounds(model)
			_check(absf(bounds.position.y) < 0.001, "Les roues de %s touchent le sol" % kind)
			if kind in ["tractor", "jackie_car"]:
				_check(bounds.size.x >= Hazards.MINIMUM_WIDTH, "%s prend au moins 80 %% de la voie" % kind)
			else:
				_check(Traffic.SIZES[kind].x * 2.0 < Hazards.MINIMUM_WIDTH, "Collision étroite de " + kind)
			if kind != "jackie_car":
				# Les deux motos laissent une marge de collision autour des roues et du pilote.
				var size: Vector3 = Traffic.SIZES[kind] * Vector3(2, 1, 2)
				if kind == "motorcycle":
					size = Vector3(0.822, 1.675, 2.06)
				elif kind == "chopper":
					size = Vector3(0.942, 1.619, 2.4116)
				_check(bounds.size.distance_to(size) < 0.001, "Gabarit avec roues de " + kind)
			model.free()
	for kind: String in Hazards.BREAKDOWNS:
		for variant in 3:
			var model := traffic.make_breakdown({"type": kind, "variant": variant})
			root.add_child(model)
			var bounds := model.transform * TrafficView._geometry_bounds(model)
			_check(absf(bounds.position.y) < 0.001, "%s en panne repose sur ses roues" % kind)
			if kind == "broken_bus":
				_check(bounds.size.x >= Hazards.MINIMUM_WIDTH, "Le bus en panne prend au moins 80 % de la voie")
			else:
				var car := traffic._make_vehicle({"type": "car", "variant": variant, "color_index": 0})
				var original := car.transform * TrafficView._geometry_bounds(car)
				_check(bounds.size.is_equal_approx(original.size), "Une voiture en panne conserve le gabarit de la voiture en circulation")
				_check(absf(bounds.size.z - Traffic.CAR_HALF_LENGTH * 2.0) < 0.001 and not model.has_node("Headlights")
					and model.get_node("BreakdownSmoke").position.z < -1.5, "Panne avec fumée au capot et phares éteints")
				car.free()
			model.free()
	traffic.free()


func _test_traffic_meshes() -> void:
	var traffic := TrafficView.new()
	var wheels := {"motorcycle": 2, "chopper": 2, "garbage_truck": 6}
	for kind: String in ["car"] + Traffic.EXTRA_TRAFFIC:
		if kind == "jackie_car":
			continue
		for variant in (3 if kind == "car" else 1):
			var body := traffic._make_vehicle({"type": kind, "variant": variant, "color_index": 5}) as TrafficModels
			var close := body.mesh
			var wheel := body.wheels[0]
			var tire := wheel.mesh
			_check(body.wheels.size() == wheels.get(kind, 4), "Nombre de roues de " + kind)
			_check(body.get_node("Headlights").position.z < 0.0, "Faisceau à l'avant de " + kind)
			var overrides := []
			var glass := 0
			for i in close.get_surface_count():
				overrides.append(body.get_surface_override_material(i))
				var paint := body.get_active_material(i) as StandardMaterial3D
				if paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					glass += 1
			_check(glass == (1 if kind == "convertible" else 0), "Seul le pare-brise du cabriolet est transparent")
			if kind in ["car", "convertible", "motorcycle", "chopper"]:
				_check(overrides[Car.BODY] == traffic._paints[5], "Teinte de circulation de " + kind)
			var lod := (kind == "car" and variant == 1) or kind in ["motorcycle", "chopper", "convertible"]
			body.set_nearby(false)
			_check((body.mesh != close) == lod and (wheel.mesh != tire) == lod, "Niveau de détail de " + kind)
			if lod:
				_check(body.mesh.get_faces().size() < close.get_faces().size(), "Allègement à distance de " + kind)
			for i in overrides.size():
				_check(body.get_surface_override_material(i) == overrides[i], "Matériaux à distance de " + kind)
			body.set_nearby(true)
			_check(body.mesh == close and wheel.mesh == tire, "Retour de la géométrie proche de " + kind)
			body.roll(0.13, 0.1)
			for part in body.wheels:
				_check(is_equal_approx(part.rotation.x * part.position.y, -0.13)
					and is_equal_approx(part.rotation.y, 0.1 if part.position.z < 0.0 else 0.0), "Roulement et braquage de " + kind)
			body.free()
	traffic.free()


func _wheel_clearance(wheel: MeshInstance3D, camera: Camera3D) -> float:
	# Mesurer les sommets rendus, même quand aucune facette du pneu n’est horizontale.
	var lowest := INF
	var pose := wheel.global_transform
	for surface in wheel.mesh.get_surface_count():
		for vertex: Vector3 in wheel.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var point := pose * vertex
			lowest = minf(lowest, point.y - Terrain.ground_bend(point, camera))
	return lowest


func _test_coach_grounding() -> void:
	var stage := Stage.new()
	root.add_child(stage)
	var traffic := TrafficView.new()
	var run := Run.new()
	var fleet: Array = Stage.MODELS.get_meta("fleet")
	for i in fleet.size():
		var id: String = fleet[i].id
		var bus := traffic._make_bus(i)
		var bounds := bus.transform * TrafficView._geometry_bounds(bus)
		_check(absf(bounds.position.y) < 0.001, "Appui du bus %s dans la circulation" % id)
		bus.free()
		stage.set_coach(id)
		run.start(27)
		run.objects.clear()
		for distance: float in [0.0, 1.53, 8.19]:
			run.road_z = distance
			run.steer = 0.0 if distance == 0.0 else 0.96
			run.world_heading = atan(Run.Road.road_slope(distance)) + 0.15 * run.steer
			run.active_bonus = "shock_absorber" if distance > 8.0 else ""
			stage.render_run(run, distance == 0.0)
			for wheel in stage.wheels:
				var gap := _wheel_clearance(wheel, stage.camera)
				_check(absf(gap) < 0.001, "%s à %.2f m, écart sous une roue %.4f m" % [id, distance, gap])
		var layers := {}
		var enamel := false
		for source: StandardMaterial3D in stage.paints:
			if source.has_meta("glass_layer"):
				layers[source.get_meta("glass_layer")] = true
				_check(not source.detail_enabled, "Pas de pigment sur le verre de " + id)
			enamel = enamel or source.has_meta("enamel")
		_check(enamel and layers.size() == 3, "Tôle et trois tons de verre pour " + id)
		var contacts := stage.wheels.size() + (2 if stage.trailer_body else 1)
		_check(stage._contact.visible and stage._contact.multimesh.instance_count == contacts,
			"Une ombre de contact par roue et par caisse de " + id)
		run.request_dodge(1)
		for frame in roundi(Run.DODGE_SECONDS / FRAME):
			run.step(FRAME, 0.0, false)
			stage.render_run(run)
			if frame == 4:
				_check(stage._skid.visible and stage.coach.rotation.z > 0.08, "Dérapage visible de " + id)
				for wheel in stage.wheels:
					_check(absf(_wheel_clearance(wheel, stage.camera)) < 0.001, "Pneus en appui en dérapage sur " + id)
				stage.reduced_motion = true
				stage.render_run(run)
				_check(not stage._skid.visible and is_zero_approx(stage.coach.rotation.z),
					"Les animations réduites coupent le roulis et la fumée de dérapage.")
				stage.reduced_motion = false
	for tick in 30:
		run.step(FRAME, 0.0, false)
	stage.render_run(run)
	_check(not stage._skid.visible, "La fumée se dissipe après l’esquive.")
	run.start(27)
	run.request_dodge(1)
	run.step(Run.DODGE_SECONDS * 0.25, 0.0, false)
	stage.render_run(run)
	var manual_roll := stage.coach.rotation.z
	run.start(27)
	run.objects.clear()
	run._add_object(-0.2, 1.0, "duck")
	run.step(FRAME, 0.0, false)
	run.step(Run.DODGE_SECONDS * 0.25, 0.0, false)
	stage.render_run(run)
	_check(stage._skid.visible and is_equal_approx(absf(stage.coach.rotation.z), manual_roll),
		"L’esquive imposée reproduit le roulis et la fumée du dérapage volontaire")
	stage.reduced_motion = true
	stage.render_run(run)
	_check(not stage._skid.visible and is_zero_approx(stage.coach.rotation.z),
		"Les animations réduites s’appliquent aussi aux esquives imposées")
	stage.reduced_motion = false
	run.start(27)
	run.jump_height = 0.14
	stage.render_run(run)
	var contact := stage._contact.material_override as ShaderMaterial
	_check(stage._contact.visible and float(contact.get_shader_parameter("strength")) < 0.95,
		"L’empreinte s’atténue dès le décollage")
	run.jump_height = 2.0
	stage.render_run(run)
	_check(not stage._contact.visible, "Aucune empreinte au sol en plein saut")
	for wheel in stage.wheels:
		_check(_wheel_clearance(wheel, stage.camera) > 1.0, "Les roues décollent avec le bus pendant le saut")
	for input: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
		run.start(27)
		run.objects.clear()
		run.speed = 90.0
		run._take_off()
		run.step(0.15, input.x, false, input.y)
		stage.render_run(run)
		var pose := stage.coach.basis
		_check(pose.y.x * input.x + pose.z.y * input.y > 0.85,
			"Le premier quart de tour suit la direction choisie %s" % input)
		run.step(Run.SPIN_SECONDS * 0.5 - 0.15, 0.0, false)
		stage.render_run(run)
		_check(stage.coach.basis.y.y < -0.85 and stage.driver_label_position().y > stage.coach.position.y,
			"À mi-figure le bus est retourné et son étiquette reste au-dessus")
		stage.reduced_motion = true
		stage.render_run(run)
		_check(stage.coach.basis.y.y > 0.85 and run.combo_hundredths == 115,
			"En animations réduites, seule une légère inclinaison indique la figure")
		stage.reduced_motion = false
		for frame in 48:
			run.step(FRAME, 0.0, false)
		stage.render_run(run)
		_check(stage.coach.basis.y.y > 0.99 and run.jump_height == 0.0,
			"La caisse revient sur ses roues à la réception")
	run.start(27)
	run.lane_x = 1.65
	run._update_wheel_contact()
	stage.render_run(run)
	var grid := Stage.TerrainGrid.new(run, 0)
	for wheel in stage.wheels:
		var center := wheel.global_position
		var level := grid.height(center.x, run.road_z - center.z)
		_check(absf(_wheel_clearance(wheel, stage.camera) - level) < 0.001,
			"Les roues suivent leur côté de la bordure malgré les vibrations")
	traffic.free()
	stage.free()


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
	run._add_pattern_row("#-#", 95.0, 1)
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
			road._add_pattern_row(cell + ("-#-#" if wide else "-#"), 95.0, 1)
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
	run._add_pattern_row("#-#", initial, 1)
	run._traffic.advance(run, 0.0, 0.0, true)
	_check(run.traffic.size() == 1 and absf(run.traffic[0].z - initial) >= Traffic.SPAWN_CLEARANCE,
		"Sur route vide, un autre emplacement permet la reprise du trafic hors de la porte.")
	run._traffic.reset(41)
	run._traffic._next_spawn = 0.0
	for z in range(140, 181, 10):
		run._add_pattern_row("#-#", z, 1)
	run._traffic.advance(run, 0.0, 0.0, true)
	_check(run.traffic.is_empty(), "Aucun véhicule ne force le passage si tous les emplacements sont occupés.")


func _test_pattern_traffic() -> void:
	var run := Run.new()
	run.start(0xfedcba98)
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
	run._add_pattern_row("#-#", 60.0, 1)
	run._traffic.advance(run, FRAME, 0.0, true)
	_check(run.traffic.is_empty() and run._traffic.pattern_queue.size() == 1,
		"Un mur empêche le départ du véhicule dans son couloir")
	run.objects.clear()
	run._traffic.advance(run, FRAME, 0.0, true)
	_check(run.traffic.size() == 1 and run._traffic.pattern_queue.is_empty(),
		"Le trafic du motif repart si le passage se libère à temps")
	for edge: float in [Run.Road.stop_z(1) - Run.Road.STOP_CLEAR_BEFORE,
			Run.Toll.gate_z(8) + Run.Toll.CLEAR_FROM]:
		run.traffic.clear()
		run.road_z = edge - 85.0
		run._traffic.plan_pattern_vehicle(1.0, edge - 8.0, -1)
		run._traffic.advance(run, FRAME, 0.0, true)
		_check(run.traffic.is_empty(), "La projection du départ épargne le quai et le péage")
		run.road_z = edge - 30.0
		run._traffic.advance(run, FRAME, 55.0, true)
		_check(run.traffic.is_empty() and run._traffic.pattern_queue.is_empty(),
			"Une occasion dépassée ne provoque pas d’apparition tardive")


func _test_pattern_braking() -> void:
	for direction: int in [-1, 1]:
		var run := Run.new()
		run.start(27)
		run.objects.clear()
		run._traffic.reset(27)
		run._traffic._next_spawn = INF
		var wall := 85.0 + direction * 30.0
		run._add_pattern_row("#-#", wall, 1)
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
				if not ("v" in rows[0] or "V" in rows[-1]):
					continue
				for percent in [5, 350]:
					run.start(index + 1)
					run.objects.clear()
					run._traffic.reset(run.course_seed)
					run._traffic._next_spawn = INF
					var offsets := Patterns.offsets(rows, Run.RoadDensity.gaps(percent).x)
					var cones := Patterns.cone_rows(run._placement_rng, percent)
					run._place_pattern(rows, offsets, 220.0, 1, cones)
					for i: int in [0, rows.size() - 1]:
						var direction := 1 if i == 0 else -1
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


func _interaction_fixture(index: int) -> Dictionary:
	var coop := CoopRun.new() if index >= 0 else null
	var driver := Run.new() if coop == null else coop.camera_run()
	if coop == null:
		driver.start(27)
	else:
		coop.start(27)
	driver.objects.clear()
	driver.traffic.clear()
	driver._next_road_item_z = INF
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
			var state := _interaction_fixture(index)
			var driver: Run = state.driver
			var player: Run = state.player
			var partner: Run = state.partner
			var step: Callable = state.step
			var events: Array[String] = state.events
			var label := "%s / %s" % [state.label, kind]
			_check(driver._add_object(player.lane_x, player.road_z - driver.road_z + 0.35, kind), label)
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

	var clear_road := _interaction_fixture(index)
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
				var state := _interaction_fixture(index)
				var driver: Run = state.driver
				var player: Run = state.player
				var partner: Run = state.partner
				var step: Callable = state.step
				var events: Array[String] = state.events
				var label := "%s / %s / %s" % [state.label, kind, defense]
				player.shield_active = defense == "shield"
				player.rocket_remaining = 100.0 if defense == "rocket" else 0.0
				if defense == "ghost":
					player._activate_road_bonus("ghost")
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
			var state := _interaction_fixture(index)
			var driver: Run = state.driver
			var player: Run = state.player
			var lane := player.lane_x + 0.2
			var z := player.road_z - driver.road_z + 1.0
			driver._add_object(lane, z, kind, {"yaw": PI})
			var stopped := driver.objects[0]
			var moving := _interaction_fixture(index)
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
			var state := _interaction_fixture(-1)
			var player: Run = state.player
			match defense:
				"shield": player.shield_active = true
				"rocket": player.rocket_remaining = 100.0
				"grace": player.rocket_grace = 1.0
				"ghost": player._activate_road_bonus("ghost")
				"boost": player.boost = 1.0
			player._add_object(0.0, 1.0, kind)
			state.step.call(6)
			_check(player.objects[0].has("impact") == (defense != "ghost") and not player.shield_active
				and player.health == Run.MAX_HEALTH - (damage if defense == "boost" else 0.0)
				and (defense != "boost" or player.boost > 0.0), "%s / effet de %s au contact" % [kind, defense])

		var fatal := _interaction_fixture(-1)
		var bus: Run = fatal.player
		bus.health = damage
		bus._add_object(0.0, 1.0, kind)
		fatal.step.call(6)
		if kind == "broken_bus":
			_check(bus.phase == "crashing" and bus.crash_progress > 0.0 and fatal.events == ["bus_crash"],
				"Un dernier choc contre un bus en panne déclenche le vol plané")
		else:
			_check(bus.phase == "stopping" and bus.objects[0].get("height", 0.0) > 0.0,
				"La voiture reste animée pendant le freinage final")


func _test_placement() -> void:
	for input: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2(1.0, 1.0)]:
		var run := Run.new()
		run.start(27)
		var start_heading := run.world_heading
		run.step(0.2, input.x, false, input.y)
		var expected_depth := minf(input.limit_length().y * Run.PLACEMENT_SPEED * 0.2, Run.SOLO_DEPTH_OFFSET)
		var actual_depth := Run.Road.metres_at_z(run.road_z) - run.distance
		_check(is_equal_approx(actual_depth, expected_depth) and is_equal_approx(run.depth_offset, expected_depth),
			"Le placement en profondeur respecte la commande %s" % input)
		_check(is_equal_approx(Run.Road.metres_at_z(run.course_z()), run.distance),
			"La progression suit la distance de conduite après un déplacement dans la zone")
		if input.x != 0.0:
			_check((run.world_heading - start_heading) * input.x > 0.0 and run.lane_x * input.x > 0.0,
				"Le braquage %s change le cap et la trajectoire dans le sens demandé" % input)

	var stopped := Run.new()
	stopped.start(27)
	stopped.speed = 0.0
	stopped.target_speed = 0.0
	var stopped_heading := stopped.world_heading
	stopped.step(0.2, 1.0, false)
	_check(stopped.steer > 0.0 and stopped.lane_x == 0.0 and stopped.road_z == 0.0
		and stopped.world_heading == stopped_heading, "Le bus immobile braque ses roues sur place")
	var cone := {"id": -1, "type": "cone", "lane": 0.0, "z": 6.0, "passed": false}
	stopped.objects.append(cone)
	var car := stopped._traffic.add_vehicle("car", 1, 1.0, 12.0)
	car.speed = 0.0
	var placement_seconds := Run.SOLO_DEPTH_OFFSET / Run.PLACEMENT_SPEED
	stopped.step(placement_seconds, 0.0, false, 1.0)
	_check(stopped.road_z > 0.0 and stopped.speed == 0.0 and stopped.target_speed == 0.0
		and stopped.distance == 0.0 and stopped.score == 0,
		"Le placement du bus arrêté déplace sa position physique sans ajouter de mètres ni de points")
	_check(is_equal_approx(stopped.road_z + cone.z, 6.0) and is_equal_approx(stopped.road_z + car.z, 12.0)
		and not cone.passed, "Les objets et les véhicules gardent leur position absolue pendant le placement")
	var hazard := {"id": -2, "type": "barrier", "lane": 0.0,
		"z": Run.Road.z_at_distance(-2.85) - stopped.road_z, "passed": false}
	stopped.objects.append(hazard)
	stopped.step(FRAME, 0.0, false)
	_check(not hazard.passed, "La barrière est hors de portée à la butée avant")
	stopped.step(placement_seconds, 0.0, false, -1.0)
	_check(is_zero_approx(stopped.road_z) and stopped.depth_offset == 0.0 and stopped.target_speed == 0.0,
		"Le bus arrêté peut revenir à sa position de départ")
	_check(hazard.passed and stopped.health == 2.75, "Le recul solo détecte le contact à la position réelle du bus")


func _test_manual_steering() -> void:
	var run := Run.new()
	run.start(27)
	var initial_heading := run.world_heading
	var initial_x := Run.road_x(run.road_z)
	_step_on_clear_road(run, 120)
	var straight_x := initial_x + run.road_z * tan(initial_heading)
	var actual_x := Run.road_x(run.road_z) + run.lane_x * Run.LANE_WIDTH
	_check(is_equal_approx(run.world_heading, initial_heading) and is_equal_approx(actual_x, straight_x)
		and run.lane_x > 0.3, "Sans commande le bus garde sa trajectoire et quitte le centre dans le virage")

	run.start(27)
	for frame in 18:
		run.step(FRAME, 0.4, false)
	_step_on_clear_road(run, 60)
	var turned_heading := run.world_heading
	_step_on_clear_road(run, 12)
	_check(turned_heading > initial_heading + 0.02 and run.steer == 0.0
		and is_equal_approx(run.world_heading, turned_heading),
		"Relâcher la direction recentre les roues et conserve le cap acquis par le braquage")


func _test_guidance() -> void:
	var run := Run.new()
	run.guidance_enabled = true
	for direction in [-1, 1]:
		run.start(27)
		run.step(0.2, direction * 0.5, false)
		var lane := run.lane_x
		_check(is_equal_approx(lane * Run.LANE_WIDTH, direction * 0.1 * Run.PLACEMENT_SPEED)
			and run.heading * direction > 0.0, "Le guidage respecte l’intensité du braquage.")
		_step_on_clear_road(run, 120)
		_check(is_equal_approx(run.lane_x, lane) and is_equal_approx(run.world_heading, atan(Run.road_slope(run.road_z))),
			"Après relâchement, le bus suit la courbe au décalage choisi.")
		run.start(27)
		for frame in 60:
			run.step(FRAME, direction, false)
		_check(is_equal_approx(run.lane_x, direction) and run.shoulder_contact == 0.0,
			"Un appui prolongé s’arrête sur la voie extérieure.")
		run.request_dodge(-direction)
		_step_on_clear_road(run, 40)
		_check(not run.dodging and is_zero_approx(run.lane_x), "Le guidage reprend après une esquive.")
	run.start(27)
	run._add_object(0.0, 7.0, "barrier")
	for frame in 30:
		run.step(FRAME, 0.0, false)
	_check(run.health == Run.MAX_HEALTH - 0.25, "Le guidage laisse au pilote le soin d’éviter les obstacles.")
	run._encounter({"type": "oil"})
	run.step(0.2, 0.0, false)
	_check(run.slip > 0.0 and absf(run.heading) > 0.001, "La flaque fait déraper le bus guidé.")
	_step_on_clear_road(run, 210)
	_check(is_zero_approx(run.heading) and absf(run.lane_x) <= 1.001, "Le bus retrouve la route après la glissade.")


func _test_dodge() -> void:
	var run := Run.new(false, false)
	for direction in [-1, 1]:
		for steps in [2, 18, 36]:
			run.start(27)
			run.request_dodge(direction)
			for tick in steps:
				run.step(Run.DODGE_SECONDS / steps, 0.0, false)
				if tick + 1 == steps / 2:
					_check(is_equal_approx(run.lane_x, direction * 0.5) and direction * run.heading > 0.15,
						"Le bus se présente en travers à mi-esquive.")
					run.release_controls()
					run.request_dodge(-direction)
			_check(not run.dodging and is_equal_approx(run.lane_x, float(direction))
				and is_zero_approx(run.heading) and is_zero_approx(run.steer),
				"Le bus se redresse sur la voie voisine, même après une pause ou un double appui.")
			_check(is_equal_approx(run.distance, Run.INITIAL_TARGET_SPEED / 3.6 * Run.DODGE_SECONDS)
				and run.score == floori(run.distance), "L’esquive seule ne donne ni mètres ni points supplémentaires.")
			run.request_dodge(direction)
			_check(not run.dodging, "La voie extérieure ne mène pas sur l’accotement.")
	run.start(27, false, 0.6)
	run.request_dodge(1)
	run.step(0.15, 0.0, false)
	run.step(0.15, 0.0, false)
	_check(is_equal_approx(run.lane_x, 1.0), "Une esquive partielle s’arrête au centre de la voie extérieure.")
	run.start(27)
	run._add_object(0.5, 3.0, "barrier")
	run.request_dodge(1)
	run.step(0.2, 0.0, false)
	_check(run.health == Run.MAX_HEALTH - 0.25, "Le bus touche une barrière pendant le dérapage.")
	run.start(27)
	_check(not run.dodging, "Un nouveau départ efface l’esquive.")
	run._encounter({"type": "hypnosis"})
	run.request_dodge(1)
	run.step(0.15, 0.0, false)
	_check(run.lane_x < -0.49, "L’hypnose inverse aussi l’esquive.")
	run._encounter({"type": "oil"})
	run.request_dodge(-1)
	_check(not run.dodging, "L’huile interrompt le dérapage et empêche d’en relancer un pendant la glissade.")
	run.start(27)
	run._take_off()
	run.request_dodge(1)
	_check(not run.dodging, "Impossible d’esquiver en vol.")
	run.start(27)
	run.speed = 0.0
	run.request_dodge(1)
	_check(not run.dodging, "Impossible d’esquiver à l’arrêt.")


func _test_cruise_speed() -> void:
	var run := Run.new()
	run.start(27)
	_check(run.target_speed == 70.0 and run.speed == 70.0, "Une partie démarre à 70 km/h")
	var travel_seconds := Run.SOLO_DEPTH_OFFSET / Run.PLACEMENT_SPEED
	var time_at_limit := FRAME - travel_seconds
	_check(time_at_limit > 0.0, "En solo, une pression à fond atteint la butée en moins d’une image à 60 Hz")
	_step_on_centerline(run, 1, 1.0)
	_check(run.depth_offset == Run.SOLO_DEPTH_OFFSET
		and is_equal_approx(run.target_speed, 70.0 + Run.TARGET_SPEED_RATE * time_at_limit),
		"La consigne augmente dès la première image à la butée avant solo")
	_step_on_centerline(run, 120, 1.0)
	_check(run.target_speed == 90.0 and run.speed == 90.0, "La consigne et la vitesse plafonnent à 90 km/h")
	for hearts in [3.0, 2.75, 2.0, 1.0, 0.25]:
		run.distance = 3000.0
		run.health = hearts
		run.flat = true
		run.speed = 89.9
		_step_on_centerline(run, 1)
		_check(run.speed == 90.0, "Consigne tenue sur la chaussée avec %.2f cœurs et un pneu crevé" % hearts)
	_step_on_centerline(run, 1, -1.0)
	_check(run.depth_offset == 0.0 and is_equal_approx(run.target_speed, 90.0 - Run.TARGET_SPEED_RATE * time_at_limit),
		"La consigne diminue dès la première image à la butée arrière solo")
	_step_on_centerline(run, 29, -1.0)
	var target := run.target_speed
	_check(target < 71.0 and is_equal_approx(run.speed, target), "Un appui prolongé à la butée proche ralentit le bus")
	_step_on_centerline(run, 60, 0.0, true)
	_check(is_equal_approx(run.target_speed, target) and run.speed == 34.0,
		"Le frein agit sur la vitesse et conserve la consigne")
	_step_on_centerline(run, 240, -1.0)
	_check(run.target_speed == 0.0 and run.speed == 0.0, "La consigne minimale permet de s’immobiliser")
	_step_on_centerline(run, 1, 1.0)
	_check(run.target_speed > 0.0 and run.speed > 0.0 and run.depth_offset == Run.SOLO_DEPTH_OFFSET,
		"Une pression vers l’avant fait repartir le bus arrêté dès la première image")
	run.start(27, true)
	_check(run.target_speed == 70.0 and run.speed == 0.0 and run.depth_offset == 0.0,
		"Le départ cinématique réinitialise le placement et la consigne")
	_step_on_centerline(run, 193)
	_check(run.phase == "driving" and run.speed == 70.0, "Le départ cinématique amène le bus à 70 km/h")


func _test_shoulder_speed() -> void:
	var run := Run.new()
	run.start(27, false, 1.1)
	run.world_heading += 0.22
	_step_on_clear_road(run, 1)
	var before := run.speed
	_check(run.shoulder_contact > 0.0 and run.shoulder_contact < 0.25
		and run.rear_wheels.all(func(wheel: Dictionary) -> bool: return wheel.contact == 0.0),
		"Un seul pneu avant est en contact avec l’accotement.")
	_step_on_clear_road(run, 1)
	_check(run.speed < before and run.target_speed == 70.0, "Un seul pneu sur l’accotement déclenche le ralentissement.")

	run.start(27, false, 1.7)
	var on_road := Run.new()
	on_road.start(27)
	for coach: Run in [run, on_road]:
		coach.target_speed = 80.0
		coach.speed = 80.0
		coach.boost = 1.25
		_step_on_clear_road(coach, 60)
	_check(run.shoulder_contact > 0.0 and on_road.shoulder_contact == 0.0
		and run.speed > 110.0 and is_equal_approx(run.speed, on_road.speed)
		and is_equal_approx(run.distance, on_road.distance) and run.boost > 0.0,
		"Le turbo accélère à l’identique sur la chaussée et l’accotement")
	_step_on_clear_road(run, 120)
	_check(run.shoulder_contact > 0.0 and run.boost == 0.0
		and is_equal_approx(run.speed, 56.0) and run.target_speed == 80.0,
		"L’allure revient à 70 % de la consigne quand le turbo s’épuise sur l’accotement")

	run.start(27, false, 1.7)
	on_road.start(27)
	for coach: Run in [run, on_road]:
		coach.target_speed = 80.0
		coach.speed = 56.0
		coach.rocket_remaining = 50.0
		_step_on_clear_road(coach, 60)
	_check(run.shoulder_contact > 0.0 and on_road.shoulder_contact == 0.0
		and run.speed > 100.0 and is_equal_approx(run.speed, on_road.speed)
		and is_equal_approx(run.distance, on_road.distance)
		and is_equal_approx(run.rocket_remaining, on_road.rocket_remaining),
		"La fusée accélère et se consomme à l’identique sur la chaussée et l’accotement")
	_step_on_clear_road(run, 180)
	_check(run.shoulder_contact > 0.0 and run.rocket_remaining == 0.0
		and is_equal_approx(run.speed, 56.0) and run.target_speed == 80.0,
		"L’allure revient à 70 % de la consigne quand la fusée s’épuise sur l’accotement")

	run.start(27, false, 1.7)
	_step_on_clear_road(run, 60, 0.0, true)
	_check(run.shoulder_contact > 0.0 and run.speed <= 34.0 and run.target_speed == 70.0,
		"Le frein peut ralentir davantage sans modifier la consigne.")
	run.rocket_remaining = 100.0
	run._encounter({"type": "stop_sign"})
	_step_on_clear_road(run, 120)
	_check(run.shoulder_contact > 0.0 and is_zero_approx(run.speed)
		and run.rocket_remaining == 0.0 and run.target_speed == 70.0,
		"Le STOP annule la fusée et immobilise le bus sur l’accotement.")


func _test_powered_speed() -> void:
	var run := Run.new()
	for power: String in ["boost", "rocket_remaining"]:
		run.start(27)
		run.set(power, 1.25 if power == "boost" else 400.0)
		_step_on_centerline(run, 60, -1.0, true)
		_check(run.speed > 90.0 and is_equal_approx(run.target_speed, 30.0),
			"Le bonus %s accélère pendant que le joueur réduit sa consigne" % power)
		_step_on_centerline(run, 600)
		_check(run.get(power) == 0.0 and is_equal_approx(run.speed, 30.0),
			"Le bus retrouve sa consigne après le bonus %s" % power)


func _step_on_clear_road(run: Run, frames: int, depth_input := 0.0, brake := false) -> void:
	for frame in frames:
		run.traffic.clear()
		for object in run.objects:
			object.passed = true
		run.step(FRAME, 0.0, brake, depth_input)


func _step_on_centerline(run: Run, frames: int, depth_input := 0.0, brake := false) -> void:
	for frame in frames:
		run.lane_x = 0.0
		run.world_heading = atan(Run.road_slope(run.road_z))
		run._update_wheel_contact()
		_step_on_clear_road(run, 1, depth_input, brake)


func _lane_point(run: Run, lane: float, z: float, camera: Camera3D) -> Vector3:
	var point := Vector3(Run.Road.road_x(run.road_z + z) + lane * Run.LANE_WIDTH, 0, -z)
	point.y = Terrain.ground_bend(point, camera)
	return point


func _test_road_alignment(run: Run, traffic, camera: Camera3D) -> void:
	# Une caméra de biais par rapport aux voies crée aussi une pente transversale.
	camera.position = Vector3(Run.Road.road_x(run.road_z), 5.0, 0.0)
	camera.look_at(camera.position + Vector3(0.36, -0.12, -1.0))
	for z: float in [8.0, 24.0, 150.0]:
		for vehicle in run.traffic:
			vehicle.z = z
		traffic.render_run(run, camera, 0.0)
		for vehicle in run.traffic:
			var node: Node3D = traffic._vehicles[vehicle.id]
			var front := _lane_point(run, vehicle.lane, z + 0.5, camera)
			var rear := _lane_point(run, vehicle.lane, z - 0.5, camera)
			var right := _lane_point(run, vehicle.lane + 0.1, z, camera)
			var left := _lane_point(run, vehicle.lane - 0.1, z, camera)
			var forward := rear.direction_to(front)
			var up := (right - left).cross(forward).normalized()
			var label := "La voiture" if vehicle.type == "car" else "Le bus"
			_check((-node.basis.z).angle_to(forward * float(vehicle.direction)) < 0.005,
				"%s suit la tangente de sa voie à %.0f m" % [label, z])
			_check(node.basis.y.angle_to(up) < 0.005,
				"%s garde ses roues dans le plan de la chaussée à %.0f m" % [label, z])

	var car: Dictionary = run.traffic[0]
	car.z = 8.0
	car.yaw = 0.27
	car.pitch = -0.13
	car.roll = 0.31
	traffic.render_run(run, camera, 0.0)
	var model: Node3D = traffic._vehicles[car.id]
	var yaw := -atan(Run.Road.road_slope(run.road_z + car.z)) - float(car.yaw)
	var impact := Basis.from_euler(Vector3(car.pitch, yaw, car.roll))
	_check(model.basis.orthonormalized().is_equal_approx(impact),
		"Au voisinage du joueur le véhicule conserve sa rotation d’accrochage")


func _test_scene() -> void:
	var temp := OS.get_temp_dir().path_join("bs4-traffic-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	var arcade = load("res://arcade.tscn").instantiate()
	arcade.storage_dir = temp
	root.add_child(arcade)
	arcade.set_physics_process(false)
	arcade.get_node("%Primary").pressed.emit()
	var road = arcade.get_node("Road")
	var run: Run = arcade.run
	_test_placement_camera(run, road._stage)
	run.start(27)
	run.objects.clear()
	run.traffic.clear()
	var car: Dictionary = run._traffic.add_vehicle("car", 1, 1.0, 12.0)
	var bus: Dictionary = run._traffic.add_vehicle("bus", -1, -1.0, 20.0)
	var oncoming := run._traffic.add_vehicle("car", -1, -1.0, 28.0)
	oncoming.variant = car.variant
	car.indicator = -1
	road.render_run(run)
	var model: MeshInstance3D = road._traffic._vehicles[car.id]
	var other: Node3D = road._traffic._vehicles[bus.id]
	var oncoming_model: MeshInstance3D = road._traffic._vehicles[oncoming.id]
	var lit := model.get_surface_override_material(Car.LEFT_INDICATOR)
	var unlit := model.get_surface_override_material(Car.RIGHT_INDICATOR)
	_check(lit != null and unlit != null and lit != unlit and oncoming_model.get_surface_override_material(Car.LEFT_INDICATOR) == unlit,
		"De jour, seul le clignotant gauche de la voiture qui tourne s’allume")
	_check(model.basis.z.dot(other.basis.z) < -0.9, "Les modèles se présentent dans les deux sens")
	var head := model.get_surface_override_material(2) as StandardMaterial3D
	var tail := model.get_surface_override_material(3) as StandardMaterial3D
	var front_beam: SpotLight3D = other.get_node("Headlights")
	_check(is_zero_approx(head.emission_energy_multiplier) and is_zero_approx(tail.emission_energy_multiplier),
		"Les feux du trafic sont éteints en journée")
	_check(not front_beam.visible, "Le faisceau du bus de trafic est éteint le jour")
	run.time = 0.85 * Run.LIGHT_CYCLE_SECONDS - Run.LIGHT_NOON_SECONDS
	car.indicator = 0
	oncoming.indicator = 1
	road.render_run(run)
	_check(model.get_surface_override_material(Car.LEFT_INDICATOR) == unlit and oncoming_model.get_surface_override_material(Car.RIGHT_INDICATOR) == lit,
		"De nuit, chaque voiture conserve son propre clignotement")
	_check(head.emission_energy_multiplier > 0 and tail.emission_energy_multiplier > 0,
		"Les feux avant et arrière s’allument la nuit")
	_check(front_beam.visible and front_beam.light_energy > 0, "Les phares du bus éclairent la chaussée la nuit")
	_test_road_alignment(run, road._traffic, road._stage.camera)
	var breakdown: Run = _interaction_fixture(-1).player
	breakdown._add_object(0.0, 1.0, "broken_car")
	var stopped := breakdown.objects[0]
	road.render_run(breakdown)
	var wreck: MeshInstance3D = road._visible_props[stopped.id]
	breakdown.step(0.15, 0.0, false)
	road.render_run(breakdown)
	_check(road._visible_props[stopped.id] == wreck and wreck.position.y > 0.1
		and wreck.get_surface_override_material(Car.LEFT_INDICATOR) == lit
		and wreck.get_surface_override_material(Car.RIGHT_INDICATOR) == lit,
		"La voiture en panne se soulève et allume ses feux de détresse au choc")
	run.start(27)
	run._traffic.add_vehicle("bus", -1, run.lane_x, 11.0)
	run.speed = Run.ROCKET_SPEED
	run.rocket_remaining = 250.0
	run.combo_hundredths = 270
	arcade._physics_process(0.2)
	_check(run.phase == "driving" and run.health == 2.0, "Le choc avec un bus coûte un seul cœur, même sous fusée")
	_check(arcade.get_node("%Combo/Value").text == "×1,0", "Le HUD remet le combo à zéro après le choc de bus")
	_check(arcade.get_node("%Notice").text.contains("−1 cœur") and arcade.get_node("Audio").motor.playing,
		"Le HUD annonce le cœur perdu et le moteur continue après le choc")
	for i in 12:
		arcade._physics_process(FRAME)
	_check(run.health == 2.0, "Croiser le même bus sur plusieurs images ne reprend aucun cœur")
	run.health = 0.75
	run._traffic.add_vehicle("bus", -1, run.lane_x, 11.0)
	arcade._physics_process(0.2)
	_check(run.phase == "crashing" and run.health == 0 and not run.finished, "Perdre le dernier cœur face à un bus déclenche le vol plané")
	_check(arcade.get_node("%Notice").text.contains("frontal"), "Le HUD annonce le choc frontal")
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_P
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	var paused := run.crash_progress
	arcade._physics_process(0.2)
	_check(run.crash_progress == paused and not arcade.get_node("%EndRun").visible, "La pause fige le vol plané")
	arcade.get_node("%Primary").pressed.emit()
	var high := 0.0
	var final_score := run.score
	Input.action_press("speed_down_p2")
	arcade._physics_process(FRAME)
	Input.action_release("speed_down_p2")
	_check(run.spin_axis == Vector3.RIGHT and arcade.get_node("%Effect").text == "Salto arrière",
		"Après la pause, la commande arrière déclenche et annonce le salto du vol plané")
	for tick in 300:
		arcade._physics_process(FRAME)
		var altitude: float = road._stage.coach.position.y
		if high <= 2.0 and altitude > 2.0:
			road.set_reduced_motion(true)
			road.render_run(run)
			_check(road._stage.coach.position.y < 1.0, "Les animations réduites gardent le bus près du sol")
			road.set_reduced_motion(false)
		high = maxf(high, altitude)
		if run.finished:
			break
	_check(high > 2.0 and run.score == final_score, "Le bus décolle et le score reste figé")
	_check(run.finished and arcade.get_node("%Primary").text == "Rejouer", "Les résultats suivent l’atterrissage")
	arcade.get_node("%Primary").pressed.emit()
	_check(run.health == 3 and is_zero_approx(run.crash_progress), "Rejouer réinitialise l’accident")
	run.start(27)
	run.health = 0.5
	run._traffic.add_vehicle("car", -1, run.lane_x, 1.0)
	arcade._physics_process(FRAME)
	_check(run.phase == "stopping" and run.health == 0, "Le dernier demi-cœur perdu sur une voiture termine la course")
	arcade.free()
	await create_timer(0.35).timeout
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)


func _test_placement_camera(run: Run, stage: Node3D) -> void:
	run.start(27)
	run.speed = 0.0
	run.target_speed = 0.0
	var course_z := Run.Road.z_at_distance(160.0)
	run.road_z = course_z
	stage.render_run(run)
	var camera: Camera3D = stage.camera
	var rear_view := camera.transform
	var rear_centre: Vector3 = stage.coach.global_position + Vector3.UP * 1.5
	var rear_y := camera.unproject_position(rear_centre).y
	var screen_height := camera.get_viewport().get_visible_rect().size.y
	for depth: float in [Run.SOLO_DEPTH_OFFSET * 0.5, Run.SOLO_DEPTH_OFFSET]:
		run.depth_offset = depth
		run.road_z = run._road_z_at_course(course_z)
		stage.render_run(run)
		var centre: Vector3 = stage.coach.global_position + Vector3.UP * 1.5
		var y := camera.unproject_position(centre).y
		_check(camera.is_position_in_frustum(centre) and absf(y - rear_y) < screen_height * 0.02,
			"Le bus solo conserve son cadrage à %.2f m de profondeur" % depth)
	var front_view := camera.transform
	run.depth_offset = 0.0
	stage.render_run(run)
	_check(camera.transform.is_equal_approx(front_view), "Le cadrage solo dépend de la position réelle du bus")
	run.depth_offset = Run.SOLO_DEPTH_OFFSET
	run.phase = "pulling_in"
	stage.render_run(run)
	_check(camera.transform.is_equal_approx(front_view), "Le cadrage solo reste stable à l’engagement de l’arrêt")
	run.phase = "driving"
	run.depth_offset = 0.0
	run.road_z = course_z
	stage.render_run(run)
	_check(camera.transform.is_equal_approx(rear_view), "Reculer le bus solo retrouve le cadrage de la butée arrière")
	run.target_speed = 70.0
	run.step(0.2, 0.0, false)
	stage.render_run(run)
	_check(camera.position.z - run.road_z < rear_view.origin.z - course_z and run.distance > 0.0,
		"La propulsion fait avancer la caméra sur la route")


func _test() -> void:
	_test_generation()
	_test_special_traffic()
	_test_model_sizes()
	_test_traffic_meshes()
	_test_coach_grounding()
	_test_garbage_truck()
	_test_delivery_drops()
	_test_lane_signals(1)
	_test_lane_signals(-1)
	_test_narrow_passage()
	_test_empty_road()
	_test_pattern_traffic()
	_test_pattern_exclusions()
	_test_pattern_braking()
	_test_pattern_coop()
	_test_pattern_catalog()
	_test_interrupted_signal()
	_test_passing()
	_test_road_hazards()
	_test_all_road_hazards()
	_test_all_traffic_contacts()
	_test_breakdowns()
	_test_placement()
	_test_manual_steering()
	_test_guidance()
	_test_dodge()
	_test_cruise_speed()
	_test_shoulder_speed()
	_test_powered_speed()
	var slow := _car_impact(30.0, 1, false, false)
	var fast := _car_impact(130.0, -1, false, false)
	var rocket := _car_impact(300.0, 1, true, false)
	_car_impact(60.0, -1, false, true)
	_check(slow > 0.0 and slow < Run.LANE_WIDTH and fast > Run.LANE_WIDTH and rocket > fast,
		"La projection croît avec la vitesse (%.2f, %.2f et %.2f m)" % [slow, fast, rocket])
	await _test_scene()
	if not failed:
		print("Trafic, clignotants, régulateur, accrochages, protection fusée, phares et fin de course vérifiés.")
	quit(int(failed))
