extends Node3D
## Décor articulé du crash, calé sur la progression de la simulation.

const SMOKE_SHADER := preload("res://view/engine_smoke.gdshader")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const COURSE_PAINT := preload("res://view/biomes/course_paint.tres")
const STOREYS := 7
const STOREY_HEIGHT := 2.75
const WIDTH := 10.2
const DEPTH := 12.4
const PULSES := [0.0, 0.36, 0.81, 1.34]
const BURSTS := [
	Vector4(0.0, 2.5, 2.8, 0.0), Vector4(0.9, 6.1, -2.0, 0.36),
	Vector4(0.0, 7.9, 4.6, 0.81), Vector4(1.4, 4.0, -5.0, 1.34),
	Vector4(1.6, 4.6, 0.5, 0.19), Vector4(0.1, 8.9, 2.5, 0.99),
	Vector4(2.4, 3.0, 5.2, 1.53), Vector4(0.8, 2.4, -0.6, 1.77),
]
const FIRE_COLORS := [Color("#ff7a29"), Color("#ffa62c"), Color("#fff297")]
const RUBBLE_COLORS := [Color("#8c796b"), Color("#c6b6a3"), Color("#4b697b"), Color("#51434a")]

var _floors: Array[MeshInstance3D] = []
var _fire: MultiMesh
var _sparks: MultiMesh
var _rubble: MultiMesh
var _smoke: MultiMesh
var _projection_camera: Camera3D
var _projection_transform: Transform3D
static var _block_vertices: PackedVector3Array
static var _block_normals: PackedVector3Array
static var _block_indices: PackedInt32Array
static var _storeys: Array[ArrayMesh] = []
static var _intact: ArrayMesh
static var _lit_paint: ShaderMaterial


static func intact_mesh() -> Mesh:
	if not _intact:
		_intact = ArrayMesh.new()
		_intact.resource_name = "cityCrashTower"
		for surface in 2:
			var combined := SurfaceTool.new()
			combined.begin(Mesh.PRIMITIVE_TRIANGLES)
			combined.set_material(_floor(0).surface_get_material(surface))
			for i in STOREYS:
				combined.append_from(_floor(i), surface, Transform3D(Basis.IDENTITY, Vector3.UP * i * STOREY_HEIGHT))
			combined.commit(_intact)
	return _intact


static func _floor(index: int) -> ArrayMesh:
	if _storeys.is_empty():
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		var arrays := box.surface_get_arrays(0)
		_block_vertices = arrays[Mesh.ARRAY_VERTEX]
		_block_normals = arrays[Mesh.ARRAY_NORMAL]
		_block_indices = arrays[Mesh.ARRAY_INDEX]
		_lit_paint = COURSE_PAINT.duplicate()
		_lit_paint.set_shader_parameter("luminous", true)
		_storeys.assign([_make_floor(0), _make_floor(1), _make_floor(STOREYS - 1)])
	return _storeys[0 if index == 0 else (2 if index == STOREYS - 1 else 1)]


func _ready() -> void:
	name = "TaxiCrashTower"
	for i in STOREYS:
		var floor_part := MeshInstance3D.new()
		floor_part.mesh = _floor(i)
		floor_part.position.y = i * STOREY_HEIGHT
		floor_part.extra_cull_margin = 48.0
		add_child(floor_part)
		_floors.append(floor_part)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var flame := SphereMesh.new()
	flame.radial_segments = 9
	flame.rings = 4
	_fire = _make_instances("Fireballs", flame, _paint(true), BURSTS.size() * 5)
	_sparks = _make_instances("Sparks", box, _paint(true), PULSES.size() * 10)
	var rubble_paint := _paint(false)
	PaintedMesh.apply_detail(rubble_paint)
	_rubble = _make_instances("Debris", PaintedMesh.standard(box, [0]), rubble_paint, 32)
	var smoke_paint := ShaderMaterial.new()
	smoke_paint.shader = SMOKE_SHADER
	smoke_paint.set_shader_parameter("tint", Color("#83eb32"))
	smoke_paint.set_shader_parameter("size_scale", 4.5)
	_smoke = _make_instances("GreenCloud", QuadMesh.new(), smoke_paint, BURSTS.size() * 8, true)


