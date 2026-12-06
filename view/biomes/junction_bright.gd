extends RefCounted
## Château de cristal, prairie et arc-en-ciel, dans le repère du tronçon.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Road := preload("res://arcade/road.gd")
const PAINT := preload("res://view/biomes/junction_bright.gdshader")
const EFFECTS := preload("res://view/biomes/junction_bright_effects.gdshader")
const FACADE_YAW := 0.39
const PALE_CRYSTAL := Color("#9ccde9")
const BLUE_CRYSTAL := Color("#5898d4")
const EDGE := Color("#ddf8ff")
const GOLD := Color("#f0d7a5")
const CLEAR_GLASS := Color("#8fe4fd")
const FLOWER_COLORS := [Color("#f952aa"), Color("#fff0c3"), Color("#ac82ff"),
	Color("#ffc62d"), Color("#fc6f75")]
const LANCET: Array[Vector2] = [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.5, 0.59),
	Vector2(0.4, 0.76), Vector2(0.23, 0.89), Vector2(0, 1), Vector2(-0.23, 0.89),
	Vector2(-0.4, 0.76), Vector2(-0.5, 0.59)]

static var _matte: ShaderMaterial
static var _crystal: ShaderMaterial
static var _glass: ShaderMaterial
static var _rainbow_paint: ShaderMaterial
static var _sparkle_paint: ShaderMaterial
static var _castle_meshes: Array[Mesh] = []
static var _flower_meshes: Array[Mesh] = []
static var _sheep_mesh: Mesh
static var _rainbow_mesh: Mesh


static func build(grid, center: Vector3) -> Node3D:
	if _castle_meshes.is_empty():
		_prepare_meshes()
	var root := Node3D.new()
	root.name = "ChâteauClair"
	root.position = center
	var facade := Node3D.new()
	facade.rotation.y = FACADE_YAW
	root.add_child(facade)
	_display(facade, "Socle", _castle_meshes[0], _matte)
	_display(facade, "Cristal", _castle_meshes[1], _crystal)
	_display(facade, "Verrières", _castle_meshes[2], _glass)
	var rainbow := _display(facade, "ArcEnCiel", _rainbow_mesh, _rainbow_paint)
	rainbow.position = Vector3(1.0, -0.5, -18.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(floori(center.x * 10.0), floori(grid.start - center.z)))
	_add_meadow(root, grid, center, rng)
	_add_sheep(root, grid, center, rng)
	_add_sparkles(root, grid, center, rng)
	return root


static func _prepare_meshes() -> void:
	_matte = _paint(0)
	_crystal = _paint(1)
	_glass = _paint(2)
	_rainbow_paint = ShaderMaterial.new()
	_rainbow_paint.shader = EFFECTS
	_sparkle_paint = ShaderMaterial.new()
	_sparkle_paint.shader = EFFECTS
	_sparkle_paint.set_shader_parameter(&"sparkles", true)
	var terrace := Shape.new()
	var crystal := Shape.new()
	var windows := Shape.new()
	_terrace(terrace)
	crystal.box(Vector3(0, 6.05, 0.25), Vector3(10.3, 8.5, 8.4), PALE_CRYSTAL)
	crystal.box(Vector3(0, 10.58, 0.27), Vector3(10.78, 0.43, 8.75), EDGE)
	crystal.box(Vector3(0, 11.07, 0.27), Vector3(10.24, 0.55, 8.25), BLUE_CRYSTAL)
	for x in [-4.6, -2.35, 2.35, 4.6]:
		crystal.box(Vector3(x, 6.0, 4.53), Vector3(0.32, 8.46, 0.56), EDGE)
		crystal.stone(Vector3(x, 10.8, 4.28), Vector3(0.98, 1.6, 0.92), PALE_CRYSTAL, x, EDGE)
	_window(crystal, windows, Vector3(0, 2.04, 4.55), Vector2(3.88, 7.30), Color("#ffc595"))
	for side: int in [-1, 1]:
		_window(crystal, windows, Vector3(side * 3.52, 3.4, 4.52), Vector2(1.64, 5.67), CLEAR_GLASS)
		crystal.box(Vector3(side * 6.1, 4.1, -0.35), Vector3(4.8, 4.5, 7.1), BLUE_CRYSTAL)
		_tower(crystal, windows, Vector3(side * 7.05, 1.82, 3.38), 11.0 + side * 0.85, 2.27, 5.4)
		_tower(crystal, windows, Vector3(side * 5.55, 1.82, -4.18), 14.0 - side * 0.80, 2.04, 6.65)
		for i in 3:
			var z := 5.7 - 3.2 * i
			var x := side * (8.5 + 0.65 * i)
			crystal.stone(Vector3(x, 1.52, z), Vector3(1.38, 2.6 + 0.65 * i, 1.15),
				BLUE_CRYSTAL, 0.33 * i, PALE_CRYSTAL)
	_tower(crystal, windows, Vector3(0, 8.55, -1.02), 10.8, 2.91, 8.2)
	_castle_meshes.assign([terrace.mesh(), crystal.mesh(), windows.mesh()])
	for color: Color in FLOWER_COLORS:
		_flower_meshes.append(_flower(color))
	_sheep_mesh = _sheep()
	_rainbow_mesh = _rainbow()


static func _paint(finish: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PAINT
	material.set_shader_parameter(&"finish", finish)
	return material


static func _display(parent: Node3D, label: String, mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 42.0
	parent.add_child(node)
	return node


static func _terrace(body: Shape) -> void:
	var floor_tint := Color("#b9dbe3")
	var rock := Shape.ring(Vector3(0, -2.55, 0), Vector2(11.9, 8.05), 12, 0.13)
	var ledge := Shape.ring(Vector3(0, 0.08, 0), Vector2(11.15, 7.65), 12, 0.13)
	var top := Shape.ring(Vector3(0, 1.82, 0), Vector2(10.75, 7.35), 12, 0.13)
	body.bands(rock, ledge, Color("#78a581"))
	body.bands(ledge, top, floor_tint.darkened(0.16))
	body.cap(top, Vector3.UP * 1.82, floor_tint, true)
	for step in 8:
		var height := (step + 1) * 1.82 / 8.0
		var tread := 12.35 - step * 0.68
		body.box(Vector3(0, (height - 1.2) * 0.5, tread), Vector3(4.7, height + 1.2, 0.76), floor_tint)
		body.box(Vector3(0, height - 0.065, tread + 0.38), Vector3(4.72, 0.13, 0.13), Color("#dff9f3"))


static func _tower(body: Shape, glass: Shape, base: Vector3, height: float, radius: float, crown: float) -> void:
	const ANGLE := PI / 8.0
	var eaves := base + Vector3.UP * height
	var edge := radius * Vector2.ONE
	var foot := Shape.ring(base, edge * 1.07, 8, ANGLE)
	var waist := Shape.ring(base + Vector3.UP * 0.78, edge, 8, ANGLE)
	var neck := Shape.ring(eaves - Vector3.UP * 0.72, edge, 8, ANGLE)
	var cornice := Shape.ring(eaves, edge * 1.15, 8, ANGLE)
	var roof := Shape.ring(eaves + Vector3.UP * 0.44, edge * 1.16, 8, ANGLE)
	var shoulder := Shape.ring(eaves + Vector3.UP * (0.32 * crown), edge * 0.61, 8, ANGLE)
	var pin := eaves + Vector3.UP * crown
	body.bands(foot, waist, BLUE_CRYSTAL)
	body.bands(waist, neck, PALE_CRYSTAL)
	body.bands(neck, cornice, EDGE)
	body.bands(cornice, roof, GOLD)
	body.bands(roof, shoulder, BLUE_CRYSTAL)
	body.cap(shoulder, pin, PALE_CRYSTAL, true)
	for i in range(0, 8, 2):
		var direction := Vector3(cos(ANGLE + TAU * i / 8.0), 0.0, sin(ANGLE + TAU * i / 8.0))
		body.tube(base + direction * radius * 1.04 + Vector3.UP * 0.14,
			eaves + direction * radius, 0.22, 0.11, EDGE, 4)
		body.stone(eaves + direction * radius * 1.02, Vector3(0.6, 1.55, 0.6), PALE_CRYSTAL, 0.6, EDGE)
	var sill := base + Vector3.UP * (height * 0.29)
	var depth := radius * cos(ANGLE) + 0.025
	var opening := Vector2(radius * 0.60, height * 0.57)
	_window(body, glass, sill + Vector3.BACK * depth, opening, CLEAR_GLASS)
	for side: int in [-1, 1]:
		_window(body, glass, sill + Vector3.RIGHT * (side * depth), opening,
			Color("#a6eafa"), side * PI * 0.5)


static func _window(frame: Shape, glass: Shape, base: Vector3, size: Vector2, tint: Color, yaw := 0.0) -> void:
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for point in LANCET:
		inner.append(base + Vector3(point.x * size.x, point.y * size.y, 0.08).rotated(Vector3.UP, yaw))
		outer.append(base + Vector3(point.x * (size.x + 0.45), point.y * (size.y + 0.47) - 0.19, 0.18)
			.rotated(Vector3.UP, yaw))
	var middle := base + Vector3(0, size.y * 0.45, 0.075).rotated(Vector3.UP, yaw)
	for i in inner.size():
		var next := (i + 1) % inner.size()
		frame.quad(outer[next], outer[i], inner[i], inner[next], GOLD if i in [3, 4, 5, 6] else EDGE)
		glass.face(middle, inner[next], inner[i], tint.lightened(0.15 + 0.05 * (i % 3)))
	frame.box(base + Vector3(0, size.y * 0.38, 0.12).rotated(Vector3.UP, yaw),
		Vector3(0.085, size.y * 0.76, 0.12), EDGE, yaw)
	frame.box(base + Vector3(0, size.y * 0.53, 0.13).rotated(Vector3.UP, yaw),
		Vector3(size.x, 0.09, 0.12), EDGE, yaw)


static func _rainbow() -> Mesh:
	const SEGMENTS := 72
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in SEGMENTS:
		var a := float(segment) / SEGMENTS
		var b := float(segment + 1) / SEGMENTS
		for uv: Vector2 in [Vector2(0, a), Vector2(1, a), Vector2(1, b),
				Vector2(0, a), Vector2(1, b), Vector2(0, b)]:
			var angle := uv.y * PI
			surface.set_uv(uv)
			surface.add_vertex(Vector3(cos(angle) * lerpf(23.6, 18.1, uv.x),
				sin(angle) * lerpf(34.4, 28.9, uv.x), 0.0))
	return surface.commit()


static func _lawn_site(grid, center: Vector3, offset: Vector2) -> Vector3:
	var x := center.x + offset.x
	var z: float = grid.start - center.z - offset.y
	var lap := Road.lap_at_z(z)
	var left_edge := Road.road_x(z) - Road.junction_offset(z, lap) - float(grid.run.drivable_half_width)
	if x >= left_edge - 1.35 or (offset / Vector2(12.1, 9.5)).length_squared() < 1.0:
		return Vector3.INF
	if offset.y > 4.0 and offset.y < 15.0 and absf(offset.x - 0.36 * offset.y) < 3.0:
		return Vector3.INF
	return Vector3(offset.x, grid.height(x, z, false) - center.y, offset.y)


static func _add_meadow(root: Node3D, grid, center: Vector3, rng: RandomNumberGenerator) -> void:
	var patches: Array[Array] = [[], [], [], [], []]
	for patch in 66:
		var offset := Vector2(rng.randf_range(-24.0, 26.0), rng.randf_range(-28.0, 47.0))
		var kind := rng.randi_range(0, FLOWER_COLORS.size() - 1)
		for i in 12:
			var angle := rng.randf_range(0, TAU)
			var local := offset + Vector2.from_angle(angle) * rng.randf_range(0.25, 2.9)
			var flower := _lawn_site(grid, center, local)
			if flower == Vector3.INF:
				continue
			var scale := rng.randf_range(0.63, 1.27)
			var basis := Basis(Vector3.UP, angle).scaled(Vector3(scale, scale * rng.randf_range(0.84, 1.24), scale))
			patches[kind].append(Transform3D(basis, flower - Vector3.UP * 0.025))
	for kind in patches.size():
		_instances(root, "Fleurs%d" % kind, _flower_meshes[kind], _matte, patches[kind])


static func _flower(tint: Color) -> Mesh:
	var body := Shape.new()
	var middle := Vector3(0.08, 0.67, -0.045)
	var leaf := Color("#329558")
	body.tube(Vector3.ZERO, middle, 0.037, 0.027, leaf, 4)
	body.leaf(Vector3(0.018, 0.22, 0), Vector3(-0.27, 0.37, 0.12), 0.095, leaf.lightened(0.12))
	body.leaf(Vector3(0.054, 0.38, -0.03), Vector3(0.34, 0.53, -0.13), 0.081, leaf)
	for i in 5:
		var radial := Vector3(cos(TAU * i / 5.0), 0.0, sin(TAU * i / 5.0))
		var side := radial.cross(Vector3.UP) * 0.108
		var petal := middle + radial * 0.20 + Vector3.UP * 0.045
		body.face(middle, petal - side, petal + radial * 0.13 + Vector3.UP * 0.025, tint)
		body.face(middle, petal + radial * 0.13 + Vector3.UP * 0.025, petal + side, tint.lightened(0.18))
	var disc := Shape.ring(middle + Vector3.UP * 0.027, Vector2.ONE * 0.092, 6)
	body.cap(disc, middle + Vector3.UP * 0.071, Color("#ffdb68"), true)
	return body.mesh()


static func _add_sheep(root: Node3D, grid, center: Vector3, rng: RandomNumberGenerator) -> void:
	var herd: Array[Transform3D] = []
	for offset: Vector2 in [Vector2(11, 12), Vector2(14, 16), Vector2(8, 19), Vector2(16, 23),
			Vector2(2, 26), Vector2(-4, 21), Vector2(-11, 16), Vector2(-12, 23), Vector2(-16, 12)]:
		var position := _lawn_site(grid, center, offset)
		if position != Vector3.INF:
			var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.87, 1.09))
			herd.append(Transform3D(basis, position))
	_instances(root, "MoutonsAuRepos", _sheep_mesh, _matte, herd)


static func _sheep() -> Mesh:
	var body := Shape.new()
	var wool := Color("#fff8df")
	var face := Color("#58494d")
	body.oval(Vector3(0, 0.54, 0), Vector3(0.67, 0.49, 1.02), wool, 10)
	for side: int in [-1, 1]:
		for z in [-0.62, 0.0, 0.55]:
			body.oval(Vector3(side * 0.44, 0.58, z), Vector3(0.29, 0.32, 0.35), wool.lightened(0.11), 7, z)
			body.oval(Vector3(side * 0.33, 0.13, z), Vector3(0.15, 0.13, 0.27), face, 6)
		body.oval(Vector3(side * 0.33, 0.82, 1.05), Vector3(0.20, 0.075, 0.13), face, 6)
		body.oval(Vector3(side * 0.38, 0.85, 1.07), Vector3(0.10, 0.028, 0.087), Color("#b87e87"), 5)
		body.oval(Vector3(side * 0.21, 0.75, 1.25), Vector3.ONE * 0.052, Color("#221a2b"), 5)
	body.oval(Vector3(0, 0.70, 1.11), Vector3(0.275, 0.285, 0.35), face, 8)
	body.oval(Vector3(0, 0.59, 1.37), Vector3(0.175, 0.135, 0.15), Color("#795b66"), 7)
	body.oval(Vector3(0, 0.62, 1.51), Vector3(0.083, 0.065, 0.034), Color("#2b2232"), 6)
	body.oval(Vector3(0, 0.89, 1.09), Vector3(0.27, 0.165, 0.27), wool, 7)
	return body.mesh()


