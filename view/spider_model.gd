extends Node3D

const Road := preload("res://arcade/road.gd")
const STEEL_SHADER := preload("res://view/spider_steel.gdshader")
const CARBON := Color("#282b30")
const BLACK := Color("#16181b")
const EDGE := Color("#45494b")
const STEEL := Color("#7b7b76")
const RUST := Color("#774731")
const BRASS := Color("#9a6339")
const HIP_Z := [2.24, 1.00, -0.49, -1.91]
const KNEES := [Vector3(4.15, 3.45, 3.67), Vector3(5.10, 3.94, 1.50),
	Vector3(4.88, 4.22, -1.31), Vector3(3.75, 4.00, -3.48)]
const TOES := [Vector3(5.87, 0.09, 5.42), Vector3(Road.LANE_WIDTH * 2.0 - 0.23, 0.09, 2.14),
	Vector3(6.60, 0.09, -1.82), Vector3(5.78, 0.09, -5.15)]
const BODY_HEIGHT := 3.18
const CANNON_PIVOT := Vector3(0, 1.88, -0.75)
const MUZZLE := Vector3(0, 0, -4.58)
const STRIDE_METRES := 8.2
const EYES := [
	Vector3(-1.24, 0.01, 3.71), Vector3(-0.48, 0.48, 3.83),
	Vector3(0.48, 0.48, 3.83), Vector3(1.24, 0.01, 3.71),
]
const EYE_SIZE := [0.38, 0.43, 0.43, 0.38]

var _steel := ShaderMaterial.new()
var _eye_paint := StandardMaterial3D.new()
var _coil_paint := StandardMaterial3D.new()
var _body := Node3D.new()
var _cannon := Node3D.new()
var _barrel := Node3D.new()
var _legs: Array[Leg] = []


func _ready() -> void:
	_steel.shader = STEEL_SHADER
	_eye_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_coil_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_body.name = "Chassis"
	add_child(_body)
	_build_body()
	_build_cannon()
	for side in [-1.0, 1.0]:
		for joint in HIP_Z.size():
			_build_leg(side, joint)


func animate_model(distance: float, gait: float, collapse: float, glow: float, charge: float,
		recoil: float, hit_age: float, reduced_motion: bool) -> void:
	var phase := distance * TAU / STRIDE_METRES
	var motion := gait * (0.55 if reduced_motion else 1.0)
	var tuck := smoothstep(0.0, 1.0, collapse)
	var impact := (1.0 - smoothstep(0.0, 0.35, hit_age)) * (0.08 if reduced_motion else 0.22)
	_body.position = Vector3(0.035 * cos(phase) * motion,
		lerpf(BODY_HEIGHT, 0.94, tuck) + cos(phase * 2.0) * motion * 0.13,
		-impact)
	_body.rotation = Vector3(motion * sin(phase) * 0.033 + tuck * 0.12, 0,
		(motion * cos(phase) * 0.029 + tuck * 0.07) * (1.0 - 0.45 * tuck))
	_barrel.position.z = recoil * 1.10 - charge * 0.19
	_eye_paint.albedo_color = Color("#ff161b").lerp(Color("#fff1c9"), glow)
	_coil_paint.albedo_color = Color("#702d23").lerp(Color("#ffffb2"), clampf(charge + recoil, 0.0, 1.0))
	for leg in _legs:
		_pose_leg(leg, phase, motion * (1.0 - tuck), tuck)


func aim_cannon(target: Vector3) -> void:
	var span := target - _cannon.global_position
	if span.length_squared() > 0.01:
		_cannon.look_at(target, global_basis.y)


func muzzle() -> Vector3:
	return _barrel.to_global(MUZZLE)


func eye(index: int) -> Vector3:
	return _body.to_global(EYES[index] + Vector3(0, 0, EYE_SIZE[index] * 0.38))


func _build_body() -> void:
	var metal := Metal.new(_steel)
	metal.shell(Vector3(0, -0.17, -1.16), Vector3(5.65, 2.57, 5.13), CARBON)
	metal.shell(Vector3(0, 0.17, 0.82), Vector3(4.67, 2.03, 4.75), BLACK)
	metal.box(Vector3(0, -0.97, 0.07), Vector3(4.00, 0.59, 4.66), EDGE)
	metal.shell(Vector3(0, 0.07, 3.12), Vector3(3.53, 1.90, 2.21), CARBON)
	metal.box(Vector3(0, -0.61, 3.60), Vector3(2.40, 0.30, 0.52), RUST)
	for side in [-1.0, 1.0]:
		var panel := Basis(Vector3.FORWARD, side * 0.22)
		metal.box(Vector3(side * 1.65, 0.90, -1.06), Vector3(1.09, 0.20, 4.23), EDGE, panel)
		metal.box(Vector3(side * 1.78, 0.86, 0.52), Vector3(0.36, 0.24, 3.70), STEEL, panel)
		metal.box(Vector3(side * 2.37, 0.15, -0.56), Vector3(0.49, 0.45, 4.96), CARBON)
		metal.box(Vector3(side * 2.55, 0.11, -0.53), Vector3(0.16, 0.088, 4.86), RUST)
		metal.rod(Vector3(side * 2.45, -0.37, -2.82), Vector3(side * 2.17, 0.24, 2.05), 0.14, STEEL)
		metal.rod(Vector3(side * 2.33, 0.01, 0.94), Vector3(side * 1.77, -0.56, 3.10), 0.16, RUST)
		metal.rod(Vector3(side * 1.58, -0.40, 3.38), Vector3(side * 1.84, -0.79, 4.01), 0.29, EDGE)
		metal.rod(Vector3(side * 1.84, -0.79, 4.01), Vector3(side * 1.47, -1.29, 4.34), 0.23, STEEL, true)
		metal.gear(Vector3(side * 2.58, 0.49, -1.49), Vector3(side, 0, 0), 0.71, 0.31, 12, RUST)
		metal.gear(Vector3(side * 2.52, 0.36, -0.40), Vector3(side, 0, 0), 0.48, 0.28, 10, STEEL)
		for i in 5:
			var z := -2.82 + 0.79 * i
			var x: float = side * (1.84 + 0.09 * sin(i * 2.0))
			metal.rod(Vector3(x, 0.94, z), Vector3(x + side * 0.47, 1.38 + 0.18 * cos(i), z - 0.15),
				0.18, STEEL if i % 2 == 0 else RUST, true)
			metal.rod(Vector3(side * 2.79, 0.23, z), Vector3(side * 2.79, 0.32, z + 0.02), 0.11, BRASS)
		metal.wire(Vector3(side * 2.14, 0.67, -2.93), Vector3(side * 2.28, 0.79, 1.45))
	for i in 5:
		metal.box(Vector3((i - 2.0) * 0.33, -0.51, 3.91), Vector3(0.13, 0.13, 0.08), STEEL)
	var glass := Metal.new(_eye_paint)
	for index in EYES.size():
		var center: Vector3 = EYES[index]
		var radius: float = EYE_SIZE[index]
		metal.rod(center - Vector3.BACK * 0.30, center + Vector3.BACK * 0.085, radius * 1.36, BLACK)
		metal.gear(center + Vector3.BACK * 0.12, Vector3.BACK, radius * 1.11, 0.13, 10, RUST)
		glass.shell(center + Vector3.BACK * 0.20, Vector3(1.88, 1.88, 0.63) * radius, Color.WHITE)
	metal.attach(_body, "Charpente")
	glass.attach(_body, "Quatre lentilles")


func _build_cannon() -> void:
	_cannon.name = "Affût"
	_cannon.position = CANNON_PIVOT
	_body.add_child(_cannon)
	_cannon.add_child(_barrel)
	var mount := Metal.new(_steel)
	mount.gear(Vector3(0, 1.19, CANNON_PIVOT.z), Vector3.UP, 1.24, 0.28, 16, RUST)
	mount.rod(Vector3(0, 0.98, CANNON_PIVOT.z), CANNON_PIVOT, 1.05, BLACK)
	mount.attach(_body, "Couronne de tourelle")
	var metal := Metal.new(_steel)
	var energy := Metal.new(_coil_paint)
	metal.shell(Vector3(0, 0.06, -0.25), Vector3(2.25, 1.42, 2.36), EDGE)
	metal.rod(Vector3(0, 0, 0.70), Vector3(0, 0, -4.42), 0.55, BLACK)
	metal.rod(Vector3(0, 0, 0.29), Vector3(0, 0, -2.19), 0.70, CARBON)
	for i in 5:
		var z := -1.14 - i * 0.53
		energy.rod(Vector3(0, 0, z + 0.13), Vector3(0, 0, z - 0.13), 0.657, Color.WHITE)
		metal.rod(Vector3(0, 0, z + 0.20), Vector3(0, 0, z + 0.11), 0.74, EDGE)
	for side in [-1.0, 1.0]:
		metal.box(Vector3(side * 0.68, 0.12, -1.20), Vector3(0.17, 0.37, 2.63), EDGE)
		metal.rod(Vector3(side * 0.97, -0.13, 0.55), Vector3(side * 0.62, -0.32, -2.56), 0.14, BRASS)
	metal.gear(Vector3(0, 0, -3.91), Vector3.FORWARD, 0.82, 0.67, 12, EDGE)
	metal.rod(Vector3(0, 0, -3.91), Vector3(0, 0, -4.55), 0.76, CARBON)
	# Le tube sombre reste creusé en façade, autour du noyau incandescent.
	metal.rim(Vector3(0, 0, -4.56), 0.76, 0.46, 0.12, STEEL)
	energy.rod(Vector3(0, 0, -4.50), Vector3(0, 0, -4.523), 0.39, Color.WHITE)
	metal.attach(_barrel, "Canon dorsal")
	energy.attach(_barrel, "Bobines laser")


func _build_leg(side: float, index: int) -> void:
	var leg := Leg.new()
	leg.side = side
	leg.index = index
	var upper := Metal.new(_steel)
	var lower := Metal.new(_steel)
	for rail in [-1.0, 1.0]:
		upper.box(Vector3(rail * 0.28, 0, -0.52), Vector3(0.22, 0.48, 0.99), CARBON)
		upper.box(Vector3(rail * 0.28, 0.24, -0.52), Vector3(0.31, 0.10, 0.99), EDGE)
		lower.box(Vector3(rail * 0.17, 0, -0.52), Vector3(0.18, 0.31, 0.82), CARBON)
		lower.box(Vector3(rail * 0.17, 0.15, -0.50), Vector3(0.24, 0.07, 0.79), EDGE)
		upper.rod(Vector3(rail * 0.41, -0.13, -0.08), Vector3(rail * 0.36, 0.09, -0.82), 0.063, STEEL)
		lower.rod(Vector3(rail * 0.29, 0.06, -0.13), Vector3(rail * 0.13, 0.04, -0.87), 0.045, BRASS)
	upper.gear(Vector3.ZERO, Vector3.RIGHT, 0.41, 0.86, 10, RUST)
	lower.gear(Vector3.ZERO, Vector3.RIGHT, 0.36, 0.68, 10, EDGE)
	for i in 3:
		var z := -0.20 - i * 0.23
		upper.box(Vector3(0, 0.02, z), Vector3(0.61, 0.45, 0.10), RUST)
		lower.box(Vector3(0, -0.01, z - 0.06), Vector3(0.34, 0.30, 0.08), STEEL)
		if i != 1:
			lower.rod(Vector3(0, 0.09, z), Vector3(0, 0.37, z + 0.06), 0.12, RUST, true)
	lower.rod(Vector3(0, 0.02, -0.83), Vector3(0, -0.02, -1.02), 0.29, STEEL, true)
	leg.upper = upper.attach(self, "Poutre %d" % _legs.size())
	leg.lower = lower.attach(self, "Tibia %d" % _legs.size())
	_legs.append(leg)


func _pose_leg(leg: Leg, phase: float, gait: float, collapse: float) -> void:
	var side := leg.side
	var index := leg.index
	var step_phase := fposmod((phase / TAU) + 0.49 * float((index + int(side > 0.0)) % 2) + 0.033 * index, 1.0)
	var recovery := smoothstep(0.0, 0.35, step_phase)
	var stride := (recovery - smoothstep(0.35, 1.0, step_phase) - 0.5) * 2.75 * gait
	var lift := sin(PI * recovery) * gait
	var hip := _body.transform * Vector3(side * (2.24 if index < 3 else 2.08), -0.29, HIP_Z[index])
	var knee: Vector3 = KNEES[index]
	knee.x = side * lerpf(knee.x, 4.02, collapse)
	knee.y = lerpf(knee.y + lift * 0.34, 0.50 + index * 0.13, collapse)
	knee.z += stride * 0.50 - 0.36 * collapse
	var toe: Vector3 = TOES[index]
	toe.x = side * (toe.x - 1.35 * collapse)
	toe.y += 0.78 * lift
	toe.z += stride - (index - 1.5) * collapse * 0.88
	leg.upper.transform = _span(hip, knee)
	leg.lower.transform = _span(knee, toe)