func render_set(placement: Transform3D, impact_age: float, side: float, reduced_motion: bool,
		camera: Camera3D = null) -> void:
	transform = placement
	if impact_age < 0.0:
		_animate_floors(0.0, side, reduced_motion)
		_fire.visible_instance_count = 0
		_sparks.visible_instance_count = 0
		_rubble.visible_instance_count = 0
		_smoke.visible_instance_count = 0
		return
	_projection_camera = camera
	_projection_transform = global_transform
	_animate_floors(impact_age, side, reduced_motion)
	_animate_fire(impact_age, side, reduced_motion)
	_animate_debris(impact_age, side, reduced_motion)
	_animate_smoke(impact_age, side)


func _animate_floors(age: float, side: float, reduced_motion: bool) -> void:
	for i in STOREYS:
		var floor_part := _floors[i]
		var delay := 0.065 * i
		var fall := smoothstep(delay, 1.04 + delay + i * 0.055, age)
		var sway := sin(11.0 * age - i * 0.35) * (1.0 - fall) * smoothstep(0.0, 0.14, age)
		var movement := 0.52 if reduced_motion else 1.0
		var tilt := sin(PI * fall)
		floor_part.position = Vector3(side * fall * 0.33 * sin(i * 1.8) * movement,
			lerpf(i * STOREY_HEIGHT, i * 0.45, fall), (fall * (0.20 + 0.21 * i) + 0.32 * sway) * movement)
		floor_part.rotation = Vector3((0.11 * tilt + 0.046 * sway) * movement,
			side * (0.13 * fall + 0.10 * tilt) * movement, -side * (tilt * i * 0.025 + sway * 0.026) * movement)
		floor_part.scale.y = lerpf(1.0, 0.30, fall)


func _animate_fire(age: float, side: float, reduced_motion: bool) -> void:
	var fire_count := 0
	var burst_count := 4 if reduced_motion else BURSTS.size()
	for i in burst_count:
		var burst: Vector4 = BURSTS[i]
		var t := (age - burst.w) / (0.50 if reduced_motion else 0.39)
		if t < 0.0 or t >= 1.0:
			continue
		var bloom := smoothstep(0.0, 0.34, t) * (1.0 - smoothstep(0.38, 1.0, t))
		var center := _burst_center(burst, side)
		for plume in 5:
			var angle := TAU * plume / 5.0 + i * 0.8
			var direction := Vector3(cos(angle), sin(angle), -0.30 - _seed(i + plume) * 0.30)
			var radius := lerpf(1.8, 3.8, _seed(i * 7 + plume)) * bloom
			var color: Color = FIRE_COLORS[posmod(plume + i, FIRE_COLORS.size())]
			_place(_fire, fire_count, center + direction * (0.5 + 3.4 * t), Vector3.ONE * radius, color)
			fire_count += 1
	_fire.visible_instance_count = fire_count
	var sparks_count := 0
	if not reduced_motion:
		for burst in PULSES.size():
			var t := age - float(PULSES[burst])
			if t < 0.0 or t >= 0.60:
				continue
			var center := _burst_center(BURSTS[burst], side)
			for i in 10:
				var angle := TAU * i / 10.0 + burst * 0.57
				var direction := Vector3(cos(angle), sin(angle), -0.34 - _seed(i) * 0.65)
				var pos := center + direction * (1.4 + t * 13.0) - Vector3.UP * (t * t * 3.0)
				var size := (1.0 - t / 0.60) * Vector3(0.18, 0.20, 1.6)
				var aligned := Basis.looking_at(direction, Vector3.UP)
				_place(_sparks, sparks_count, pos, size, FIRE_COLORS[i % FIRE_COLORS.size()], aligned)
				sparks_count += 1
	_sparks.visible_instance_count = sparks_count


