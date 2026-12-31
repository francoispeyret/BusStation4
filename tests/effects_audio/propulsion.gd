extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const Effects := preload("res://view/arcade_effects.gd")
const RoadView := preload("res://view/road_view.gd")
const Stage := preload("res://view/coach_stage.gd")
const MODEL := {"width": 2.37, "length": 5.23, "height": 3.37,
	"headlamp": [0.82, 1.06, 2.645], "taillamp": [0.93, 0.87, -2.665]}


func check_trails() -> void:
	_test_rocket_trail()
	_test_rainbow_trail()
	_test_dragon()


func check_boost_sparks(fx: Effects, coach: Node3D, color: Callable) -> void:
	var run := Run.new()
	run.start(27)
	var frame := 1.0 / 60.0
	var paint := fx._sparks.material_override as ShaderMaterial
	run.objects.clear()
	run.objects.append({"id": -1, "type": "boost", "z": 0.0, "lane": run.lane_x, "passed": false})
	run.step(frame, 0, false)
	fx.render_run(run, coach, MODEL, color)
	_check(run.boost > 0.0 and fx._sparks.visible, "L'éclair déclenche les étincelles dès la collecte")
	var clock: float = paint.get_shader_parameter("spark_clock")
	var paused_births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	await _tree.process_frame
	fx.render_run(run, coach, MODEL, color)
	_check(fx._sparks.visible and is_equal_approx(paint.get_shader_parameter("spark_clock"), clock)
		and paint.get_shader_parameter("spark_birth") == paused_births,
		"Les jets restent figés quand la course est en pause")
	var continuous := true
	for tick in ceili(run.boost / frame) + 1:
		run.objects.clear()
		run.step(frame, 0, false)
		fx.render_run(run, coach, MODEL, color)
		if run.boost <= 0.0:
			break
		continuous = continuous and fx._sparks.visible and is_equal_approx(paint.get_shader_parameter("spark_clock"), run.time)
	_check(continuous, "Les étincelles s'animent à chaque image jusqu'à la fin du boost")
	_check(run.boost == 0.0 and fx._sparks.visible, "Les dernières étincelles poursuivent leur vol après le boost")
	var last_births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	for tick in 60:
		run.objects.clear()
		run.step(frame, 0, false)
		fx.render_run(run, coach, MODEL, color)
		if tick == 5:
			_check(paint.get_shader_parameter("spark_birth") == last_births, "Aucune nouvelle étincelle après la fin du boost")
	_check(not fx._sparks.visible, "Le sillage se dissipe après la fin de l’émission")


func _spark_pose_on_road(sparks: MultiMeshInstance3D, slot: int, road_z: float) -> Transform3D:
	var pose := sparks.global_transform * sparks.multimesh.get_instance_transform(slot)
	pose.origin.z -= road_z
	return pose


func _test_rocket_trail() -> void:
	var road := RoadView.new()
	_tree.root.add_child(road)
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	run.objects.append({"id": -1, "type": "rocket", "z": 0.0, "lane": run.lane_x, "passed": false})
	var frame := 1.0 / 60.0
	run.step(frame, 0.0, false)
	_check(run.release_spell(), "Lancement de la fusée")
	road.render_run(run)
	var sparks := road._effects._sparks
	_check(run.rocket_remaining > 0.0 and run.boost == 0.0 and sparks.visible,
		"La fusée seule émet des étincelles dès le lancement")
	if not sparks.visible:
		road.free()
		return
	var paint := sparks.material_override as ShaderMaterial
	var births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	var slot := births.find(Array(births).max())
	var launch := _spark_pose_on_road(sparks, slot, run.road_z)
	var speed := run.speed
	var first_heading := run.world_heading
	for tick in 12:
		run.objects.clear()
		run.step(frame, 1.0, false)
		road.render_run(run)
	_check(run.speed > speed and absf(run.world_heading - first_heading) > 0.03,
		"Le bus accélère et change de cap pendant le vol des étincelles")
	var turned_births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	_check(turned_births[slot] == births[slot] and Array(turned_births).max() > births[slot],
		"Les émissions du virage coexistent avec celles du début de la fusée")
	_check(sparks.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, Vector3.BACK * run.road_z)),
		"Le sillage défile avec la route indépendamment du déport et du braquage")
	# Le moteur de rendu headless renvoie l’identité pour chaque instance du MultiMesh.
	if DisplayServer.get_name() != "headless":
		_check(_spark_pose_on_road(sparks, slot, run.road_z).is_equal_approx(launch),
			"L’étincelle déjà émise conserve sa position de départ et sa direction sur la route")
		var new_slot := turned_births.find(Array(turned_births).max())
		var new_launch := _spark_pose_on_road(sparks, new_slot, run.road_z)
		var tail: Array = road._stage.model.taillamp
		var rear := road._stage.coach.to_global(Vector3(0, tail[1] * 0.52, -tail[2]))
		var new_position := new_launch.origin + Vector3.BACK * run.road_z
		_check(new_position.distance_to(rear) < float(tail[0]) + 1.0
			and new_launch.origin.distance_to(launch.origin) > 1.0 and not new_launch.basis.is_equal_approx(launch.basis),
			"Les étincelles suivantes partent de la nouvelle position et du nouveau cap du bus")
	var other := Run.new()
	other.start(83)
	road.render_run(other)
	_check(not sparks.visible, "Une autre course hérite d’une route dégagée des étincelles du premier bus")
	road.free()


