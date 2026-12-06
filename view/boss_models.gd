extends RefCounted
## Les projectiles partagent leurs maillages. Le taxi alterne la peinture de sa carrosserie.

const FONT := preload("res://assets/archivo-black.woff2")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const TAXI_BODY := 0
const CAB_YELLOW := Color("#ffc02d")
const CAB_AMBER := Color("#dc820e")
const RUBBER := Color("#20252f")
const CHROME := Color("#aab9c4")
const GLASS := Color("#354a65")
const GLASS_REFLECTION := Color("#6784a1")

static var _cab: ArrayMesh
static var _hotdog: ArrayMesh
static var _bike: ArrayMesh
static var _road_bike: ArrayMesh
static var _box := BoxMesh.new()
static var _cylinder := _make_cylinder()
static var _oval := _make_oval()
static var _sausage := _make_capsule()
static var _tire := _make_tire()
static var _paint := _material()
static var _lit_paint := _material(true)
static var _flash_paint := _make_flash()


static func taxi() -> Node3D:
	if _cab == null:
		_cab = _make_taxi()
	return _instance(_cab)


static func set_taxi_flash(taxi_node: Node3D, enabled: bool) -> void:
	var cab := taxi_node as MeshInstance3D
	var material := _flash_paint if enabled else null
	if cab.get_surface_override_material(TAXI_BODY) != material:
		cab.set_surface_override_material(TAXI_BODY, material)


static func hotdog() -> Node3D:
	return _instance(hotdog_mesh())


static func hotdog_mesh() -> ArrayMesh:
	if _hotdog == null:
		_hotdog = _make_hotdog()
	return _hotdog


static func bicycle() -> Node3D:
	if _bike == null:
		_bike = _make_bicycle()
	return _instance(_bike)


static func bicycle_mark() -> Node3D:
	if _road_bike == null:
		_road_bike = _make_bicycle_mark()
	return _instance(_road_bike)


static func _make_taxi() -> ArrayMesh:
	var body := _surface(_paint)
	var trim := _surface(_paint)
	var lamps := _surface(_lit_paint)

	var foot := _cab_ring(0.99, 0.32, -2.45, 2.46, 0.30)
	var waist := _cab_ring(1.17, 0.66, -2.74, 2.69, 0.23)
	var deck := _cab_ring(1.09, 1.00, -2.60, 2.56, 0.17)
	_join_rings(body, foot, waist, CAB_AMBER)
	_join_rings(body, waist, deck, CAB_YELLOW)
	_top(body, deck, CAB_YELLOW)

	var glass_bottom := PackedVector3Array([Vector3(-1.00, 1.00, -1.32), Vector3(1.00, 1.00, -1.32),
		Vector3(1.00, 1.00, 1.76), Vector3(-1.00, 1.00, 1.76)])
	var glass_top := PackedVector3Array([Vector3(-0.83, 1.86, -0.76), Vector3(0.83, 1.86, -0.76),
		Vector3(0.83, 1.86, 0.95), Vector3(-0.83, 1.86, 0.95)])
	_join_rings(body, glass_bottom, glass_top, CAB_YELLOW)
	_top(body, glass_top, CAB_YELLOW)
	for i in glass_bottom.size():
		var next := (i + 1) % glass_bottom.size()
		var face := PackedVector3Array([glass_bottom[i], glass_bottom[next], glass_top[next], glass_top[i]])
		_window(trim, face, 0.035, 0.965, 0.09, 0.96, RUBBER, 0.007)
		_window(trim, face, 0.065, 0.935, 0.13, 0.93, GLASS, 0.010)
		_window(trim, face, 0.080, 0.920, 0.77, 0.89, GLASS_REFLECTION, 0.013)
		if i % 2 == 1:
			_window(trim, face, 0.48, 0.53, 0.10, 0.94, RUBBER, 0.016)
	_box_at(body, Vector3(0.0, 1.87, 0.09), Vector3(1.68, 0.11, 1.79), CAB_YELLOW)

	for side: float in [-1.0, 1.0]:
		for axle_z: float in [-1.62, 1.60]:
			var wheel := Vector3(side * 1.04, 0.40, axle_z)
			_tube(trim, wheel - Vector3.RIGHT * 0.14, wheel + Vector3.RIGHT * 0.14, 0.40, RUBBER)
			_tube(trim, wheel, wheel + Vector3.RIGHT * side * 0.151, 0.22, CHROME)
			_tube(trim, wheel, wheel + Vector3.RIGHT * side * 0.163, 0.105, GLASS)
		_box_at(body, Vector3(side * 1.17, 1.15, -1.04), Vector3(0.31, 0.16, 0.22), CAB_YELLOW)
		_box_at(trim, Vector3(side * 1.127, 0.899, 0.35), Vector3(0.02, 0.055, 0.23), CHROME)
		_box_at(trim, Vector3(side * 1.155, 0.75, 0.37), Vector3(0.025, 0.19, 2.02), RUBBER)
		for i in 10:
			var y := 0.704 + 0.092 * (i % 2)
			_box_at(trim, Vector3(side * 1.175, y, -0.53 + 0.20 * i),
				Vector3(0.017, 0.092, 0.20), Color("#fff1c7"))

		_box_at(trim, Vector3(side * 0.75, 0.78, 2.632), Vector3(0.55, 0.23, 0.13), RUBBER)
		_box_at(lamps, Vector3(side * 0.77, 0.813, 2.703), Vector3(0.45, 0.102, 0.024), Color("#ff563b"))
		_box_at(lamps, Vector3(side * 0.77, 0.738, 2.703), Vector3(0.45, 0.042, 0.024), Color("#ffc16c"))
		_box_at(lamps, Vector3(side * 0.83, 0.79, -2.695), Vector3(0.43, 0.17, 0.10), Color("#fff0b6"))
		var exhaust := Vector3(side * 0.60, 0.36, 2.64)
		_tube(trim, exhaust - Vector3.BACK * 0.25, exhaust + Vector3.BACK * 0.02, 0.091, CHROME)
		_tube(trim, exhaust, exhaust + Vector3.BACK * 0.027, 0.067, RUBBER)

	_box_at(trim, Vector3(0, 0.51, 2.67), Vector3(1.94, 0.18, 0.20), RUBBER)
	_box_at(trim, Vector3(0, 0.55, 2.775), Vector3(1.86, 0.046, 0.023), CHROME)
	_box_at(trim, Vector3(0, 0.62, -2.682), Vector3(1.97, 0.13, 0.20), RUBBER)
	_box_at(trim, Vector3(0, 0.80, -2.684), Vector3(1.18, 0.19, 0.078), CHROME)
	_box_at(lamps, Vector3(0, 0.746, 2.666), Vector3(0.42, 0.19, 0.04), Color("#ffd86d"))
	_lettering(lamps, "NYC", Vector3(0, 0.746, 2.689), Vector2(0.31, 0.095), RUBBER)

	_box_at(trim, Vector3(0, 1.963, -0.02), Vector3(0.97, 0.09, 0.47), RUBBER)
	var sign_base := _cab_ring(0.45, 2.00, -0.24, 0.22, 0.046)
	var sign_top := _cab_ring(0.39, 2.34, -0.213, 0.193, 0.039)
	_join_rings(lamps, sign_base, sign_top, Color("#ffe9a4"))
	_top(lamps, sign_top, Color("#fff2c7"))
	var sign_position := Vector3(0, 2.165, 0.222)
	_lettering(lamps, "TAXI", sign_position, Vector2(0.67, 0.195), RUBBER)
	_lettering(lamps, "TAXI", Vector3(0, 2.165, -0.242), Vector2(0.67, 0.195), RUBBER, PI)

	var mesh := _commit(body)
	_commit(trim, mesh)
	_commit(lamps, mesh)
	return PaintedMesh.standard(mesh) as ArrayMesh