func _animate_debris(age: float, side: float, reduced_motion: bool) -> void:
	var count := 0
	for i in (20 if reduced_motion else 32):
		var seed_value := _seed(i)
		var delay := _seed(i * 5 + 3) * 0.95
		var t := age - delay
		if t < 0.0:
			continue
		var dim := 0.43 + 1.12 * seed_value
		var launch_height := 1.8 + 10.9 * _seed(i * 3 + 15)
		var lift := 1.3 + 4.5 * _seed(i * 7 + 2)
		var ground := dim * 0.32
		var landed_at := (lift + sqrt(lift * lift + 30.0 * (launch_height - ground))) / 15.0
		t = minf(t, landed_at)
		var spend := t * (0.55 if reduced_motion else 1.0)
		var x := side * ((seed_value - 0.46) * WIDTH + spend * (1.0 + 4.5 * _seed(i + 11)))
		var z := (2.0 * _seed(i * 5 + 6) - 1.0) * (DEPTH * 0.46 + 2.4 * spend)
		var pos := Vector3(clampf(x, -0.54 * WIDTH, 0.54 * WIDTH),
			maxf(ground, launch_height + lift * t - 7.5 * t * t),
			clampf(z, -0.53 * DEPTH, 0.53 * DEPTH))
		var turn := Basis.from_euler(Vector3(seed_value * 2.0 + t * 0.36,
			TAU * _seed(i + 8) + spend * 2.1, spend * (1.0 + seed_value * 3.0)))
		_place(_rubble, count, pos, Vector3(dim, dim * 0.55, dim * 0.90),
			RUBBLE_COLORS[i % RUBBLE_COLORS.size()], turn)
		count += 1
	_rubble.visible_instance_count = count


func _animate_smoke(age: float, side: float) -> void:
	var count := 0
	for i in BURSTS.size():
		var burst: Vector4 = BURSTS[i]
		var center := _burst_center(burst, side)
		for j in 8:
			var t := age - burst.w - 0.087 * j
			if t < 0.0 or t >= 2.35:
				continue
			var seed_value := _seed(i * 8 + j)
			var drift := t * (0.65 + seed_value * 1.25)
			var pos := center + Vector3(sin(j * 2.2) * drift * 1.35,
				t * (1.45 + seed_value * 3.75), -(0.29 + seed_value * 0.40) * drift)
			_smoke.set_instance_transform(count, Transform3D(Basis.IDENTITY, _bend_effect(pos)))
			_smoke.set_instance_custom_data(count, Color(t / 2.35, seed_value, 0.82, smoothstep(0.0, 0.22, t)))
			count += 1
	_smoke.visible_instance_count = count


static func _burst_center(burst: Vector4, side: float) -> Vector3:
	# Les devantures des deux rives donnent sur le boulevard dans le sens local -Z.
	return Vector3(-side * burst.z, burst.y, -DEPTH * 0.5 - burst.x)


static func _seed(salt: int) -> float:
	return fposmod(float(salt + 1) * 0.6180339887499, 1.0)


func _make_instances(label: String, mesh: Mesh, paint: Material, count: int, custom := false) -> MultiMesh:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = not custom
	instances.use_custom_data = custom
	instances.mesh = mesh
	instances.instance_count = count
	instances.visible_instance_count = 0
	instances.custom_aabb = AABB(Vector3(-28.0, -8.0, -25.0), Vector3(56.0, 42.0, 50.0))
	var group := MultiMeshInstance3D.new()
	group.name = label
	group.multimesh = instances
	group.material_override = paint
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	return instances