func _test_rainbow_trail() -> void:
	var run := Run.new(false, false)
	var stage := Stage.new()
	stage.partner_view = true
	_tree.root.add_child(stage)
	for id: String in ["neon", "licorne"]:
		run.start(27)
		stage.set_coach(id)
		var trail := stage._rainbow
		for speed: float in [15.0, 70.0, 300.0]:
			for tick in 32:
				run.speed = speed
				run.road_z += speed / 3.6 / 60.0
				run.time += 1.0 / 60.0
				run.lane_x = 0.6 * sin(3.0 * run.time)
				stage.render_run(run)
			_check(trail.visible, "Traînée de " + id)
			var arrays := trail.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var previous := stage.coach.transform * Vector3(0, 0.59, -stage.model.taillamp[2])
			var length := 0.0
			for i in range(0, points.size(), 2):
				var centre := (points[i] + points[i + 1]) * 0.5
				length += previous.distance_to(centre)
				_check(absf(uv[i].y - length / 5.0) < 0.001, "Le fondu suit le trajet du pare-chocs.")
				previous = centre
			_check(absf(length - 5.0) < 0.001 and uv[-1].y == 1.0,
				"Le ruban de %s s’éteint à cinq mètres à %d km/h." % [id, speed])
			stage.render_run(run)
			_check(trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == points, "Traînée stable en pause.")
		run.start(32)
		stage.render_run(run)
		_check(trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 4,
			"Un nouveau départ efface le tracé précédent.")
		run.speed = 0.0
		stage.render_run(run)
		_check(not trail.visible, "Pas de traînée à l’arrêt.")
		run.speed = 70.0
		stage.reduced_motion = true
		stage.render_run(run)
		_check(not trail.visible, "Les animations réduites coupent la traînée.")
		stage.reduced_motion = false
		stage.set_coach(id, true)
		stage.render_run(run, true)
		_check(not trail.visible, "La silhouette verrouillée reste noire.")
	stage.set_coach("alpin")
	stage.render_run(run)
	_check(not stage._rainbow.visible, "L’Alpin n’hérite pas du ruban.")
	stage.free()


func _test_dragon() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.set_coach("dragon")
	_tree.root.add_child(stage)
	var run := Run.new(false, false)
	run.start(27)
	var joints := stage._joints
	var active := Vector3i.ZERO
	var alone := {}
	var mirrored := true
	var moving_time := 0.0
	const SAMPLES := 5040
	for tick in SAMPLES:
		run.time = 0.1 * tick
		stage.render_run(run)
		mirrored = mirrored and is_equal_approx(joints.leftWing.rotation.z, -joints.rightWing.rotation.z)
		var moving := Vector3i(int(not joints.leftWing.rotation.is_zero_approx()),
			int(not joints.head.rotation.is_zero_approx()), int(not joints.tail.rotation.is_zero_approx()))
		active += moving
		if moving.length_squared() == 1:
			alone[moving] = true
			moving_time = run.time
	_check(mirrored and alone.size() == 3, "Les ailes battent en miroir et chaque geste peut se produire seul.")
	for i in 3:
		_check(absf(float(active[i]) / SAMPLES - 0.10) < 0.005, "Chaque geste dure environ 10 % du temps.")
	run.time = moving_time
	stage.render_run(run)
	stage.reduced_motion = true
	stage.render_run(run)
	for joint: Node3D in joints.values():
		_check(joint.rotation.is_zero_approx(), "Les articulations du Dragon reviennent au repos.")
	stage.free()