static func _make_hotdog() -> ArrayMesh:
	var surface := _surface(_paint)
	var toppings := _surface(_lit_paint)
	_hotdog_piece(surface, Vector3(0, -0.17, 0.16), Vector3(1.81, 0.58, 0.53), Color("#d9893c"), 0.04)
	_hotdog_piece(surface, Vector3(0, -0.12, -0.19), Vector3(1.82, 0.52, 0.51), Color("#e6a552"), -0.04)
	_hotdog_piece(surface, Vector3(0, -0.045, 0.18), Vector3(1.67, 0.37, 0.47), Color("#ffd199"), 0.03)
	_hotdog_piece(surface, Vector3(0, 0.042, -0.19), Vector3(1.68, 0.40, 0.42), Color("#ffcf88"))
	_hotdog_piece(toppings, Vector3(0, 0.145, 0), Vector3(2.10, 0.41, 0.44), Color("#b93e24"))
	var mustard := Color("#ffce25")
	var previous := Vector3(-0.78, 0.310, 0.08)
	for i in 10:
		var x := -0.74 + 0.161 * i
		var p := Vector3(x, 0.340, 0.090 if i % 2 == 0 else -0.046)
		_tube(toppings, previous, p, 0.028, mustard)
		_place(toppings, _oval, p, Vector3.ONE * 0.056, mustard)
		previous = p
	_tube(toppings, previous, Vector3(0.77, 0.310, 0.055), 0.028, mustard)
	var mesh := _commit(surface)
	_commit(toppings, mesh)
	return PaintedMesh.standard(mesh, [1]) as ArrayMesh


static func _hotdog_piece(surface: SurfaceTool, position: Vector3, size: Vector3, tint: Color, yaw := 0.0) -> void:
	var rotation := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -PI * 0.5)
	var size_along_axis := Basis.from_scale(Vector3(2.0 * size.y, size.x, 2.0 * size.z))
	_primitive(surface, _sausage, Transform3D(rotation * size_along_axis, position), tint)


static func _make_bicycle() -> ArrayMesh:
	var surface := _surface(_paint)
	var enamel := _surface(_lit_paint)
	var rear := Vector3(-0.67, -0.33, 0)
	var front := Vector3(0.65, -0.33, 0)
	for axle in [rear, front]:
		_bike_wheel(surface, axle)
	var seat_tube := Vector3(-0.27, 0.29, 0)
	var crank := Vector3(0.04, -0.29, 0)
	var head := Vector3(0.36, 0.34, 0)
	var fork := Vector3(0.42, 0.15, 0)
	var frame := Color("#25c7cb")
	_tube(enamel, rear, seat_tube, 0.038, frame)
	_tube(enamel, rear, crank, 0.038, frame)
	_tube(enamel, crank, seat_tube, 0.048, frame)
	_tube(enamel, seat_tube, head, 0.048, frame)
	_tube(enamel, head, fork, 0.062, frame)
	_tube(enamel, fork, crank, 0.055, frame)
	for side: float in [-1.0, 1.0]:
		_tube(enamel, fork, front + Vector3.BACK * side * 0.07, 0.038, frame)
	_tube(surface, seat_tube, Vector3(-0.36, 0.45, 0), 0.024, CHROME)
	_box_at(surface, Vector3(-0.36, 0.464, 0), Vector3(0.28, 0.066, 0.19), RUBBER)
	_tube(surface, head, Vector3(0.32, 0.54, 0), 0.026, CHROME)
	_tube(surface, Vector3(0.32, 0.54, 0), Vector3(0.48, 0.55, 0), 0.024, CHROME)
	_tube(surface, Vector3(0.48, 0.55, -0.25), Vector3(0.48, 0.55, 0.25), 0.026, CHROME)
	for side: float in [-1.0, 1.0]:
		_tube(surface, Vector3(0.48, 0.55, side * 0.14), Vector3(0.48, 0.55, side * 0.26), 0.042, RUBBER)
		_tube(surface, crank, crank + Vector3.BACK * side * 0.125, 0.092, GLASS)
		var pedal := crank + Vector3(0.13 * side, 0.07 * side, 0.15 * side)
		_tube(surface, crank + Vector3.BACK * side * 0.09, pedal, 0.028, CHROME)
		_box_at(surface, pedal, Vector3(0.13, 0.041, 0.15), RUBBER)
	_box_at(enamel, Vector3(-0.50, 0.24, 0.02), Vector3(0.10, 0.08, 0.09), Color("#f4644e"))
	var mesh := _commit(surface)
	_commit(enamel, mesh)
	return PaintedMesh.standard(mesh, [1]) as ArrayMesh


static func _bike_wheel(surface: SurfaceTool, axle: Vector3) -> void:
	_primitive(surface, _tire, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), axle), RUBBER)
	for i in 9:
		var tip := Vector3(0.34, 0, 0).rotated(Vector3.BACK, TAU * i / 9.0)
		_tube(surface, axle, axle + tip, 0.012, CHROME)
	_ring(surface, axle + Vector3.BACK * 0.045, 0.347, 0.318, CHROME, Basis.IDENTITY)
	_ring(surface, axle - Vector3.BACK * 0.045, 0.347, 0.318, CHROME, Basis(Vector3.UP, PI))
	_tube(surface, axle - Vector3.BACK * 0.06, axle + Vector3.BACK * 0.06, 0.038, CHROME)


static func _make_bicycle_mark() -> ArrayMesh:
	var paint := _surface(_lit_paint)
	var plane := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	var origin := Vector3.UP * 0.024
	var rear := Vector2(-0.76, -0.23)
	var front := Vector2(0.77, -0.23)
	var seat := Vector2(-0.36, 0.32)
	var crank := Vector2(-0.09, -0.23)
	var head := Vector2(0.40, 0.34)
	for axle: Vector2 in [rear, front]:
		_ring(paint, origin + plane * Vector3(axle.x, axle.y, 0), 0.41, 0.31, Color.WHITE, plane)
	var lines := [
		[rear, seat], [rear, crank], [crank, seat], [seat, head], [head, crank],
		[front, Vector2(0.49, 0.19)], [Vector2(0.49, 0.19), Vector2(0.31, 0.60)],
		[Vector2(0.31, 0.60), Vector2(0.57, 0.60)],
		[seat, Vector2(-0.44, 0.52)], [Vector2(-0.61, 0.52), Vector2(-0.23, 0.52)],
	]
	for line: Array in lines:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var delta := b - a
		var width := Vector2(-delta.y, delta.x).normalized() * 0.044
		_quad(paint, origin + plane * Vector3(a.x + width.x, a.y + width.y, 0),
			origin + plane * Vector3(a.x - width.x, a.y - width.y, 0),
			origin + plane * Vector3(b.x - width.x, b.y - width.y, 0),
			origin + plane * Vector3(b.x + width.x, b.y + width.y, 0), Color.WHITE)
	return _commit(paint)


static func _cab_ring(width: float, y: float, front: float, rear: float, corner: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-width + corner, y, front), Vector3(width - corner, y, front),
		Vector3(width, y, front + corner), Vector3(width, y, rear - corner), Vector3(width - corner, y, rear),
		Vector3(-width + corner, y, rear), Vector3(-width, y, rear - corner), Vector3(-width, y, front + corner)])


static func _join_rings(surface: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array, tint: Color) -> void:
	for i in lower.size():
		var next := (i + 1) % lower.size()
		_quad(surface, lower[i], upper[i], upper[next], lower[next], tint)


static func _top(surface: SurfaceTool, ring: PackedVector3Array, tint: Color) -> void:
	for i in range(1, ring.size() - 1):
		_triangle(surface, ring[0], ring[i + 1], ring[i], tint)


