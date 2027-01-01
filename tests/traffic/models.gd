extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const Traffic := preload("res://arcade/traffic.gd")
const Car := preload("res://view/traffic_car.gd")
const TrafficModels := preload("res://view/traffic_models.gd")
const TrafficView := preload("res://view/traffic_view.gd")
const Stage := preload("res://view/coach_stage.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const TuningCar := preload("res://view/jackie_car.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const FRAME := 1.0 / 60.0


func check_models() -> void:
	_test_model_sizes()
	_test_traffic_meshes()
	_test_coach_grounding()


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
			_tree.root.add_child(model)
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
	_tree.root.add_child(stage)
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
		run.start(27)
		for frame in 18:
			run.step(FRAME, 1.0, false)
		stage.render_run(run)
		var lift := run.suspension.inside_lift()
		_check(lift > 0.05 and stage.coach.rotation.z > 0.15, "Prise d’appui en virage de " + id)
		for wheel in stage.wheels:
			var expected := lift if wheel.position.x > 0.0 else 0.0
			_check(absf(_wheel_clearance(wheel, stage.camera) - expected) < 0.001,
				"Seuls les pneus intérieurs se soulèvent sur " + id)
		stage.reduced_motion = true
		stage.render_run(run)
		_check(is_zero_approx(stage.coach.rotation.z) and run.suspension.inside_lift() == lift,
			"Les animations réduites conservent la physique de " + id)
		stage.reduced_motion = false
		run.start(27)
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
	run.spawns.add_object(-0.2, 1.0, "duck")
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
		run.jumps.take_off()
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
	run.motion.update_wheel_contact()
	stage.render_run(run)
	var grid := Stage.TerrainGrid.new(run, 0)
	for wheel in stage.wheels:
		var center := wheel.global_position
		var level := grid.height(center.x, run.road_z - center.z)
		_check(absf(_wheel_clearance(wheel, stage.camera) - level) < 0.001,
			"Les roues suivent leur côté de la bordure malgré les vibrations")
	traffic.free()
	stage.free()
