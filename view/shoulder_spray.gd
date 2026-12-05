extends MultiMeshInstance3D
## Les pneus arrière arrachent des éclats de l'accotement à 30 Hz sur l'horloge de la course.

var _chips: Array[Dictionary] = []
var _previous_wheels: Array[Vector3] = []
var _last_time := -1.0
var _sequence := -1
var _run_id := 0
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var facet := SurfaceTool.new()
	facet.begin(Mesh.PRIMITIVE_TRIANGLES)
	facet.set_material(paint)
	for triangle: Array in [[Vector2(-1, 0), Vector2(0, 1.28), Vector2(0, -0.72)], [Vector2(0, 1.28), Vector2(0.84, 0.18), Vector2(0, -0.72)]]:
		facet.set_color(Color.WHITE if triangle[0].x < 0 else Color(0.8, 0.8, 0.8))
		for vertex: Vector2 in triangle:
			facet.set_normal(Vector3.BACK)
			facet.add_vertex(Vector3(vertex.x, vertex.y, 0))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = facet.commit()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func render_run(run, ground_color: Callable) -> void:
	var time: float = run.time
	if _run_id != run.get_instance_id() or _sequence != run.sequence or time < _last_time:
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_random.seed = _sequence
		_chips.clear()
		_previous_wheels.clear()
		_last_time = time
		for wheel in run.rear_wheels:
			_previous_wheels.append(Vector3(wheel.x, wheel.contact, wheel.z))
	if _last_time < time:
		var last_tick := floori(time * 30)
		for tick in range(maxi(last_tick - 5, floori(_last_time * 30) + 1), last_tick + 1):
			var start := tick / 30.0
			var fraction := (start - _last_time) / (time - _last_time)
			for i in run.rear_wheels.size():
				var wheel: Dictionary = run.rear_wheels[i]
				var sample := _previous_wheels[i].lerp(Vector3(wheel.x, wheel.contact, wheel.z), fraction)
				var speed_ms: float = run.speed / 3.6
				if run.jump_height <= 0.0 and sample.y > 0.0 and _random.randf() < minf(1, speed_ms / 22.0) * sample.y:
					var surface_color: Color = ground_color.call(sample.x - run.road_center_at(sample.z), sample.z)
					_throw_chips(start, sample, wheel.side, run.world_heading, speed_ms, surface_color)
		for i in run.rear_wheels.size():
			var wheel: Dictionary = run.rear_wheels[i]
			_previous_wheels[i] = Vector3(wheel.x, wheel.contact, wheel.z)
	_last_time = time
	var live := 0
	for chip in _chips:
		if time < chip.start + chip.life:
			_chips[live] = chip
			live += 1
	_chips.resize(live)
	if live > multimesh.instance_count:
		multimesh.instance_count = maxi(live, 32 + 2 * multimesh.instance_count)
	multimesh.visible_instance_count = live
	if live == 0:
		return
	var camera := get_viewport().get_camera_3d()
	var facing := camera.global_transform.basis.x if camera else Vector3.RIGHT
	for i in live:
		var chip: Dictionary = _chips[i]
		var age: float = time - chip.start
		var pos := Vector3(chip.x + chip.vx * age, 0.10 + chip.lift * age - 4.9 * age * age, run.road_z - chip.z - chip.vz * age)
		var scale_factor: float = chip.size * minf(1.0, 3.0 * (1.0 - age / chip.life))
		var tilt: float = chip.lean + chip.spin * age
		var basis := Basis(facing, Vector3.UP + facing * tilt, facing.cross(Vector3.UP))
		multimesh.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * scale_factor), pos))
		multimesh.set_instance_color(i, chip.color)

func _throw_chips(start: float, origin: Vector3, side: float, yaw: float, speed: float, color: Color) -> void:
	var burst := 1 + floori(pow(_random.randf(), 2.0) * 4.0)
	for i in burst:
		var lateral := side * (0.65 + _random.randf() * 3.3)
		var forward := speed * (0.07 + _random.randf() * 0.25)
		var lift := 1.7 + _random.randf() * minf(4.3, speed * 0.22)
		var shade := 0.68 + _random.randf() * 0.57
		_chips.append({
			"start": start, "life": (lift + sqrt(lift * lift + 1.96)) / 9.8,
			"x": origin.x, "z": origin.z, "vx": lateral * cos(yaw) + forward * sin(yaw),
			"vz": forward * cos(yaw) - lateral * sin(yaw), "lift": lift,
			"size": 0.055 + _random.randf() * 0.095, "lean": _random.randf() - 0.5,
			"spin": _random.randf() * 4.0 - 2.0,
			"color": Color(color.r * shade, color.g * shade, color.b * shade)
		})
