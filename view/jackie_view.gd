extends "res://view/boss_actor.gd"

const Jackie := preload("res://arcade/bosses/jackie.gd")
const TuningCar := preload("res://view/jackie_car.gd")
const DiscoDrop := preload("res://view/jackie_disco_drop.gd")
const SMOKE_SHADER := preload("res://view/engine_smoke.gdshader")
const BossFX := preload("res://view/boss_fx.gd")
const FIRE := [Color("#fff0af"), Color("#ffa841"), Color("#ee5b20"), Color("#72243e")]

var _fx: BossFX
var _cars: Dictionary[int, TuningCar] = {}
var _drops: Dictionary[int, DiscoDrop] = {}
var _smoke: MultiMesh
var _sparks: MultiMesh
var _smoke_count := 0
var _spark_count := 0


func _init(fx: BossFX) -> void:
	_fx = fx


func _ready() -> void:
	name = "GangJackyTuning"
	var gas := ShaderMaterial.new()
	gas.shader = SMOKE_SHADER
	gas.set_shader_parameter("tint", Color("#95f743"))
	gas.set_shader_parameter("exhaust", true)
	gas.set_shader_parameter("size_scale", 1.53)
	_smoke = _batch("Fumée verte", QuadMesh.new(), gas, 360, true)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.vertex_color_use_as_albedo = true
	_sparks = _batch("Étincelles et signaux d’attaque", BoxMesh.new(), light, 320, false)


func render_boss(run, boss: Jackie, camera: Camera3D, reduced_motion: bool) -> void:
	_smoke_count = 0
	_spark_count = 0
	var entering := boss.entrance_progress < 1.0
	for car in boss.cars:
		var model: TuningCar = _cars.get(car.id)
		if model == null:
			model = TuningCar.new(car.index)
			model.name = "VoitureTuning%d" % car.id
			_cars[car.id] = model
			add_child(model)
		var z: float = run.boss_relative_z(car.z)
		var crash: float = car.crash_progress
		var leaving: bool = car.fleeing
		var height := _flight_height(crash, reduced_motion) if crash >= 0.0 else 0.0
		var pose := road_pose(run.road_z, car.lane, z, height, camera)
		var yaw: float = car.yaw
		var pitch := 0.0
		var roll := 0.0
		if entering:
			roll = -0.12 * sin(yaw)
			pose.origin.y += absf(sin(yaw)) * 0.18
		if crash >= 0.0:
			pitch = 1.35 * crash
			roll = car.crash_direction * 5.0 * crash
		if reduced_motion:
			pitch *= 0.31
			roll *= 0.24
			if crash >= 0.0:
				yaw *= 0.36
		pose.basis *= Basis.from_euler(Vector3(pitch, yaw, roll))
		model.transform = pose
		model.visible = crash < Jackie.EXPLODE_PROGRESS and boss.exit_progress < 1.0 \
			and boss.entrance_progress > 0.045
		if model.visible:
			var charge := 0.0
			if not car.attack.is_empty():
				charge = 0.35 + 0.65 * (1.0 - clampf(boss.attack_warning / Jackie.WARNING_SECONDS, 0.0, 1.0))
			var steer := -0.26 * sin(yaw) if entering else clampf(yaw * 0.45, -0.23, 0.23)
			model.animate(run.time, run.distance + z, car.controlled, reduced_motion, lamp_level,
				steer, charge, car.controlled_player, crash < 0.0)
		if crash >= 0.0:
			_render_crash(run, car, camera, crash, reduced_motion)
		elif entering:
			_render_entry(pose, car.id, z, model.rear_anchor.z, boss.entrance_progress, reduced_motion)
		elif boss.exit_progress < 1.0:
			_render_exhaust(run, pose, model.outlets, car.id, leaving, boss.exit_progress, reduced_motion)
			if car.controlled_player >= 0:
				_render_link(run, car.controlled_player, pose * model.rear_anchor, camera, reduced_motion)
			elif not car.attack.is_empty():
				_render_warning(run, car.lane, z, boss.attack_warning, camera, reduced_motion)
	_render_drops(run, camera, reduced_motion)
	_smoke.visible_instance_count = _smoke_count
	_sparks.visible_instance_count = _spark_count