static func _window(surface: SurfaceTool, face: PackedVector3Array, left: float, right: float,
		bottom: float, top: float, tint: Color, offset: float) -> void:
	var edge := (face[3] - face[0]).cross(face[1] - face[0]).normalized() * offset
	var lower_left := face[0].lerp(face[1], left) + edge
	var lower_right := face[0].lerp(face[1], right) + edge
	var upper_right := face[3].lerp(face[2], right) + edge
	var upper_left := face[3].lerp(face[2], left) + edge
	_quad(surface, lower_left.lerp(upper_left, bottom), lower_left.lerp(upper_left, top),
		lower_right.lerp(upper_right, top), lower_right.lerp(upper_right, bottom), tint)


static func _ring(surface: SurfaceTool, center: Vector3, outer: float, inner: float, tint: Color, plane: Basis) -> void:
	for i in 24:
		var a := Vector2.from_angle(TAU * i / 24.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 24.0)
		var u := plane * Vector3(a.x, a.y, 0)
		var v := plane * Vector3(b.x, b.y, 0)
		_quad(surface, center + u * inner, center + u * outer,
			center + v * outer, center + v * inner, tint)


static func _lettering(surface: SurfaceTool, word: String, position: Vector3, size: Vector2,
		tint: Color, yaw := 0.0) -> void:
	var text := TextMesh.new()
	text.font = FONT
	text.text = word
	text.font_size = 64
	text.depth = 0.0
	var bounds := text.get_aabb()
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x / bounds.size.x, size.y / bounds.size.y, 1.0))
	_primitive(surface, text, Transform3D(basis, position - basis * bounds.get_center()), tint)


static func _box_at(surface: SurfaceTool, position: Vector3, size: Vector3, tint: Color) -> void:
	_place(surface, _box, position, size, tint)


static func _place(surface: SurfaceTool, mesh: PrimitiveMesh, position: Vector3, size: Vector3,
		tint: Color, yaw := 0.0) -> void:
	_primitive(surface, mesh, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), position), tint)


static func _tube(surface: SurfaceTool, from: Vector3, to: Vector3, radius: float, tint: Color) -> void:
	var axis := (to - from).normalized()
	var right := (Vector3.RIGHT if absf(axis.z) > 0.95 else Vector3.BACK).cross(axis).normalized()
	var basis := Basis(right * radius, to - from, right.cross(axis) * radius)
	_primitive(surface, _cylinder, Transform3D(basis, (from + to) * 0.5), tint)


static func _primitive(surface: SurfaceTool, mesh: PrimitiveMesh, pose: Transform3D, tint: Color) -> void:
	var arrays := mesh.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := pose.basis.inverse().transposed()
	surface.set_color(tint)
	for index in indices:
		surface.set_normal((normal_basis * normals[index]).normalized())
		surface.add_vertex(pose * points[index])


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(surface, a, b, c, tint)
	_triangle(surface, a, c, d, tint)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.set_color(tint)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)


static func _surface(material: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


static func _commit(surface: SurfaceTool, mesh: ArrayMesh = null) -> ArrayMesh:
	surface.index()
	return surface.commit(mesh)


static func _instance(mesh: ArrayMesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _material(unshaded := false) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.78
	if unshaded:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint


static func _make_flash() -> StandardMaterial3D:
	var flash := StandardMaterial3D.new()
	flash.albedo_color = Color("#ee3433")
	flash.emission_enabled = true
	flash.emission = Color("#b80716")
	flash.emission_energy_multiplier = 0.26
	flash.roughness = 0.78
	return flash


static func _make_cylinder() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 0
	return mesh


static func _make_oval() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


static func _make_capsule() -> CapsuleMesh:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.25
	capsule.height = 1.0
	capsule.radial_segments = 14
	capsule.rings = 4
	return capsule


static func _make_tire() -> TorusMesh:
	var tire := TorusMesh.new()
	tire.inner_radius = 0.30
	tire.outer_radius = 0.40
	tire.rings = 24
	tire.ring_segments = 9
	return tire
