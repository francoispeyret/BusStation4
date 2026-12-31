extends "giants.gd"

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Section := preload("res://view/biomes/road_section.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const RoadView := preload("res://view/road_view.gd")
const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const Whale := preload("res://view/giants/whale.gd")
const RabbitHill := preload("res://view/giants/rabbit_hill.gd")


func check_giant_camera() -> void:
	_check_caldera()
	for marker: int in GIANT_NODES:
		_check_giant_approach(marker, false)
		_check_giant_approach(marker, true)
		_check_giant_coop(marker)


func _check_volcano_frame(road: RoadView, fading := false) -> Vector2:
	var volcano := road._volcano
	var camera := road._stage.camera
	var summit := volcano.global_position + Vector3.UP * volcano.CRATER
	var screen := camera.unproject_position(summit) / camera.get_viewport().get_visible_rect().size
	_check(volcano.visible and screen.y > 0.03 and screen.y < 0.60,
		"Le cratère reste sous le bord supérieur de la vue")
	var mirror: Vector4 = road._road_paint.get_shader_parameter("caldera_crater")
	_check(Vector3(mirror.x, mirror.y, mirror.z).is_equal_approx(summit)
		and (mirror.w > 0.0 and mirror.w < 1.0 if fading else is_equal_approx(mirror.w, 1.0)),
		"Le reflet du lac suit la position réelle du cratère")
	return screen


func _check_caldera() -> void:
	var road := RoadView.new()
	_tree.root.add_child(road)
	var run := Run.new()
	run.start(27)
	run.set_route(["beach", "caldera", "beach"])
	var pose := road._volcano.transform
	_check(-pose.origin.z > RoadView.CHUNKS_AHEAD.max() * Section.CHUNK
		and -pose.origin.z < road._stage.camera.far,
		"Le volcan est à l’horizon, au-delà des tronçons de route")
	for metres: float in [850.0, 920.0, 1000.0, 1110.0, 1425.0, 1570.0, 1760.0, 1860.0, 1990.0]:
		run.road_z = Road.z_at_distance(metres)
		run.world_heading = atan(Road.road_slope(run.road_z))
		road.render_run(run)
		var screen := _check_volcano_frame(road, metres < 1000.0 or metres > 1800.0)
		_check(road._volcano.transform == pose, "Le massif reste fixe en virage et pendant les fondus")
		_check(screen.x > 0.0 and screen.x < 1.0 and screen.y < 0.10, "Le cratère domine le lac")
		road.render_run(run)
		_check(road._volcano.transform == pose, "La pause conserve la pose du volcan")
	run.road_z = Road.z_for_lap(3) + 50.0
	road.render_run(run)
	_check(not road._volcano.visible and road._road_paint.get_shader_parameter("caldera_crater") == Vector4.ZERO,
		"Le volcan et son reflet disparaissent ensemble à la sortie du lac")
	run.set_route(["caldera", "caldera", "beach"])
	run.road_z = Road.z_at_distance(999.0)
	road.render_run(run)
	_check_volcano_frame(road)
	run.road_z = Road.z_at_distance(1001.0)
	road.render_run(run)
	_check_volcano_frame(road)
	_check(road._volcano.transform == pose, "Le même volcan traverse deux tours consécutifs de Caldeira")
	run.start_giant_debug("salamander", 27)
	run.road_z = Run.Giants.center_z(run.road_lap())
	road.render_run(run)
	var panorama := _check_volcano_frame(road)
	_check(panorama.x < 0.33 and road._volcano.transform == pose, "Le volcan reste fixe à gauche de la Salamandre")
	road._stage.reduced_motion = true
	road.render_run(run)
	_check(road._volcano.transform == pose and panorama.distance_to(_check_volcano_frame(road)) > 0.1,
		"À position égale du bus, seul le cadrage change avec le panoramique")
	road.free()


func _check_giant_approach(marker: int, wide: bool) -> void:
	var id: String = Run.Giants.for_level(marker).id
	var stage := RoadView.Stage.new()
	_tree.root.add_child(stage)
	var whale := Whale.new() if id == "whale" else null
	var rabbit := RabbitHill.Model.new() if id == "rabbit" else null
	var coop: CoopRun = CoopRun.new() if wide else null
	var run := coop.camera_run() if wide else Run.new()
	for speed: float in [70.0, Run.BOOST_SPEED, Run.ROCKET_SPEED]:
		# Le raccourci des crédits et le tour réel empruntent des courbes différentes.
		if wide:
			coop.start(41)
			stage.companion = coop.players[1]
			if whale:
				# Avec les deux bus en butée avant, la caméra arrive au plus près de la plongée.
				run.depth_offset = Run.MAX_DEPTH_OFFSET
				stage.companion.depth_offset = run.depth_offset
			run.road_z = Road.z_at_distance(Run.Giants.center_metres(marker) - 225.0 + run.depth_offset)
		else:
			run.start_giant_debug(id, 41)
		if whale:
			whale.configure(Run.Giants.center_z(run.road_lap()))
		run.speed = speed
		var start := Road.metres_at_z(run.road_z)
		var previous := 0.0
		var maximum := 0.0
		var dt := 1.0 / 30.0
		for i in ceili(540.0 / (speed / 3.6 * dt)):
			var travel := i * dt * speed / 3.6
			run.road_z = Road.z_at_distance(start + travel)
			if wide:
				stage.companion.road_z = run.road_z
			run.boost = 1.0 if speed == Run.BOOST_SPEED else 0.0
			run.time = i * dt
			run.rocket_remaining = maxf(0.0, 400.0 - travel) if speed == Run.ROCKET_SPEED else 0.0
			stage.render_run(run)
			var amount := absf(stage.camera.giant_shot)
			if id in ["moth", "butterfly"] and amount > 0.0:
				var camera := stage.camera.position
				var axis := Road.road_x(run.road_z - camera.z)
				_check(absf(camera.x - axis) < run.drivable_half_width + 3.0, "La caméra reste entre les façades ou les falaises de " + id)
			if whale:
				# Émergence, point haut du rostre, entrée dans l’eau et immersion de la queue.
				for distance: float in [120.0, 150.0, 210.0, 253.0]:
					if absf(travel - distance) <= speed / 3.6 * dt * 0.5:
						_check_whale_frame(stage, run, whale)
			if rabbit and minf(absf(travel - 165.0), absf(travel - 225.0)) <= speed / 3.6 * dt * 0.5:
				_check_rabbit_frame(stage, run, rabbit)
			_check(absf(amount - previous) <= stage.camera.GIANT_SHOT_RATE * dt + 1e-7, "Vitesse de transition plafonnée")
			maximum = maxf(maximum, amount)
			previous = amount
			if i % 30 == 0:
				var pose := stage.camera.transform
				stage.render_run(run)
				_check(stage.camera.transform == pose, "En pause, le même instant conserve le cadrage")
			if absf(travel - 225.0) < 1.5:
				_check(stage.camera.position.z > 26.0 and signf(stage.camera.giant_shot) == Run.Giants.find(id).side,
					"La caméra recule et se tourne vers %s même en fusée" % id)
				_check(stage.camera.is_position_in_frustum(stage.coach.global_position + Vector3.UP),
					"Le bus reste cadré devant %s" % id)
		_check(is_zero_approx(previous) and maximum > 0.5, "Panorama puis retour complet à la conduite")
		_check(maximum < 0.95 if speed == Run.ROCKET_SPEED else is_equal_approx(maximum, 1.0),
			"La fusée ne force pas la fin de la transition")
	run.road_z = run._road_z_at_course(Run.Giants.center_z(run.road_lap()))
	if wide:
		stage.companion.road_z = run.road_z
	run.time += 5.0
	stage.render_run(run)
	_check(is_equal_approx(absf(stage.camera.giant_shot), 1.0), "Panorama complet à la hauteur du géant")
	stage.reduced_motion = true
	run.time += 5.0
	stage.render_run(run)
	_check(is_zero_approx(stage.camera.giant_shot), "Les animations réduites conservent la caméra de conduite")
	if whale:
		whale.free()
	if rabbit:
		rabbit.free()
	stage.free()


func _check_rabbit_frame(stage, run: Run, rabbit: RabbitHill.Model) -> void:
	var center := Run.Giants.center_z(run.road_lap())
	var x := Road.road_x(center) + RabbitHill.DISTANCE + run.road_half_width - Road.ROAD_HALF_WIDTH
	var origin := Vector3(x, RabbitHill.BASE, run.road_z - center)
	rabbit.sample(run.time, false)
	var skin := rabbit._rig.get_node("Body") as MeshInstance3D
	var pose := Transform3D(Basis(Vector3.UP, RabbitHill.YAW), origin)
	var points := SkeletonCheck.vertices_at_pose(skin, rabbit._rig, pose)
	var framed := true
	for point in points:
		point.y += Section.Terrain.ground_bend(point, stage.camera)
		if not stage.camera.is_position_in_frustum(point):
			framed = false
			break
	_check(framed and stage.camera.is_position_in_frustum(stage.coach.global_position + Vector3.UP),
		"Les oreilles, les pieds et le bus sont cadrés à %d km/h" % run.speed)


func _check_whale_frame(stage, run: Run, whale: Whale) -> void:
	var center := Run.Giants.center_z(run.road_lap())
	whale.sample(Road.metres_at_z(center) - Road.metres_at_z(run.course_z()), false)
	var offset := Vector3(Road.road_x(center), 0.0, run.road_z - center)
	var skin := whale._rig.get_node("Body") as MeshInstance3D
	var points := SkeletonCheck.vertices_at_pose(skin, whale._rig, whale._body.transform)
	var framed := true
	var emerged := false
	for p in points:
		if p.y < Whale.WATER_Y:
			continue
		emerged = true
		var point := offset + p
		point.y += Section.Terrain.ground_bend(point, stage.camera)
		if not stage.camera.is_position_in_frustum(point):
			framed = false
			break
	_check(emerged and framed, "La partie émergée de la Baleine reste dans le cadre à %d km/h" % run.speed)
	if whale._water._rings.visible_instance_count > 0:
		var impact := offset + whale._water.position
		impact.y += Section.Terrain.ground_bend(impact, stage.camera)
		_check(stage.camera.is_position_in_frustum(impact), "Le centre des remous reste visible à %d km/h" % run.speed)


func _check_giant_coop(marker: int) -> void:
	var coop := CoopRun.new()
	coop.start(14)
	var road := RoadView.new()
	_tree.root.add_child(road)
	road.set_partner(coop.players[1], "lagon")
	for player in coop.players:
		player.lane_x = -2.0 if player.player_index == 0 else 2.0
		player.depth_offset = Run.MAX_DEPTH_OFFSET * player.player_index
		player.road_z = player._road_z_at_course(Run.Giants.center_z(marker))
		player.world_heading = atan(Road.road_slope(player.road_z))
	var driver := coop.camera_run()
	var car := driver._traffic.add_vehicle("car", -1, -1.0, 25.0)
	road.render_run(driver)
	if Run.Giants.for_level(marker).id == "salamander":
		_check_volcano_frame(road)
	_check(is_equal_approx(road._stage.camera.giant_shot, Run.Giants.for_level(marker).side),
		"Les deux pilotes profitent du panorama au tour %d" % marker)
	var vehicle: Node3D = road._traffic._vehicles.get(car.id)
	_check(vehicle != null and road._stage.camera.is_position_in_frustum(vehicle.global_position + Vector3.UP),
		"La circulation reste visible pendant le panorama du tour %d" % marker)
	var chunk := floori(Run.Giants.center_z(marker) / Section.CHUNK)
	var section: Section = road._chunks[chunk]
	var giant := section.population.find_child(GIANT_NODES[marker], true, false) as Node3D
	_check(giant != null and road._stage.camera.is_position_in_frustum(giant.global_position + Vector3.UP * 10.0),
		"Le géant du tour %d est visible depuis les deux bus" % marker)
	for view in [road._stage, road._partner_stage]:
		_check(road._stage.camera.is_position_in_frustum(view.coach.global_position + Vector3.UP),
			"Le panorama cadre les deux pilotes en butée")
	road.free()