func _place(instances: MultiMesh, index: int, pos: Vector3, size: Vector3,
		color: Color, orientation := Basis.IDENTITY) -> void:
	instances.set_instance_transform(index, Transform3D(orientation * Basis.from_scale(size), _bend_effect(pos)))
	instances.set_instance_color(index, color)


func _bend_effect(point: Vector3) -> Vector3:
	if _projection_camera:
		# Les effets ont leurs propres matériaux, les façades suivent déjà la chaussée dans le shader.
		point.y += Terrain.ground_bend(_projection_transform * point, _projection_camera)
	return point


static func _make_floor(index: int) -> ArrayMesh:
	var wall := _begin_surface(false)
	var lit := _begin_surface(true)
	var lobby := index == 0
	var roof := index == STOREYS - 1
	var masonry := Color("#9b8a78") if lobby else Color("#9c8270")
	_block(wall, Vector3(0.0, 1.37, 0.0), Vector3(WIDTH - 0.22, 2.74, DEPTH - 0.22), masonry)
	_block(wall, Vector3(0.0, 0.18, 0.0), Vector3(WIDTH + 0.15, 0.27, DEPTH + 0.14), Color("#c6b29b"))
	_block(wall, Vector3(0.0, 2.62, 0.0), Vector3(WIDTH + 0.24, 0.22, DEPTH + 0.25), Color("#80675f"))
	for side: int in [-1, 1]:
		for i in 4:
			var x := (float(i) - 1.5) * 2.30
			var z := (float(i) - 1.5) * 2.76
			var window_color := Color("#264352") if lobby else Color("#425e70")
			_block(wall, Vector3(x, 1.40, side * DEPTH * 0.5), Vector3(1.64, 1.54, 0.08), window_color)
			_block(wall, Vector3(side * WIDTH * 0.5, 1.40, z), Vector3(0.08, 1.54, 2.04), window_color)
			var glow := Color("#cbac77") if (i + index + side) % 3 == 0 else Color("#466477")
			_block(lit, Vector3(x, 1.82, side * (DEPTH * 0.5 + 0.047)), Vector3(1.53, 0.38, 0.025), glow)
			_block(lit, Vector3(side * (WIDTH * 0.5 + 0.047), 1.82, z), Vector3(0.025, 0.38, 1.91), glow)
			_block(wall, Vector3(x, 0.57, side * (DEPTH * 0.5 + 0.025)), Vector3(1.75, 0.12, 0.16), masonry.lightened(0.15))
			_block(wall, Vector3(side * (WIDTH * 0.5 + 0.025), 0.57, z), Vector3(0.16, 0.12, 2.15), masonry.lightened(0.15))
	if roof:
		_block(wall, Vector3(0.0, 2.86, 0.0), Vector3(WIDTH + 0.26, 0.36, DEPTH + 0.25), Color("#c4ae91"))
		_block(wall, Vector3(1.2, 3.46, -2.1), Vector3(4.8, 1.20, 3.75), Color("#5d646a"))
		_block(wall, Vector3(1.2, 4.04, -2.1), Vector3(5.0, 0.16, 3.98), Color("#a59c94"))
	if lobby:
		_block(wall, Vector3(-WIDTH * 0.5 - 0.36, 2.34, 0.0), Vector3(1.30, 0.18, 3.6), Color("#7c493b"))
		_block(wall, Vector3(WIDTH * 0.5 + 0.36, 2.34, 0.0), Vector3(1.30, 0.18, 3.6), Color("#7c493b"))
	wall.index()
	var mesh := wall.commit()
	lit.index()
	lit.commit(mesh)
	return PaintedMesh.course(mesh) as ArrayMesh


static func _block(surface: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	for index in _block_indices:
		surface.set_color(color)
		surface.set_normal(_block_normals[index])
		surface.add_vertex(center + size * _block_vertices[index])


static func _begin_surface(luminous: bool) -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_lit_paint if luminous else COURSE_PAINT)
	return tool


static func _paint(luminous: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.90
	if luminous:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint
