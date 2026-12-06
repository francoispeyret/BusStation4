extends Node3D
## Carrosseries de série, kits et peintures personnalisés du gang.

const TrafficCar := preload("res://view/traffic_car.gd")
const Road := preload("res://arcade/road.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const NEON := preload("res://view/jackie_neon.gdshader")
const PROFILES := [2, 0, 2, 1, 2]
const PROPORTIONS := [Vector2(1.52, 1.59), Vector2(1.50, 1.78),
	Vector2(1.47, 1.65), Vector2(1.48, 1.61), Vector2(1.59, 1.69)]
const PAINTS := [Color("#f93b94"), Color("#10d9d1"), Color("#ff802e"),
	Color("#8028e8"), Color("#b9ed27")]
const STRIPES := [Color("#ffe748"), Color("#ff65c5"), Color("#604ef2"),
	Color("#7df842"), Color("#36c1fb")]
const DARK := Color("#242336")
const SILVER := Color("#d8f6ff")

static var _bodies: Dictionary[int, Mesh] = {}
static var _kits: Dictionary[int, Mesh] = {}
static var _neons: Dictionary[int, Mesh] = {}
static var _rims: Dictionary[int, Mesh] = {}
static var _box := BoxMesh.new()
static var _trim: StandardMaterial3D
static var _head: StandardMaterial3D
static var _rear: StandardMaterial3D
static var _chrome: StandardMaterial3D

var outlets := PackedVector3Array()
var rear_anchor := Vector3.ZERO
var _headlight: SpotLight3D
var _wheels: Array[Node3D] = []
var _neon_paint := ShaderMaterial.new()
var _variant: int
var _wheel_radius: float


func _init(variant: int) -> void:
	_variant = variant
	var profile_index: int = PROFILES[variant]
	var profile: Array = TrafficCar.PROFILES[profile_index]
	var length: float = profile[0]
	if _bodies.is_empty():
		_trim = _paint(Color.WHITE, 0.0, 0.57)
		PaintedMesh.apply_detail(_trim)
		_head = _lamp(Color("#fff5b9"), 0.93)
		_rear = _lamp(Color("#ff365a"), 1.14)
		_chrome = _lamp(SILVER, 0.32)
		_chrome.roughness = 0.16
		_chrome.metallic = 0.76
	if not _bodies.has(profile_index):
		_bodies[profile_index] = PaintedMesh.standard(TrafficCar.new().build(profile_index),
			[TrafficCar.BODY, TrafficCar.TRIM])
	if not _kits.has(variant):
		_kits[variant] = _make_kit(variant, profile)
		_rims[variant] = _make_rim(variant)
		_neons[variant] = _make_neon(length)

	var chassis := Node3D.new()
	var proportions: Vector2 = PROPORTIONS[variant]
	var width := _kits[variant].get_aabb().size.x
	chassis.scale = Vector3(Road.LANE_WIDTH / width, proportions.x, proportions.y)
	rear_anchor = chassis.scale * Vector3(0.0, 0.68, length + 0.16)
	_wheel_radius = 0.32 * (proportions.x + proportions.y) * 0.5
	add_child(chassis)
	_headlight = preload("res://view/vehicle_lights.gd").traffic_beam(Vector3(0, float(profile[1]) - 0.20, -length - 0.18))
	chassis.add_child(_headlight)
	var body := _part(chassis, _bodies[profile_index])
	var paint := _paint(PAINTS[variant], 0.25, 0.41)
	PaintedMesh.apply_detail(paint)
	body.set_surface_override_material(TrafficCar.BODY, paint)
	body.set_surface_override_material(TrafficCar.TRIM, _trim)
	body.set_surface_override_material(TrafficCar.HEADLIGHTS, _head)
	body.set_surface_override_material(TrafficCar.TAILLIGHTS, _rear)
	body.set_surface_override_material(TrafficCar.LEFT_INDICATOR, _rear)
	body.set_surface_override_material(TrafficCar.RIGHT_INDICATOR, _rear)
	_part(chassis, _kits[variant])

	for side: float in [-1.0, 1.0]:
		for z: float in [0.58 - length, length - 0.58]:
			var wheel := _part(chassis, _rims[variant], false)
			wheel.position = Vector3(0.879 * side, 0.32, z)
			wheel.rotation.y = PI if side < 0 else 0.0
			_wheels.append(wheel)
	for x in _pipe_positions(variant):
		outlets.append(chassis.scale * Vector3(x, 0.28, length + 0.21))
	var neon := _part(chassis, _neons[variant], false)
	_neon_paint.shader = NEON
	neon.material_override = _neon_paint


func animate(time: float, odometer: float, controlled: bool, reduced_motion: bool, lamp_level := 0.0) -> void:
	_headlight.light_energy = 3.8 * lamp_level
	_headlight.visible = lamp_level > 0.01
	var phase := 0.13 * _variant + (0.0 if reduced_motion else time * 0.44)
	_neon_paint.set_shader_parameter("phase", fposmod(phase, 1.0))
	_neon_paint.set_shader_parameter("gain", 1.12 if controlled else 0.84)
	var spin := fposmod(odometer / _wheel_radius, TAU) if not reduced_motion else 0.0
	for wheel in _wheels:
		wheel.rotation.x = spin


static func _make_kit(variant: int, profile: Array) -> Mesh:
	var length: float = profile[0]
	var belt: float = profile[1]
	var wing_height: float = profile[2] + 0.08 + 0.065 * variant
	var primary: Color = PAINTS[variant]
	var accent: Color = STRIPES[variant]
	var kit := _surface(_paint(Color.WHITE, 0.18, 0.48))
	var trim := _surface(_chrome)
	var roof_length: float = profile[6] - profile[5]
	var roof_center: float = 0.5 * (profile[5] + profile[6])
	_box_at(kit, Vector3(-0.15, profile[2] + 0.012, roof_center),
		Vector3(0.20, 0.018, roof_length - 0.09), accent)
	_box_at(kit, Vector3(0.02, profile[2] + 0.012, roof_center),
		Vector3(0.062, 0.018, roof_length - 0.09), primary.lightened(0.62))
	for side: float in [-1.0, 1.0]:
		_box_at(kit, Vector3(side * 0.82, 0.36, 0), Vector3(0.17, 0.22, 2.0), DARK)
		_box_at(kit, Vector3(side * 0.90, 0.37, 0), Vector3(0.038, 0.072, 1.97), accent)
		for stripe in 3 + variant % 2:
			var z := -0.78 + stripe * 0.45
			var width := 0.61 - 0.09 * stripe
			var paint := accent if stripe % 2 == 0 else primary.lightened(0.45)
			_box_at(kit, Vector3(side * 0.833, belt - 0.13, z), Vector3(0.047, 0.133, width),
				paint, Basis(Vector3.RIGHT, -0.27 - 0.13 * stripe))
		var pillar := wing_height - belt
		_box_at(kit, Vector3(side * 0.61, belt + pillar * 0.49, length - 0.25),
			Vector3(0.14, pillar, 0.19), DARK, Basis(Vector3.RIGHT, -0.19))
		_box_at(kit, Vector3(side * (1.01 + 0.035 * variant), wing_height, length - 0.10),
			Vector3(0.075, 0.26, 0.67), accent, Basis(Vector3.RIGHT, -0.21))
		_box_at(kit, Vector3(side * 0.48, belt * 0.58, length + 0.069),
			Vector3(0.47, 0.12, 0.095), accent)
		if variant % 2 == 0:
			_box_at(kit, Vector3(side * 0.33, belt + 0.02, -length + 0.50),
				Vector3(0.19, 0.08, 0.58), DARK)
	_box_at(kit, Vector3(0.0, 0.37, length - 0.04), Vector3(1.83, 0.145, 0.33), DARK)
	_box_at(kit, Vector3(0.0, 0.31, 0.08 - length), Vector3(1.83, 0.12, 0.36), accent)
	_box_at(kit, Vector3(0.0, wing_height, length - 0.13),
		Vector3(2.07 + 0.07 * variant, 0.14, 0.60), primary, Basis(Vector3.RIGHT, -0.18))
	_box_at(kit, Vector3(0.0, wing_height + 0.069, length + 0.077),
		Vector3(2.07 + 0.07 * variant, 0.041, 0.12), accent, Basis(Vector3.RIGHT, -0.18))
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.114
	pipe.bottom_radius = 0.094
	pipe.height = 0.34
	pipe.radial_segments = 12
	pipe.rings = 0
	var edge := _ring(0.078, 0.118, 12)
	var turn := Basis(Vector3.RIGHT, PI / 2.0)
	for x in _pipe_positions(variant):
		_append(trim, pipe, Transform3D(turn, Vector3(x, 0.28, length + 0.03)), SILVER)
		_append(trim, edge, Transform3D(turn, Vector3(x, 0.28, length + 0.206)), SILVER)
		_box_at(kit, Vector3(x, 0.28, length + 0.212), Vector3(0.136, 0.118, 0.013), DARK)
	var mesh := kit.commit()
	trim.commit(mesh)
	return PaintedMesh.standard(mesh, [0])


static func _make_rim(variant: int) -> ArrayMesh:
	var spokes := 5 + variant % 3
	var surface := _surface(_chrome)
	var turn := Basis(Vector3.BACK, -PI / 2.0)
	_append(surface, _ring(0.204, 0.263, 16), Transform3D(turn, Vector3(0.031, 0, 0)), SILVER)
	for i in spokes:
		var angle := TAU * i / spokes
		var spoke := Basis(Vector3.RIGHT, angle)
		_box_at(surface, Vector3(0.025, 0, 0) + spoke * Vector3.UP * 0.132,
			Vector3(0.046, 0.202, 0.045 + 0.009 * (variant % 2)), SILVER, spoke)
	_box_at(surface, Vector3(0.049, 0, 0), Vector3(0.041, 0.14, 0.14), STRIPES[variant])
	return surface.commit()


static func _make_neon(length: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around: Array[Vector2] = [Vector2(-1, -0.88), Vector2(-0.83, -1), Vector2(0.83, -1),
		Vector2(1, -0.88), Vector2(1, 0.88), Vector2(0.83, 1), Vector2(-0.83, 1), Vector2(-1, 0.88)]
	var metres := PackedFloat32Array([0.0])
	for i in around.size():
		var edge := (around[(i + 1) % around.size()] - around[i]) * Vector2(0.98, length)
		metres.append(metres[i] + edge.length())
	for i in around.size():
		var a := around[i]
		var b := around[(i + 1) % around.size()]
		var near_a := Vector3(a.x * 0.62, 0.187, a.y * (length - 0.43))
		var near_b := Vector3(b.x * 0.62, 0.187, b.y * (length - 0.43))
		var far_a := Vector3(a.x * 1.44, 0.044, a.y * (length + 0.68))
		var far_b := Vector3(b.x * 1.44, 0.044, b.y * (length + 0.68))
		var u := metres[i] / metres[-1]
		var next := metres[i + 1] / metres[-1]
		for corner in [[near_a, Vector2(u, 0)], [near_b, Vector2(next, 0)], [far_b, Vector2(next, 1)],
				[near_a, Vector2(u, 0)], [far_b, Vector2(next, 1)], [far_a, Vector2(u, 1)]]:
			surface.set_uv(corner[1])
			surface.add_vertex(corner[0])
	return surface.commit()


static func _pipe_positions(variant: int) -> Array[float]:
	return [-0.62, 0.62] if variant % 2 == 0 else [0.64]


static func _ring(inner: float, outer: float, segments: int) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = segments
	ring.ring_segments = 6
	return ring


static func _box_at(surface: SurfaceTool, center: Vector3, size: Vector3, color: Color,
		turn := Basis.IDENTITY) -> void:
	_append(surface, _box, Transform3D(turn.scaled_local(size), center), color)


static func _append(surface: SurfaceTool, geometry: PrimitiveMesh, pose: Transform3D, color: Color) -> void:
	var data := geometry.get_mesh_arrays()
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var normal_transform := pose.basis.inverse().transposed()
	surface.set_color(color)
	for i: int in data[Mesh.ARRAY_INDEX]:
		surface.set_normal((normal_transform * normals[i]).normalized())
		surface.add_vertex(pose * vertices[i])


static func _surface(material: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


static func _paint(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material


static func _lamp(color: Color, energy: float) -> StandardMaterial3D:
	var material := _paint(color, 0.0, 0.32)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _part(parent: Node3D, mesh: Mesh, shadow := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	if not shadow:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
