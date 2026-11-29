extends Node3D
## Les explosions et les morceaux détachés restent à leur position sur la route.

const Alien := preload("res://arcade/bosses/alien.gd")
const Saucer := preload("res://view/alien_saucer.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Road := preload("res://arcade/road.gd")
const SMOKE := preload("res://view/engine_smoke.gdshader")
const FIRE_COLORS := [Color("#ff7028"), Color("#ffb143"), Color("#fff19d")]
const FLAMES_PER_BURST := 5
const SPARKS_PER_BURST := 6
const PUFFS_PER_BURST := 4

var _pieces: Array[MeshInstance3D] = []
var _fire: MultiMesh
var _smoke: MultiMesh
var _flash := OmniLight3D.new()


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radial_segments = 9
	ball.rings = 4
	var flames := StandardMaterial3D.new()
	flames.vertex_color_use_as_albedo = true
	flames.vertex_color_is_srgb = true
	flames.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fire = _make_particles("FireAndSparks", ball, flames, FLAMES_PER_BURST + SPARKS_PER_BURST)
	var smoke := ShaderMaterial.new()
	smoke.shader = SMOKE
	smoke.set_shader_parameter("size_scale", 1.8)
	_smoke = _make_particles("Smoke", QuadMesh.new(), smoke, PUFFS_PER_BURST, true)
	_flash.name = "FlameLight"
	_flash.light_color = Color("#ffb350")
	_flash.light_energy = 0.0
	_flash.omni_range = 12.0
	_flash.omni_attenuation = 0.75
	add_child(_flash)
	hide()


func render_breakup(run, camera: Camera3D, mounted_poses: Array[Transform3D],
		elapsed: float, reduced_motion: bool) -> void:
	show()
	var fire_count := 0
	var smoke_count := 0
	_flash.light_energy = 0.0
	for i in mounted_poses.size():
		var pose := mounted_poses[i]
		var age := maxf(0.0, elapsed - float(Alien.BREAKUP_TIMES[i]))
		var pivot := Saucer.breakup_center(i)
		var center := pose * pivot
		_place_debris(run, camera, i, pose, pivot, center, age, reduced_motion)
		fire_count = _place_fire(i, center, age, fire_count, reduced_motion)
		smoke_count = _place_smoke(i, center, age, smoke_count)
	for i in range(mounted_poses.size(), _pieces.size()):
		_pieces[i].hide()
	_fire.visible_instance_count = fire_count
	_smoke.visible_instance_count = smoke_count


func _place_debris(run, camera: Camera3D, index: int, pose: Transform3D, pivot: Vector3,
		center: Vector3, age: float, reduced_motion: bool) -> void:
	if index == _pieces.size():
		var section := MeshInstance3D.new()
		section.name = "Debris%d" % index
		section.mesh = Saucer.breakup_mesh(index)
		section.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(section)
		_pieces.append(section)
	var direction := pose.basis * Vector3(pivot.x, 0.0, pivot.z).normalized()
	var travel := 1.0 - exp(-2.2 * age)
	var motion := 0.58 if reduced_motion else 1.0
	var point := center + (direction * 4.2 + Vector3(-3.0, 0.0, -3.6)) * travel * motion
	point.y += age * (4.4 - 10.8 * age)
	var absolute_z: float = run.road_z - point.z
	var ground := Terrain.ground_bend(point, camera) + Terrain.height_at(point.x - Road.road_x(absolute_z), absolute_z, run)
	point.y = maxf(ground + 0.46, point.y)
	var turn := Basis.from_euler(motion * travel * Vector3(1.1, 1.6 * cos(index * 2.4), -1.4))
	var shrink := lerpf(1.0, 0.27, smoothstep(0.10, 1.02, age))
	var piece_basis := (turn * pose.basis).scaled(Vector3.ONE * shrink)
	_pieces[index].transform = Transform3D(piece_basis, point - piece_basis * pivot)
	_pieces[index].show()


func _place_fire(burst: int, center: Vector3, age: float, count: int, reduced_motion: bool) -> int:
	var duration := 0.46 if reduced_motion else 0.36
	var phase := age / duration
	if phase < 1.0:
		var bloom := smoothstep(0.0, 0.22, phase) * (1.0 - smoothstep(0.28, 1.0, phase))
		for i in FLAMES_PER_BURST:
			var angle := i * TAU / FLAMES_PER_BURST + burst * 0.71
			var direction := Vector3(cos(angle), 0.6 * sin(angle * 1.3), sin(angle))
			var radius := maxf(0.01, (1.1 + _seed(i + burst * 5) * 1.0) * bloom)
			var point := center + direction * (0.32 + 1.75 * phase) + Vector3.UP * phase * 0.75
			_fire.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3.ONE * radius), point))
			_fire.set_instance_color(count, FIRE_COLORS[(burst + i) % FIRE_COLORS.size()])
			count += 1
		var energy := bloom * (1.1 if reduced_motion else 5.4)
		if energy > _flash.light_energy:
			_flash.position = center
			_flash.light_energy = energy
	if not reduced_motion and age < 0.48:
		for i in SPARKS_PER_BURST:
			var angle := i * TAU / SPARKS_PER_BURST + burst * 0.37
			var direction := Vector3(cos(angle), 0.28 + _seed(i * 7 + burst), sin(angle)).normalized()
			var point := center + direction * (0.85 + 12.0 * age) - Vector3.UP * (6.2 * age * age)
			var stretch := Vector3(0.16, 0.16, 1.08) * (1.0 - age / 0.48)
			_fire.set_instance_transform(count, Transform3D(Basis.looking_at(direction) * Basis.from_scale(stretch), point))
			_fire.set_instance_color(count, FIRE_COLORS[2])
			count += 1
	return count


func _place_smoke(burst: int, center: Vector3, age: float, count: int) -> int:
	for i in PUFFS_PER_BURST:
		var puff_age := age - 0.08 * i
		if puff_age < 0.0 or puff_age >= 1.42:
			continue
		var seed_value := _seed(burst * 6 + i)
		var drift := puff_age * (0.58 + 0.8 * seed_value)
		var point := center + Vector3(-drift, (0.7 + seed_value) * puff_age + 0.21 * i, 0.58 * drift * cos(i * 1.7))
		_smoke.set_instance_transform(count, Transform3D(Basis.IDENTITY, point))
		_smoke.set_instance_custom_data(count, Color(puff_age / 1.42, seed_value, 0.12, smoothstep(0.0, 0.15, puff_age)))
		count += 1
	return count


func _make_particles(label: String, mesh: Mesh, paint: Material, per_burst: int, custom := false) -> MultiMesh:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = not custom
	instances.use_custom_data = custom
	instances.mesh = mesh
	instances.instance_count = Alien.BREAKUP_TIMES.size() * per_burst
	instances.visible_instance_count = 0
	instances.custom_aabb = AABB(Vector3(-85.0, -15.0, -65.0), Vector3(135.0, 65.0, 105.0))
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = instances
	batch.material_override = paint
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return instances


static func _seed(salt: int) -> float:
	return fposmod(float(salt + 1) * 0.6180339887499, 1.0)