func check_engine_smoke(fx: Effects, coach: Node3D, color: Callable) -> void:
	var run := Run.new()
	var frame := 1.0 / 60.0
	var smoke := fx._smoke
	run.start(27)
	run.step(frame, 0.0, true)
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "driving" and not smoke.visible, "Freiner en conduite ordinaire garde le moteur sans fumée")
	run.step(frame, 0.0, false)
	run.road_z = Run.Road.stop_z(1) - 45.0
	run.step(frame, 0.0, true)
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "pulling_in" and not smoke.visible, "Le ralentissement à un arrêt voyageurs garde le moteur sans fumée")

	run.start(27)
	run.health = 0.25
	run.objects.append({"id": -1, "type": "barrier", "lane": 0.0, "z": 1.0, "passed": false})
	run.step(frame, 0.0, false)
	coach.position.x = 2.0
	coach.rotation.y = 0.5
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "stopping" and run.speed > 0.0 and not run.finished
		and smoke.visible and smoke.multimesh.visible_instance_count > 0,
		"La première bouffée apparaît dès le freinage final du bus encore en mouvement")
	var count := smoke.multimesh.visible_instance_count
	if DisplayServer.get_name() != "headless" and count > 0:
		var first := coach.to_local(smoke.to_global(smoke.multimesh.get_instance_transform(0).origin))
		_check(absf(first.z + MODEL.headlamp[2]) < 0.8 and absf(first.x) <= MODEL.width * 0.5
			and first.y > 0.0 and first.y < MODEL.height,
			"La première bouffée part de l’avant de la carrosserie, bus déporté et braqué")
	fx.render_run(run, coach, MODEL, color)
	_check(smoke.multimesh.visible_instance_count == count, "Une course en pause conserve ses bouffées")
	for tick in ceili(Run.OUTRO_SECONDS * 5.0) + 1:
		run.step(0.2, 0.0, false)
		fx.render_run(run, coach, MODEL, color)
	_check(run.finished and is_zero_approx(run.speed) and smoke.visible and smoke.multimesh.visible_instance_count > 0,
		"Le moteur fume encore sur la dernière image de l’arrêt")

	run.start(27)
	fx.render_run(run, coach, MODEL, color)
	_check(not smoke.visible, "Rejouer efface la fumée du moteur")
	run.health = 1.0
	run._traffic.add_vehicle("bus", -1, run.lane_x, 1.0)
	run.step(frame, 0.0, false)
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "crashing" and smoke.visible and smoke.multimesh.visible_instance_count > 0,
		"Le choc frontal fatal déclenche aussi la fumée du moteur")
	coach.transform = Transform3D.IDENTITY


func check_exhaust(stage: Stage) -> void:
	var run := Run.new()
	var smoke := stage._exhaust
	for id in ["bloc", "mue"]:
		run.start(27)
		stage.set_coach(id)
		stage.render_run(run)
		var pipes: Array = stage.model.get("exhausts", [])
		_check(smoke.visible and pipes.size() == 2 and smoke._puffs.size() == 2,
			"Deux pots fument en conduite normale sur " + id)
		for frame in 14:
			run.step(1.0 / 60.0, 1.0, false)
			stage.render_run(run)
		var mount: Node3D = stage.trailer_body if stage.trailer_body else stage.coach
		if stage.trailer_body:
			_check(absf(stage._hinge.rotation.y) > 0.01, "La Mue prend le virage avant la mesure des pots")
		for i in mini(pipes.size(), smoke._previous_origins.size()):
			var outlet: Array = pipes[i].outlet
			var direction: Array = pipes[i].direction
			var lip := Vector3(outlet[0], outlet[1], -outlet[2])
			var jet := Vector3(direction[0], direction[1], -direction[2])
			var origin: Vector3 = smoke._previous_origins[i] + Vector3.BACK * run.road_z
			_check(mount.to_local(origin).is_equal_approx(lip + jet * 0.055),
				"La fumée suit la bouche du pot en virage sur " + id)
		var count := smoke.multimesh.visible_instance_count
		_check(count >= 4, "Les deux pots continuent à émettre en roulant")
		var paint := smoke.material_override as ShaderMaterial
		var clock: Vector2 = paint.get_shader_parameter(&"puff_clock")
		_check(is_equal_approx(clock.x, run.time) and is_equal_approx(clock.y, 1.05),
			"La fumée suit le temps écoulé depuis la première bouffée")
		stage.render_run(run)
		_check(smoke.multimesh.visible_instance_count == count and paint.get_shader_parameter(&"puff_clock") == clock,
			"L'échappement se fige en pause")
		run.time = 0.1
		stage.render_run(run)
		var rewind: Vector2 = paint.get_shader_parameter(&"puff_clock")
		_check(is_zero_approx(rewind.x) and smoke.multimesh.visible_instance_count == 2,
			"Un retour en arrière remet les deux pots à l’origine du temps local")
	run.start(27)
	stage.render_run(run, true)
	_check(smoke.multimesh.visible_instance_count == 2, "Le départ efface la traînée de l'ancienne course")
	_check(smoke.is_visible_in_tree(), "L'échappement est visible au garage")
	stage.reduced_motion = true
	stage.set_coach("alpin")
	stage.render_run(run, true)
	_check(not smoke.visible and smoke.multimesh.visible_instance_count == 0,
		"Un autre bus n'hérite pas de la traînée des pots")
