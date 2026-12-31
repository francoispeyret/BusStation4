extends MultiMeshInstance3D
## Les pneus arrière arrachent des éclats de l'accotement à 30 Hz sur l'horloge de la course.

class Chip:
	var start: float
	var landing: float
	var x: float
	var z: float
	var velocity: Vector3
	var shape: Vector3
	var color: Color

var _paint := ShaderMaterial.new()
var _chips: Array[Chip] = []
var _next_landing := INF
var _time_base := 0.0
var _road_base := 0.0
var _previous_wheels: Array[Vector3] = []
var _last_time := -1.0
var _sequence := -1
var _run_id := 0
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	_paint.shader = preload("res://view/shoulder_spray.gdshader")
	material_override = _paint
	var facet := SurfaceTool.new()
	facet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for triangle: Array in [[Vector2(-1, 0), Vector2(0, 1.28), Vector2(0, -0.72)], [Vector2(0, 1.28), Vector2(0.84, 0.18), Vector2(0, -0.72)]]:
		facet.set_color(Color.WHITE if triangle[0].x < 0 else Color(0.8, 0.8, 0.8))
		for vertex: Vector2 in triangle:
			facet.set_normal(Vector3.BACK)
			facet.add_vertex(Vector3(vertex.x, vertex.y, 0))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = facet.commit()
	# À 400 km/h, la vitesse horizontale reste sous 36 m/s et le vol sous 1,25 s.
	extra_cull_margin = 48.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func render_run(run, ground_color: Callable) -> void:
	var time: float = run.time
	if _run_id != run.get_instance_id() or _sequence != run.sequence or time < _last_time:
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_random.seed = _sequence
		_chips.clear()
		_next_landing = INF
		multimesh.visible_instance_count = 0
		_previous_wheels.clear()
		_last_time = time
		for wheel in run.rear_wheels:
			_previous_wheels.append(Vector3(wheel.x, wheel.contact, wheel.z))
	var previous := _chips.size()
	if time >= _next_landing:
		_retire(time)
	var first_new := _chips.size()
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
					var surface_color: Color = ground_color.call(sample.x - run.road_x(sample.z), sample.z)
					_throw_chips(start, sample, wheel.side, run.world_heading, speed_ms, surface_color)
		for i in run.rear_wheels.size():
			var wheel: Dictionary = run.rear_wheels[i]
			_previous_wheels[i] = Vector3(wheel.x, wheel.contact, wheel.z)
	_last_time = time
	var live := _chips.size()
	if live == 0:
		if previous > 0:
			multimesh.visible_instance_count = 0
		return
	# Les soustractions de grandes distances et durées restent en double précision.
	# Deux secondes de marge gardent positives les dates de départ des vols en cours.
	if first_new == 0 or time - _time_base > 10.0 or absf(run.road_z - _road_base) > 256.0:
		_time_base = time - 2.0
		_road_base = run.road_z
		first_new = 0
	if live > multimesh.instance_count:
		multimesh.instance_count = maxi(live, 32 + 2 * multimesh.instance_count)
		first_new = 0
	for i in range(first_new, live):
		_upload(i)
	if previous != live:
		multimesh.visible_instance_count = live
	position.z = run.road_z - _road_base
	_paint.set_shader_parameter("flight_clock", time - _time_base)

func _retire(time: float) -> void:
	_next_landing = INF
	for i in range(_chips.size() - 1, -1, -1):
		if time < _chips[i].landing:
			_next_landing = minf(_next_landing, _chips[i].landing)
			continue
		# Seul l'éclat qui prend la place du disparu change d'emplacement.
		var last: Chip = _chips.pop_back()
		if i < _chips.size():
			_chips[i] = last
			_upload(i)

func _upload(index: int) -> void:
	var chip := _chips[index]
	# Les colonnes de la matrice conservent leurs 32 bits même en GL Compatibility.
	# Le shader reconstruit le plan de la caméra et la hauteur au-dessus du sol.
	var data := Basis(chip.shape, Vector3(0, chip.velocity.y, chip.velocity.x),
		Vector3(0, 0, chip.start - _time_base))
	var origin := Vector3(chip.x, chip.velocity.z, _road_base - chip.z)
	multimesh.set_instance_transform(index, Transform3D(data, origin))
	multimesh.set_instance_color(index, chip.color)

func _throw_chips(start: float, origin: Vector3, side: float, yaw: float, speed: float, color: Color) -> void:
	var burst := 1 + floori(pow(_random.randf(), 2.0) * 4.0)
	for i in burst:
		var lateral := side * (0.65 + _random.randf() * 3.3)
		var forward := speed * (0.07 + _random.randf() * 0.25)
		var lift := 1.7 + _random.randf() * minf(4.3, speed * 0.22)
		var shade := 0.68 + _random.randf() * 0.57
		var chip := Chip.new()
		chip.start = start
		chip.landing = start + (lift + sqrt(lift * lift + 1.96)) / 9.8
		chip.x = origin.x
		chip.z = origin.z
		chip.velocity = Vector3(lateral * cos(yaw) + forward * sin(yaw), lift,
			lateral * sin(yaw) - forward * cos(yaw))
		chip.shape = Vector3(0.055 + _random.randf() * 0.095, _random.randf() - 0.5,
			_random.randf() * 4.0 - 2.0)
		chip.color = Color(color.r * shade, color.g * shade, color.b * shade)
		_chips.append(chip)
		_next_landing = minf(_next_landing, chip.landing)