func _render_entry(pose: Transform3D, car_id: int, z: float, rear: float, progress: float,
		reduced_motion: bool) -> void:
	var cloud := (1.0 - smoothstep(0.18, 0.45, progress)) if car_id < Jackie.ROW_SIZE else 0.0
	var drift := smoothstep(0.59, 0.66, progress) * (1.0 - smoothstep(0.86, 0.99, progress))
	if cloud <= 0.0 and drift <= 0.0:
		return
	var samples := 5 if reduced_motion else 9
	for i in samples:
		var seed := _seed(car_id * 11 + i * 7)
		var age := fposmod(seed + progress * 2.5, 1.0)
		var angle := TAU * _seed(car_id * 23 + i * 13)
		var spread := 1.9 + 4.1 * age
		var haze := Vector3(cos(angle) * spread, 0.70 + 3.9 * age, sin(angle) * spread)
		if cloud > 0.0:
			# Le sommet du nuage dépasse la crête avant l'arrivée des voitures.
			haze.x *= 1.66
			haze.y += pow(maxf(0.0, z - 106.0), 2.0) * Biomes.GROUND_CURVATURE + 3.1 * age
			_puff(pose.origin + haze, age, seed, 1.23, cloud * 0.96)
		if drift > 0.0:
			var side := 1.0 if i % 2 == 0 else -1.0
			var track := pose * Vector3(side * (1.22 + 1.20 * age), 0.27 + 1.42 * age, rear * 0.68 + 5.5 * age)
			_puff(track, age, seed, 0.51, drift * 0.71)


func _render_exhaust(run, pose: Transform3D, pipes: PackedVector3Array, car_id: int, fleeing: bool,
		exit_progress: float, reduced_motion: bool) -> void:
	var interval := 0.056 if fleeing and not reduced_motion else 0.15
	var lifetime := 1.30 if fleeing else 0.51
	var count := ceili(lifetime / interval)
	for i in pipes.size():
		var cycle: float = run.time + 0.042 * i
		var latest := floori(cycle / interval)
		var outlet := pose * pipes[i]
		for sample in count:
			var tick := latest - sample
			var age := cycle - tick * interval
			if age >= lifetime or (not fleeing and fposmod(tick * interval + car_id * 0.71, 2.8) > 0.55):
				continue
			var seed := _seed(tick * 3 + car_id * 17 + i)
			var size := (0.25 + 0.91 * smoothstep(0.10, 0.71, age)) if fleeing else 0.08
			var velocity := (19.0 + 30.0 * exit_progress) if fleeing else 5.8
			var wake := pose.basis.z * age * (velocity + 2.3 * seed)
			wake += pose.basis.x * (seed - 0.50) * age * (8.0 if fleeing else 1.0)
			wake += Vector3.UP * age * (1.25 + 2.5 * seed + (2.1 * age if fleeing else 0.0))
			_puff(outlet + wake, age / lifetime, seed, size, 1.0 if fleeing else 0.31)


func _render_crash(run, car: Dictionary, camera: Camera3D, progress: float, reduced_motion: bool) -> void:
	var burst := inverse_lerp(Jackie.EXPLODE_PROGRESS, 1.0, progress)
	if burst < 0.0 or burst >= 1.0:
		return
	var lane: float = car.crash_lane + car.crash_direction * 1.7 * Jackie.EXPLODE_PROGRESS
	var z: float = car.crash_z - run.road_z + 14.0 * Jackie.EXPLODE_PROGRESS
	var pose := road_pose(run.road_z, lane, z, _flight_height(Jackie.EXPLODE_PROGRESS, reduced_motion) + 0.6, camera)
	_fx.impact_light(pose.origin, burst)
	var flash := 0.0 if reduced_motion else 1.0 - smoothstep(0.08, 0.50, burst)
	if flash > 0.0:
		_spark(pose.origin, Vector3(2.6, 1.18, 1.1) * flash, FIRE[1], pose.basis)
		_spark(pose.origin + Vector3.UP * 0.25, Vector3(1.37, 1.45, 1.0) * flash, FIRE[0],
			pose.basis * Basis(Vector3.BACK, 0.44))
	for i in (12 if reduced_motion else 24):
		var seed := _seed(i * 19 + car.id * 31)
		var angle := i * 2.399963
		var radial := Vector3(cos(angle), 0.3 + 0.9 * seed, sin(angle))
		var puff := pose.origin + radial * (0.28 + burst * (1.3 + 2.0 * seed))
		_puff(puff, burst, seed, 0.84, 0.28 + 0.61 * smoothstep(0.05, 0.45, burst))
		if not reduced_motion or i < 6:
			var spark := pose.origin + radial * (0.15 + burst * (2.2 + 5.6 * seed))
			spark.y -= burst * burst * 1.6
			var size := (0.16 + 0.43 * seed) * (1.0 - burst)
			var turn := Basis.from_euler(Vector3(seed + 8.0 * burst, angle, 4.0 * burst))
			_spark(spark, Vector3(size, size, size * 1.8), FIRE[i % FIRE.size()], turn)