static func _add_sparkles(root: Node3D, grid, center: Vector3, rng: RandomNumberGenerator) -> void:
	var quads: Array[Transform3D] = []
	var pulses: Array[Color] = []
	for i in 96:
		var size := rng.randf_range(0.48, 1.18) if i < 35 else rng.randf_range(0.32, 0.72)
		var position := Vector3(rng.randf_range(-10.7, 10.7), rng.randf_range(3.0, 22.0), rng.randf_range(4.5, 6.7))
		if i >= 35:
			position = _lawn_site(grid, center, Vector2(rng.randf_range(-24, 21), rng.randf_range(-24, 40)))
			if position == Vector3.INF:
				continue
			position.y += rng.randf_range(0.4, 2.8)
		else:
			position = position.rotated(Vector3.UP, FACADE_YAW)
		quads.append(Transform3D(Basis.from_scale(Vector3.ONE * size), position))
		pulses.append(Color(rng.randf(), rng.randf(), 0.23 if i < 35 else 0.42))
	for peak: Vector3 in [Vector3(0, 27.55, -1.02), Vector3(-7.05, 17.37, 3.38), Vector3(7.05, 19.07, 3.38),
			Vector3(-5.55, 23.27, -4.18), Vector3(5.55, 21.67, -4.18), Vector3(-7.9, 12.21, 5.57),
			Vector3(8.42, 13.96, 5.40), Vector3(-3.33, 10.74, 4.65), Vector3(2.85, 16.8, 1.74)]:
		quads.append(Transform3D(Basis.from_scale(Vector3.ONE * 1.76), peak.rotated(Vector3.UP, FACADE_YAW)))
		pulses.append(Color(rng.randf(), rng.randf(), 0.12))
	_instances(root, "Éclats", QuadMesh.new(), _sparkle_paint, quads, pulses)


static func _instances(root: Node3D, label: String, mesh: Mesh, material: ShaderMaterial,
		poses: Array, values: Array[Color] = []) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = not values.is_empty()
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i, values[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 42.0
	root.add_child(node)
