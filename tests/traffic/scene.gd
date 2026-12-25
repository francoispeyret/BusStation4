extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const Car := preload("res://view/traffic_car.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const FRAME := 1.0 / 60.0
const Contacts := preload("contacts.gd")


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


func check_scene() -> void:
	var temp := OS.get_temp_dir().path_join("bs4-traffic-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	var arcade = load("res://arcade.tscn").instantiate()
	arcade.storage_dir = temp
	_tree.root.add_child(arcade)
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
	var breakdown: Run = Contacts.interaction_fixture(-1).player
	breakdown.spawns.add_object(0.0, 1.0, "broken_car")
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
	_check(arcade.get_node("%Combo").accessibility_name == "COMBO ×1,00", "Le HUD remet le combo à zéro après le choc de bus")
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
	await preload("../support/audio_cleanup.gd").drain(_tree)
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
