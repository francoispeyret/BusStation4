extends SceneTree

const Run = preload("res://arcade/run.gd")
const Road = Run.Road
const Audio = preload("res://audio/arcade_audio.gd")
const Section = preload("res://view/biomes/road_section.gd")
const Passenger := preload("res://view/passenger.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const FRAME := 1.0 / 60.0

var arcade: Node
var run: Run
var events: Array[String] = []
var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		failed = true


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drive_to(z: float) -> void:
	for tick in 1800:
		if run.road_z >= z or failed:
			break
		run.traffic.clear()
		for object in run.objects:
			var absolute_z: float = run.road_z + object.z
			var offset := absolute_z - Road.stop_z(Road.lap_at_z(absolute_z))
			_check(offset < -120 or offset > 30, "Objet %s dans la desserte à %.1f m" % [object.type, offset])
			object.passed = true
		var dt := clampf((z - run.road_z) / (Run.ROCKET_SPEED / 3.6), 0.001, 0.2)
		arcade._physics_process(dt)
	_check(run.road_z >= z, "Le bus atteint %.1f m" % z)


func _check_platform(lap: int, section: Section) -> void:
	var stop := section.bus_stop
	var deck := stop.get_node_or_null("Platform") as MeshInstance3D
	_check(deck != null, "Le quai est présent au tour %d" % lap)
	if not deck:
		return
	var rows := {}
	var edge_error := 0.0
	var top := -INF
	var side := run.stop_side(lap)
	for vertex: Vector3 in deck.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var point := deck.global_transform * vertex
		var along := run.road_z - point.z
		var offset := side * (point.x - Road.road_x(along)) - Road.STOP_LANE * Road.LANE_WIDTH
		rows[roundi(point.z * 1000)] = true
		# Au fond, c’est le plus extérieur des deux bords (courbe ou tangente) qui porte le toit.
		var outer := minf(offset, side * stop.to_local(point).x)
		edge_error = maxf(edge_error, minf(absf(offset - 1.6), absf(outer - 5.2)))
		top = maxf(top, point.y)
	_check(rows.size() > 2 and edge_error < 0.001, "Les bords du quai suivent le virage au tour %d" % lap)
	var stripe := stop.get_node("CurbStripe") as MeshInstance3D
	for vertex: Vector3 in stripe.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var point := stripe.global_transform * vertex
		var offset := side * (point.x - Road.road_x(run.road_z - point.z)) - Road.STOP_LANE * Road.LANE_WIDTH
		_check(absf(absf(offset - 1.82) - 0.075) < 0.001, "La bande jaune suit la route au tour %d" % lap)
	_check(is_equal_approx(top, stop.CURB_HEIGHT), "Le quai conserve sa hauteur avant la projection")
	var road_paint := section.mesh.surface_get_material(0) as ShaderMaterial
	var course_include := '#include "res://view/biomes/course_paint.gdshaderinc"'
	var projection_include := '#include "res://view/biomes/course_projection.gdshaderinc"'
	var road_uses_projection := road_paint != null and road_paint.shader != null \
		and road_paint.shader.code.contains(course_include) \
		and preload("res://view/biomes/course_paint.gdshaderinc").code.contains(projection_include)
	for part: MeshInstance3D in stop.find_children("*", "MeshInstance3D", true, false):
		var paint := part.material_override as ShaderMaterial
		_check(road_uses_projection and paint != null and paint.shader != null
			and (paint.shader.code.contains(course_include) or paint.shader.code.contains(projection_include))
			and paint.get_shader_parameter("curvature") == road_paint.get_shader_parameter("curvature"),
			"Le quai, l'abri et les voyageurs se courbent comme la route")


func _check_passenger(rider: Passenger, side: int) -> void:
	var rig := rider.skeleton
	var knee := rig.find_bone("KneeR")
	_check(rider.body.skin != null and rider.body.get_node(rider.body.skeleton) == rig
		and knee >= 0, "Le corps est relié au squelette de marche")
	if knee < 0:
		return
	rider.pose(run.time, side, 0.0, true)
	var rest := rig.get_bone_pose_rotation(knee)
	var flexion := 0.0
	for i in 16:
		var distance := 0.1 * (i + 1)
		rider.pose(run.time, side, distance, false)
		var bounds := SkeletonCheck.bounds(rider.body, rig, Transform3D.IDENTITY)
		_check(absf(bounds.position.y) < 0.02 and bounds.end.y < 2.5, "Pieds au sol et tête sous l’abri")
		var walking := rig.get_bone_pose_rotation(knee)
		flexion = maxf(flexion, rest.angle_to(walking))
		rider.pose(run.time, side, distance, true)
		_check(rest.is_equal_approx(rig.get_bone_pose_rotation(knee)), "Pas de flexion en animations réduites")
		rider.pose(run.time, side, distance, false)
		_check(walking.is_equal_approx(rig.get_bone_pose_rotation(knee)), "Même pose à distance égale")
	_check(flexion > 0.3, "Le genou se plie pendant le retour du pied")
	rider.pose(run.time, side, 0.0, false)


func _supported(deck: MeshInstance3D, point: Vector3) -> bool:
	var local := deck.to_local(point)
	var faces := deck.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(local + Vector3.UP * 0.02, local - Vector3.UP * 0.02,
				faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _check_shelters() -> void:
	var sample := Run.new()
	var camera := Camera3D.new()
	root.add_child(camera)
	var meshes := {}
	# Deux virages prononcés, à gauche au tour 26 et à droite au tour 12.
	sample.start(21)
	for biome: String in Run.BIOMES:
		for side in [-1, 1]:
			var lap := 26 if side < 0 else 12
			var stop_z := Road.stop_z(lap)
			var route := []
			route.resize(lap)
			route.fill(biome)
			sample.set_route(route)
			var stop := Section.BusStop.new()
			stop.build(sample, lap, int(stop_z))
			root.add_child(stop)
			var shelter := stop.get_node("Shelter") as MeshInstance3D
			var lamps := shelter.get_node("Fixtures") as MeshInstance3D
			var material := lamps.material_override as ShaderMaterial
			_check(shelter.mesh.resource_name == biome, "Choix de l’abri pour " + biome)
			_check(is_equal_approx(shelter.basis.z.x, -float(side)), "Façade vers la route pour " + biome)
			var tangent := Vector3(Road.road_slope(stop_z), 0.0, -1.0).normalized()
			_check(is_equal_approx(absf(shelter.global_basis.x.dot(tangent)), 1.0), "Abri parallèle à la route pour " + biome)
			var bounds := shelter.transform * shelter.mesh.get_aabb()
			var deck := stop.get_node("Platform") as MeshInstance3D
			for x in [bounds.position.x, bounds.end.x]:
				for z in [bounds.position.z, bounds.end.z]:
					_check(_supported(deck, stop.to_global(Vector3(x, stop.CURB_HEIGHT, z))),
						"L’abri de %s repose entièrement sur le quai au tour %d" % [biome, lap])
			if biome == "bridge":
				var span := Section.BusStop.platform_span(stop_z, side)
				var extent := deck.mesh.get_aabb()
				_check(absf(span.x - stop_z + extent.end.z) < 0.005
					and absf(span.y - stop_z + extent.position.z) < 0.005, "Garde-corps dégagés aux deux extrémités")
			_check(absf(bounds.position.y - stop.CURB_HEIGHT) < 0.01
				and bounds.position.z > -stop.PLATFORM_HALF_LENGTH and bounds.end.z < 0.5
				and maxf(absf(bounds.position.x), absf(bounds.end.x)) < 5.2
				and minf(absf(bounds.position.x), absf(bounds.end.x)) > 2.65, "Emprise de l’abri pour " + biome)
			_check(shelter.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] != null,
				"Pigments préparés pour " + biome)
			_check(lamps.mesh.get_aabb().end.y > 1.8 and material.get_shader_parameter("luminous")
				and not material.get_shader_parameter("always_lit"), "Éclairage commandé par le ciel pour " + biome)
			for light in [0.0, 1.0]:
				stop.animate(sample, {"camera": camera, "night": light, "reduced_motion": false})
				_check(stop._lamp.visible == (light > 0) and stop._lamp.light_energy >= light,
					"Éclairage du quai pour " + biome)
			if side < 0:
				_check(not meshes.has(shelter.mesh), "Chaque biome a son abri")
				meshes[shelter.mesh] = true
			else:
				_check(meshes.has(shelter.mesh), "Maillage commun aux deux côtés de la route")
			stop.free()
	camera.free()


func _check_profiles() -> void:
	var seen := {}
	for lap in range(1, 65):
		var group := run.passengers.waiting(run.course_seed, lap, run.stop_passengers(lap))
		for profile in group:
			seen[profile] = true
	_check(seen.size() == Wildlife.WALKERS.size(), "Tous les piétons se présentent au fil des arrêts")
	var sizes := {}
	for profile in Run.Passengers.Profile.size():
		var rider := Passenger.new(profile)
		root.add_child(rider)
		var name := String(Run.Passengers.Profile.find_key(profile)).to_lower()
		if profile == Run.Passengers.Profile.CITY:
			name = "walker2"
		var walker := Passenger.WALKER_PROFILES.find(profile)
		var street := Wildlife.instantiate("walker%d" % walker)
		var body := Wildlife.body_of(street)
		_check(street.scene_file_path.get_file() == name + ".glb" and rider.body.mesh == body.mesh
			and rider.body.material_override == body.material_override
			and rider.body.material_override.get_shader_parameter("albedo_texture") != null,
			"Même personnage et même texture sur le trottoir et au quai pour " + name)
		street.free()
		_check_passenger(rider, 1)
		sizes[rider.body.mesh] = rider.body.mesh.get_aabb().size.y
		rider.free()
	_check(sizes.size() == Run.Passengers.Profile.size() and sizes.values().min() < 1.45
		and sizes.values().max() > 1.80, "Des silhouettes distinctes de plusieurs âges")


func _check_doors() -> void:
	for model: Dictionary in preload("res://view/arcade_meshes.res").get_meta("fleet"):
		var stop := Section.BusStop.new()
		stop._side = 1
		stop._make_door(model)
		var z := stop._threshold.z
		_check(is_finite(z) and absf(z) < model.length * 0.5,
			"La porte est sur la caisse de %s" % model.id)
		for wheel: Dictionary in model.wheels:
			_check(absf(z + wheel.z) > wheel.radius + 0.40,
				"La porte de %s dégage les passages de roue" % model.id)
		stop.free()


func _serve(lap: int, key: Key) -> void:
	var previous := run.passengers.aboard.duplicate()
	var z := Road.stop_z(lap)
	_drive_to(z - (20.05 if lap == 1 else 70.0))
	if failed:
		return
	var section: Section = arcade.get_node("Road")._chunks[floori(z / Section.CHUNK)]
	var platform = section.bus_stop
	var count := run.stop_passengers(lap)
	_check(platform != null and platform.passengers.size() == count, "Les %d voyageurs attendent au tour %d" % [count, lap])
	if failed:
		return
	_check_platform(lap, section)
	var side := run.stop_side(lap)
	var models := {}
	var waiting: Array[int] = []
	for passenger: Passenger in platform.passengers:
		_check(passenger.body.is_visible_in_tree(), "Voyageur visible à l’approche")
		models[passenger.body.mesh] = true
		waiting.append(passenger.profile)
		_check(passenger.profile not in previous, "Un voyageur déjà à bord ne peut pas attendre au quai")
	_check(models.size() == count, "Chaque voyageur de la file a un modèle distinct")
	var prompt: String = arcade.get_node("%Effect").text
	_check(prompt.contains("gauche" if side == -1 else "droite"), "Le HUD annonce le côté de l’arrêt")
	_check(prompt.contains("S, ↓ ou B"), "Le HUD indique les commandes de desserte")
	run.health = 0.25
	if lap == 1:
		run.lane_x = -2.0 * side
		run.heading = 0.0
		run.world_heading = atan(Road.road_slope(run.road_z))
		run.speed = Run.ROCKET_SPEED
		run.rocket_remaining = 100.0
	var opposite_key := KEY_LEFT if side == 1 else KEY_RIGHT
	var approach_combo := run.combo_hundredths
	var approach_target := run.target_speed
	_key(opposite_key, true)
	_key(key, true)
	if key == KEY_S:
		_key(key, false)
	arcade._physics_process(FRAME)
	_check(run.phase == "pulling_in", "%s demande l’arrêt au tour %d" % [OS.get_keycode_string(key), lap])
	_check(run.target_speed == approach_target, "La demande d’arrêt conserve la consigne")
	_check(run.health == 0.25, "Le bus attend d’être à quai pour récupérer sa vie")
	var top_speed := run.speed
	for tick in 900:
		if run.phase != "pulling_in":
			break
		arcade._physics_process(FRAME)
		top_speed = maxf(top_speed, run.speed)
	_check(top_speed <= Run.ROCKET_SPEED + 0.001, "Vitesse excessive pendant le rabattement : %.1f km/h" % top_speed)
	_check(run.phase == "boarding" and is_zero_approx(run.speed) and is_equal_approx(run.road_z, z)
		and is_equal_approx(run.lane_x, side * Road.STOP_LANE), "Le bus se gare du bon côté malgré la direction opposée")
	var service := run.passengers
	var exits := service.leaving.size()
	_check(service.entering == waiting and service.aboard == previous, "Le quai correspond à la liste prévue")
	_check(exits >= mini(1, previous.size()) and service.leaving == previous.slice(0, exits)
		and platform.alighting.size() == exits, "Seuls les voyageurs des arrêts desservis descendent")
	for i in exits:
		_check(platform.alighting[i].profile == previous[i], "Le voyageur retrouve sa silhouette en sortant")
	var sound: Audio = arcade.get_node("Audio")
	_check(run.health == 3.0 and arcade.get_node("%Notice").text.contains("Pleine santé"),
		"L’arrivée au quai restaure les trois cœurs et l’annonce au joueur")
	_check(run.combo_hundredths == approach_combo, "La manœuvre automatique jusqu’au quai préserve le combo")
	_check(sound.cue.stream == Audio.AIR_BRAKE, "Frein pneumatique à l’immobilisation")
	var bonus_before := run.score - floori(run.distance)
	var combo_before := run.combo_hundredths
	arcade._physics_process(0.18)
	arcade._physics_process(0.18)
	var paused_at := run.boarding_progress
	var first: Passenger = platform.alighting[0] if exits else platform.passengers[0]
	var first_position := first.position
	_check(first.is_visible_in_tree() and platform._door.visible, "La porte est ouverte pour le premier voyageur")
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(0.2)
	_check(run.boarding_progress == paused_at and first_position == first.position,
		"La pause suspend les voyageurs dans les deux sens")
	arcade.get_node("%Primary").pressed.emit()
	var visible_counts := {}
	for tick in 600:
		var visible_count := 0
		for passenger: Passenger in platform.passengers:
			if passenger.body.is_visible_in_tree():
				visible_count += 1
		visible_counts[visible_count] = true
		var expected := previous.slice(floori(service.alighted))
		expected.append_array(waiting.slice(0, count - visible_count))
		_check(service.aboard == expected, "Le nombre de voyageurs à bord évolue avec chaque passage")
		if service.alighted < exits:
			_check(visible_count == count and arcade.get_node("%Effect").text.begins_with("Descente"),
				"On laisse descendre les voyageurs avant d’embarquer")
			for i in exits:
				_check(platform.alighting[i].is_visible_in_tree() == (service.alighted > i),
					"Les voyageurs sortent un par un")
		elif run.phase == "boarding":
			_check(arcade.get_node("%Effect").text.begins_with("Embarquement"), "Le HUD annonce la montée")
		if run.phase != "boarding":
			break
		_check(is_zero_approx(run.speed) and is_equal_approx(run.road_z, z), "Bus immobile pendant la montée")
		arcade._physics_process(FRAME)
	for i in range(count + 1):
		_check(visible_counts.has(i), "Embarquement un à un, %d voyageurs encore à quai" % i)
	_check(run.phase == "pulling_out" and sound.cue.stream == Audio.HORN, "Klaxon au redémarrage")
	_check(not platform._door.visible, "La porte se referme avant la sortie du quai")
	for passenger: Passenger in platform.alighting:
		var point := passenger.position
		_check(passenger.is_visible_in_tree() and is_equal_approx(point.y, platform.CURB_HEIGHT)
			and point.x * side > 1.6 and point.x * side < 5.2 and point.z > 1.0
			and point.z < platform.PLATFORM_HALF_LENGTH, "Les arrivants restent sur le quai au départ du bus")
	_check(arcade.get_node("%Notice").text.begins_with("%d voyageur" % service.aboard.size()),
		"Le HUD indique le total réellement à bord")
	var reward := 3 * combo_before
	_check(run.combo_hundredths == combo_before and run.score - floori(run.distance) == bonus_before + reward
		and run.served_stop_lap == lap, "La desserte rapporte 300 points de base et préserve le combo")
	_check(arcade.get_node("%Notice").text.ends_with("+%d pts" % reward), "Le HUD annonce la récompense")
	for tick in 600:
		if run.phase != "pulling_out":
			break
		arcade._physics_process(FRAME)
	_check(run.phase == "driving" and run.speed > 0 and run.road_z > z, "Retour à la conduite")
	_check(run.cinematic_protection > 49.0 and arcade.get_node("%Effect").text == "Protection · 50 m",
		"Le HUD indique la protection à la sortie du quai")
	_key(key, false)
	arcade._physics_process(FRAME)
	_check(signf(run.steer) == -side, "La direction répond après le départ")
	_key(opposite_key, false)


func _test() -> void:
	var temp := OS.get_temp_dir().path_join("bs4-stops-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	arcade = load("res://arcade.tscn").instantiate()
	arcade.run = Run.new(true, false)
	arcade.storage_dir = temp
	root.add_child(arcade)
	arcade.set_physics_process(false)
	arcade.get_node("%Primary").pressed.emit()
	run = arcade.run
	# Le premier quai est à gauche avec trois voyageurs, le troisième à droite avec un.
	run.start(16)
	_check_shelters()
	_check_profiles()
	_check_doors()
	run.event_happened.connect(func(kind: String, _points: int):
		if kind.begins_with("stop_"):
			events.append(kind))
	var sides := {}
	var counts := {}
	for lap in range(1, 33):
		sides[run.stop_side(lap)] = true
		counts[run.stop_passengers(lap)] = true
	_check(sides.size() == 2 and sides.has(-1) and sides.has(1), "Arrêts sur les deux côtés")
	_check(counts.size() == 3 and counts.has(1) and counts.has(2) and counts.has(3), "Groupes de un à trois voyageurs")
	_serve(1, KEY_S)
	if not failed:
		var aboard := run.passengers.aboard.duplicate()
		var skipped := Road.stop_z(2)
		run.health = 1.75
		_drive_to(skipped - 155)
		_key(KEY_B, true)
		_drive_to(skipped - Run.STOP_REQUEST_FAR - 1.0)
		_key(KEY_S, true)
		_drive_to(skipped - Run.STOP_REQUEST_FAR + 1.0)
		_key(KEY_S, false)
		_check(run.phase == "driving", "Maintenir le ralentissement depuis l’extérieur de la zone ne demande pas l’arrêt")
		_drive_to(skipped + 3)
		_key(KEY_B, false)
		arcade._physics_process(FRAME)
		_key(KEY_B, true)
		arcade._physics_process(FRAME)
		_key(KEY_B, false)
		_check(run.phase == "driving" and run.served_stop_lap == 1, "Frein maintenu trop tôt ou pressé après l’arrêt")
		_check(run.health == 1.75, "Passer devant l’arrêt sans s’y garer ne restaure aucun cœur")
		_check(run.passengers.aboard == aboard, "Un arrêt ignoré conserve tous les voyageurs")
		_serve(3, KEY_DOWN)
	if not failed:
		_serve(4, KEY_B)
	_check(events == ["stop_arrived", "stop_departed", "stop_arrived", "stop_departed", "stop_arrived", "stop_departed"],
		"Une arrivée et un départ par desserte, aucun événement à l’arrêt ignoré")
	arcade.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	if not failed:
		print("Arrêts de bus vérifiés avec S, ↓ et B, de la demande au retour de la direction.")
	quit(int(failed))