func _render_warning(run, lane: float, z: float, countdown: float,
		camera: Camera3D, reduced_motion: bool) -> void:
	var pose := road_pose(run.road_z, lane, z - Jackie.DROP_BEHIND, 0.075, camera)
	var approach := 1.0 - countdown / Jackie.WARNING_SECONDS
	_fx.warning(pose, approach)
	var spread := 0.88 if reduced_motion else 1.16 - 0.31 * approach
	var tint_index := 0
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var tint: Color = DiscoDrop.RAY_COLORS[tint_index]
			_spark(pose * Vector3(side * spread, 0.0, end * 0.65), Vector3(0.13, 0.027, 0.40), tint, pose.basis)
			_spark(pose * Vector3(side * (spread - 0.22), 0.0, end * 0.82),
				Vector3(0.45, 0.027, 0.12), tint, pose.basis)
			tint_index += 1


func _render_link(run, player_index: int, to: Vector3, camera: Camera3D, reduced_motion: bool) -> void:
	var target = run if run.player_index == player_index else run.teammate()
	if target == null:
		return
	var from := road_pose(run.road_z, target.lane_x, target.road_z - run.road_z + 2.7,
		1.35 + target.jump_height, camera).origin
	var tint: Color = TuningCar.LINK_COLORS[player_index % TuningCar.LINK_COLORS.size()]
	_fx.link(from, to, tint)
	var phase: float = 0.0 if reduced_motion else -5.0 * run.time
	for i in (9 if reduced_motion else 21):
		var u := float(i + 1) / (10.0 if reduced_motion else 22.0)
		var arc := sin(PI * u)
		var point := from.lerp(to, u) + Vector3.UP * arc * (0.32 + 0.15 * sin(20.0 * u + phase))
		var size := 0.082 + (0.0 if reduced_motion else 0.06 * (0.5 + 0.5 * cos(29.0 * u + phase)))
		_spark(point, Vector3(size, size, size * 2.7), tint)
	_spark(to, Vector3(0.20, 0.20, 0.24), tint)


func _render_drops(run, camera: Camera3D, reduced_motion: bool) -> void:
	var seen := {}
	var now: float = run.time
	for object: Dictionary in run.objects:
		var reveal_age := now - float(object.get("jackie_revealed_at", INF))
		var has_ball: bool = object.type == Jackie.DISCO_BALL and not object.get("collected", false)
		var revealing := reveal_age >= 0.0 and reveal_age < DiscoDrop.REVEAL_SECONDS
		if not has_ball and not revealing:
			continue
		var id: int = object.id
		var drop: DiscoDrop = _drops.get(id)
		if drop == null:
			drop = DiscoDrop.new()
			_drops[id] = drop
			add_child(drop)
		var age := maxf(0.0, now - float(object.get("jackie_dropped_at", now)))
		drop.transform = road_pose(run.road_z, object.lane, object.z, 0.0, camera)
		drop.animate(age, reveal_age, object.type == Jackie.HOTDOG, reduced_motion)
		_fx.disco(drop.transform * drop.center(), reveal_age, DiscoDrop.REVEAL_SECONDS, object.type == Jackie.HOTDOG)
		seen[id] = true
	for id in _drops.keys():
		if not seen.has(id):
			_drops[id].hide()
			_drops[id].queue_free()
			_drops.erase(id)


func _puff(point: Vector3, age: float, seed: float, volume: float, opacity: float) -> void:
	if _smoke_count >= _smoke.instance_count:
		return
	_smoke.set_instance_transform(_smoke_count, Transform3D(Basis.IDENTITY, point))
	_smoke.set_instance_custom_data(_smoke_count, Color(age, seed, volume, opacity))
	_smoke_count += 1


func _spark(point: Vector3, size: Vector3, tint: Color, turn := Basis.IDENTITY) -> void:
	if _spark_count >= _sparks.instance_count:
		return
	_sparks.set_instance_transform(_spark_count, Transform3D(turn.scaled_local(size), point))
	_sparks.set_instance_color(_spark_count, tint)
	_spark_count += 1


func _batch(label: String, geometry: Mesh, paint: Material, capacity: int, custom: bool) -> MultiMesh:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = custom
	instances.use_colors = not custom
	instances.mesh = geometry
	instances.instance_count = capacity
	instances.visible_instance_count = 0
	instances.custom_aabb = AABB(Vector3(-150, -110, -450), Vector3(300, 180, 465))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = instances
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return instances


static func _flight_height(progress: float, reduced_motion: bool) -> float:
	return (2.4 if reduced_motion else 4.9) * sin(PI * 0.77 * progress)


static func _seed(value: int) -> float:
	return fposmod(0.6180339887499 * (value + 1), 1.0)