static func _span(start: Vector3, end: Vector3) -> Transform3D:
	var span := end - start
	var direction := span.normalized()
	var up := Vector3.RIGHT if absf(direction.y) > 0.97 else Vector3.UP
	return Transform3D(Basis.looking_at(direction, up).scaled_local(Vector3(1, 1, span.length())), start)


class Leg:
	var side: float
	var index: int
	var upper: MeshInstance3D
	var lower: MeshInstance3D


class Metal:
	static var _cube := BoxMesh.new()
	static var _sphere := SphereMesh.new()
	static var _pin := CylinderMesh.new()
	static var _point := CylinderMesh.new()
	static var _initialized := false
	var _paint: Material
	var _verts := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _colors := PackedColorArray()
	var _indices := PackedInt32Array()

	func _init(paint: Material) -> void:
		_paint = paint
		if not _initialized:
			_sphere.radial_segments = 12
			_sphere.rings = 4
			for cylinder in [_pin, _point]:
				cylinder.height = 1.0
				cylinder.top_radius = 1.0
				cylinder.bottom_radius = 1.0
				cylinder.radial_segments = 8
				cylinder.rings = 0
			_point.top_radius = 0.0
			_initialized = true

	func box(pos: Vector3, dimensions: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
		_push(_cube, pos, turn.scaled_local(dimensions), color)

	func shell(pos: Vector3, dimensions: Vector3, color: Color) -> void:
		_push(_sphere, pos, Basis.from_scale(dimensions), color)

	func rod(start: Vector3, end: Vector3, radius: float, color: Color, spike := false) -> void:
		var span := end - start
		var y := span.normalized()
		var right := Vector3.RIGHT if absf(y.x) < 0.95 else Vector3.BACK
		var z := right.cross(y).normalized()
		var x := y.cross(z)
		_push(_point if spike else _pin, (start + end) * 0.5, Basis(x * radius, span, z * radius), color)

	func gear(center: Vector3, axis: Vector3, radius: float, width: float, teeth: int, color: Color) -> void:
		rod(center - axis * width * 0.5, center + axis * width * 0.5, radius * 0.87, color)
		rod(center - axis * width * 0.60, center + axis * width * 0.60, radius * 0.43, CARBON)
		var tangent := Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT
		for i in teeth:
			var radial := tangent.rotated(axis, TAU * i / teeth)
			var tooth := Basis(axis.cross(radial), axis, radial)
			box(center + radial * radius * 0.85, Vector3(radius * 0.27, width * 0.82, radius * 0.31),
				color.lightened(0.15 if i % 3 == 0 else 0.04), tooth)

	func wire(start: Vector3, end: Vector3) -> void:
		var last := start + Vector3.UP * 0.24
		for i in range(1, 31):
			var angle := TAU * i / 5.0
			var normal := Vector3(sin(angle), cos(angle), 0)
			var next := start.lerp(end, i / 30.0) + normal * 0.24
			rod(last, next, 0.038, STEEL)
			if i % 3 == 0:
				rod(next - normal * 0.055, next + normal * 0.29 + Vector3.BACK * 0.12,
					0.058, RUST, true)
			last = next

	func rim(center: Vector3, wide: float, narrow: float, depth: float, color: Color) -> void:
		for i in 12:
			var angle := TAU * i / 12.0
			var radial := Vector3(cos(angle), sin(angle), 0)
			var turn := Basis(Vector3.BACK, angle)
			box(center + radial * (wide + narrow) * 0.5, Vector3(wide - narrow, wide * 0.53, depth), color, turn)

	func _push(source: Mesh, pos: Vector3, turn: Basis, color: Color) -> void:
		var source_data := source.surface_get_arrays(0)
		var vertices: PackedVector3Array = source_data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = source_data[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = source_data[Mesh.ARRAY_INDEX]
		var normal_orientation := turn.inverse().transposed()
		var first := _verts.size()
		for i in vertices.size():
			_verts.append(pos + turn * vertices[i])
			_normals.append((normal_orientation * normals[i]).normalized())
			_colors.append(color)
		for i in index:
			_indices.append(first + i)

	func attach(parent: Node3D, label: String) -> MeshInstance3D:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _verts
		data[Mesh.ARRAY_NORMAL] = _normals
		data[Mesh.ARRAY_COLOR] = _colors
		data[Mesh.ARRAY_INDEX] = _indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		var part := MeshInstance3D.new()
		part.name = label
		part.mesh = mesh
		part.material_override = _paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(part)
		return part
