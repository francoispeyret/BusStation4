extends Node3D

const Gwen := preload("res://arcade/bosses/gwen.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Beacon := preload("res://view/rotating_beacon.gd")
const RoadModels := preload("res://view/road_hazard_models.gd")
const SAFETY := Color("#eea322")
const GOLD := Color("#ffc848")
const STEEL := Color("#354651")
const TRACK := Color("#252e32")
const GLASS := Color("#376278")
const SILVER := Color("#b8c5bc")
const WIDTH := 3.0 * Gwen.Road.LANE_WIDTH
const PIVOT := Vector3(2.42, 3.55, -4.92)
const TREADS := 36
const TRACK_RADIUS := 1.12
const TRACK_STRAIGHT := 1.90
const TREAD_WIDTH := 2.40
const TRACK_CENTER := Vector2((WIDTH - TREAD_WIDTH) * 0.5, 1.29)

static var _saw_mesh: Mesh
static var _eagle_mesh: Mesh
static var _trunk_mesh: Mesh

var _front := Node3D.new()
var _trailer := Node3D.new()
var _tracks: Array[MultiMesh] = []
var _logs: Array[MeshInstance3D] = []
var _beacon_mount := Node3D.new()
var _beacon: SpotLight3D
var _upper: MeshInstance3D
var _lower: MeshInstance3D
var _extension: MeshInstance3D
var _ram: MeshInstance3D
var _elbow: MeshInstance3D
var _tool := Node3D.new()
var _blade: MeshInstance3D
var _cab_glass: StandardMaterial3D
var _tracks_at := INF
var saw_point := Vector3.ZERO


func _ready() -> void:
	name = "Abatteuse"
	add_child(_front)
	add_child(_trailer)
	_trailer.position.z = Gwen.TRAILER_PIVOT_Z
	_build_cab()
	_build_log_bed()
	_add_tracks(_front, -1.12)
	_add_tracks(_trailer, 3.78)
	_build_arm()


func _build_cab() -> void:
	var shape := Shape.new()
	shape.box(Vector3(0.0, 1.88, -1.12), Vector3(WIDTH - 0.18, 0.90, 8.15), STEEL)
	shape.box(Vector3(0.0, 1.90, -5.60), Vector3(WIDTH, 1.10, 1.03), TRACK)
	shape.box(Vector3(0.0, 2.65, -4.98), Vector3(8.43, 1.13, 1.92), SAFETY)
	shape.box(Vector3(0.0, 3.57, -1.99), Vector3(6.88, 1.66, 4.37), SAFETY)
	shape.box(Vector3(0.0, 4.26, -1.99), Vector3(6.78, 0.27, 4.48), STEEL)
	shape.box(Vector3(0.0, 6.72, -1.98), Vector3(6.61, 0.35, 4.18), GOLD)
	shape.box(Vector3(0.0, 6.94, -1.98), Vector3(6.13, 0.12, 3.67), SAFETY)
	shape.box(Vector3(0.0, 2.81, 1.47), Vector3(7.84, 1.06, 2.17), STEEL)
	shape.box(Vector3(0.0, 3.38, 1.46), Vector3(8.11, 0.18, 2.23), GOLD)
	shape.box(Vector3(0.0, 1.42, 3.54), Vector3(1.95, 0.94, 1.93), STEEL)
	var glass := Shape.new()
	var low := Vector2(3.23, 4.32)
	var high := Vector2(3.01, 6.59)
	var front_z := Vector2(-4.22, -3.93)
	var rear_z := Vector2(0.24, -0.18)
	glass.quad(Vector3(-low.x, low.y, rear_z.x), Vector3(-high.x, high.y, rear_z.y),
		Vector3(high.x, high.y, rear_z.y), Vector3(low.x, low.y, rear_z.x), GLASS.lightened(0.15))
	glass.quad(Vector3(low.x, low.y, front_z.x), Vector3(high.x, high.y, front_z.y),
		Vector3(-high.x, high.y, front_z.y), Vector3(-low.x, low.y, front_z.x), GLASS)
	for side: float in [-1, 1]:
		glass.quad(Vector3(side * low.x, low.y, front_z.x), Vector3(side * low.x, low.y, rear_z.x),
			Vector3(side * high.x, high.y, rear_z.y), Vector3(side * high.x, high.y, front_z.y), GLASS)
		for ends: Vector2 in [front_z, rear_z]:
			shape.tube(Vector3(side * low.x, low.y, ends.x), Vector3(side * high.x, high.y, ends.y),
				0.18, 0.16, TRACK, 6)
		shape.tube(Vector3(side * low.x, low.y, -2.58), Vector3(side * high.x, high.y, -2.50),
			0.12, 0.12, TRACK, 6)
		shape.box(Vector3(side * TRACK_CENTER.x, 2.74, -1.24), Vector3(TREAD_WIDTH, 0.58, 6.43), SAFETY)
		shape.box(Vector3(side * TRACK_CENTER.x, 3.12, -3.24), Vector3(TREAD_WIDTH - 0.16, 0.27, 2.43), GOLD)
		for step in 3:
			shape.box(Vector3(side * (3.53 + step * 0.24), 3.64 - step * 0.31, -2.01),
				Vector3(0.70, 0.14, 1.16), STEEL)
		shape.tube(Vector3(side * 3.47, 3.68, -2.76), Vector3(side * 3.47, 5.22, -2.76),
			0.067, 0.067, GOLD, 6)
		_lamp(_front, Vector3(side * 3.90, 2.97, -5.99), Vector3(1.36, 0.33, 0.10), Color("#fff3c9"), 0.75)
	for slot in 9:
		shape.box(Vector3((slot - 4) * 0.42, 2.86, -5.96), Vector3(0.16, 0.78, 0.16), TRACK)
	_attach(_front, shape.mesh()).name = "ChassisAvant"
	_cab_glass = _ink()
	_cab_glass.emission_enabled = true
	_cab_glass.emission = Color("#ff5027")
	_cab_glass.emission_energy_multiplier = 0.0
	_attach(_front, glass.mesh(), Vector3.ZERO, _cab_glass)
	# Une bordure chaude dessine le point faible depuis l'arrière de la remorque.
	_lamp(_front, Vector3(0.0, 6.42, -0.12), Vector3(5.78, 0.095, 0.10), GOLD, 0.50)
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = TRACK
	_front.add_child(_beacon_mount)
	_beacon = Beacon.mount(_beacon_mount, Vector3(-1.83, 7.30, -1.60),
		_emissive(Color("#ff8619"), 0.68), _emissive(Color("#ffdd48"), 2.0), rubber)


func _build_log_bed() -> void:
	var shape := Shape.new()
	shape.box(Vector3(0.0, 1.24, 3.54), Vector3(WIDTH - 0.26, 0.56, 7.89), STEEL)
	shape.box(Vector3(0.0, 1.29, 7.40), Vector3(WIDTH, 0.62, 0.81), TRACK)
	for stripe in range(-4, 5):
		var x := stripe * 0.54
		shape.quad(Vector3(x - 0.19, 1.10, 7.81), Vector3(x + 0.10, 1.10, 7.81),
			Vector3(x + 0.31, 1.50, 7.81), Vector3(x + 0.02, 1.50, 7.81), SAFETY)
	for side: float in [-1, 1]:
		shape.box(Vector3(side * TRACK_CENTER.x, 2.74, 3.78), Vector3(TREAD_WIDTH, 0.56, 5.97), STEEL)
		shape.box(Vector3(side * TRACK_CENTER.x, 3.07, 3.78), Vector3(TREAD_WIDTH - 0.12, 0.16, 6.04), GOLD)
		for rack: float in [0.78, 2.64, 4.53, 6.70]:
			var start := Vector3(side * 3.15, 1.53, rack)
			var end := Vector3(side * 3.61, 4.99, rack)
			shape.tube(start, end, 0.21, 0.17, STEEL, 6)
			shape.tube(end - Vector3.UP * 0.55, end, 0.181, 0.186, GOLD, 6)
		_lamp(_trailer, Vector3(side * 4.40, 1.34, 7.84), Vector3(1.21, 0.34, 0.12), Color("#fa3a27"), 0.82)
	_attach(_trailer, shape.mesh()).name = "ChassisRemorque"
	for index in Gwen.LOG_SLOTS.size():
		var log := MeshInstance3D.new()
		log.mesh = trunk_mesh()
		log.material_override = _ink()
		log.position = Gwen.LOG_SLOTS[index]
		log.scale = Gwen.STOWED_LOG_SCALE
		log.rotation.y = 0.026 * (index % 3 - 1)
		_trailer.add_child(log)
		_logs.append(log)


func _add_tracks(parent: Node3D, center_z: float) -> void:
	var wheels := Shape.new()
	var shoe := Shape.new()
	shoe.box(Vector3.ZERO, Vector3(TREAD_WIDTH, 0.23, 0.46), TRACK.lightened(0.14))
	shoe.box(Vector3(0.0, 0.14, -0.048), Vector3(TREAD_WIDTH - 0.17, 0.11, 0.19), STEEL)
	var shoe_mesh := shoe.mesh()
	for side: float in [-1, 1]:
		for z: float in [-TRACK_STRAIGHT, -0.67, 0.67, TRACK_STRAIGHT]:
			var center := Vector3(side * TRACK_CENTER.x, TRACK_CENTER.y, center_z + z)
			var outward := Vector3.RIGHT * side
			wheels.tube(center - outward * 0.94, center + outward * 0.94, 1.00, 1.00, TRACK, 12)
			wheels.tube(center + outward * 0.93, center + outward * 1.11, 0.71, 0.64, SAFETY, 12)
			wheels.tube(center + outward * 1.09, center + outward * 1.17, 0.41, 0.37, STEEL, 9)
		var node := MultiMeshInstance3D.new()
		var tread := MultiMesh.new()
		tread.transform_format = MultiMesh.TRANSFORM_3D
		tread.mesh = shoe_mesh
		tread.instance_count = TREADS
		node.multimesh = tread
		node.material_override = _ink()
		node.position = Vector3(side * TRACK_CENTER.x, TRACK_CENTER.y, center_z)
		parent.add_child(node)
		_tracks.append(tread)
	_attach(parent, wheels.mesh())


func _animate_tracks(distance: float) -> void:
	if is_equal_approx(_tracks_at, distance):
		return
	_tracks_at = distance
	var straight := 2.0 * TRACK_STRAIGHT
	var arc := PI * TRACK_RADIUS
	var perimeter := 2.0 * (straight + arc)
	var offset := fposmod(distance, perimeter / TREADS)
	for index in TREADS:
		var path := fposmod(index * perimeter / TREADS + offset, perimeter)
		var pose := Transform3D.IDENTITY
		if path < straight:
			pose.origin = Vector3(0, TRACK_RADIUS, -TRACK_STRAIGHT + path)
		elif path < straight + arc:
			var angle := (path - straight) / TRACK_RADIUS
			pose = Transform3D(Basis(Vector3.RIGHT, angle),
				Vector3(0, TRACK_RADIUS * cos(angle), TRACK_STRAIGHT + TRACK_RADIUS * sin(angle)))
		elif path < 2.0 * straight + arc:
			pose = Transform3D(Basis(Vector3.RIGHT, PI),
				Vector3(0, -TRACK_RADIUS, TRACK_STRAIGHT - (path - straight - arc)))
		else:
			var angle := PI + (path - 2.0 * straight - arc) / TRACK_RADIUS
			pose = Transform3D(Basis(Vector3.RIGHT, angle),
				Vector3(0, TRACK_RADIUS * cos(angle), -TRACK_STRAIGHT + TRACK_RADIUS * sin(angle)))
		for tread in _tracks:
			tread.set_instance_transform(index, pose)


func _build_arm() -> void:
	var shape := Shape.new()
	shape.tube(PIVOT - Vector3.UP * 0.64, PIVOT, 1.20, 1.03, TRACK, 10)
	_attach(_front, shape.mesh())
	_upper = _member(Vector3(1.38, 1.11, 1.0), STEEL)
	_lower = _member(Vector3(1.04, 0.84, 1.0), STEEL)
	_extension = _member(Vector3(0.60, 0.58, 1.0), SILVER)
	_ram = _member(Vector3(0.32, 0.32, 1.0), GOLD)
	var hinge := Shape.new()
	hinge.tube(Vector3.LEFT * 0.83, Vector3.RIGHT * 0.83, 0.69, 0.69, GOLD, 10)
	_elbow = _attach(_front, hinge.mesh())
	_front.add_child(_tool)
	var head := Shape.new()
	head.box(Vector3(0, 0.57, -0.07), Vector3(1.34, 0.51, 0.78), SAFETY)
	head.box(Vector3(0, 0.26, -0.15), Vector3(1.62, 0.31, 0.69), TRACK)
	_attach(_tool, head.mesh())
	_blade = _attach(_tool, saw_mesh())


func _member(size: Vector3, color: Color) -> MeshInstance3D:
	var shape := Shape.new()
	shape.box(Vector3.ZERO, size, color)
	shape.box(Vector3(0.0, size.y * 0.51, 0.0), Vector3(size.x * 0.32, 0.025, size.z * 0.93), color.lightened(0.32))
	return _attach(_front, shape.mesh())


func animate(boss, tip: Vector3, time: float, distance: float, trailer_yaw: float, reduced_motion: bool) -> void:
	var crash: float = boss.crash_progress
	_front.rotation.z = -0.27 * crash
	_front.rotation.x = 0.18 * crash
	_front.position = Vector3(-0.48, -0.52, -0.42) * crash
	_trailer.rotation = Vector3(0.20 * crash, trailer_yaw - 0.73 * crash, 0.58 * crash)
	_trailer.position = Vector3(1.06 * crash, -0.70 * crash, Gwen.TRAILER_PIVOT_Z + 1.43 * crash)
	_animate_tracks(0.0 if reduced_motion or crash > 0.0 else -distance)
	_beacon_mount.visible = crash < 0.34
	Beacon.animate(_beacon, time, 1.0 - crash, reduced_motion)
	_cab_glass.emission_energy_multiplier = 0.65 * (1.0 - smoothstep(0.0, 0.15, time - boss.last_hit_at))
	for index in _logs.size():
		_logs[index].visible = index < boss.health
	var active_saw: bool = boss.arm in [Gwen.Arm.CUT, Gwen.Arm.SWEEP]
	var swing := 0.10 * sin(time * 48.0) if active_saw and not reduced_motion else 0.0
	var parked := Gwen.CAB_GUARD + Vector3(1.7, -3.5, -1.6) * crash
	var end := parked.lerp(tip, boss.arm_extension) + Vector3(0.0, swing, 0.0)
	var falling_saw: Dictionary = boss.loose_saw
	var waiting_for_release := not falling_saw.is_empty() and not falling_saw.has("origin")
	if waiting_for_release:
		var retract := smoothstep(0.0, Gwen.SAW_RELEASE_SECONDS, falling_saw.age)
		end = tip.lerp(Gwen.SAW_RELEASE, retract) + Vector3.UP * (3.4 * sin(PI * retract))
	elif boss.arm == Gwen.Arm.STUNNED and not falling_saw.is_empty():
		var retract := smoothstep(0.0, Gwen.RETRACT_SECONDS, falling_saw.age - Gwen.SAW_RELEASE_SECONDS)
		end = Gwen.SAW_RELEASE.lerp(parked, retract)
	var delta := end - PIVOT
	var hinge := PIVOT + Vector3(delta.x * 0.52, 6.1, delta.z * 0.40).normalized() * (5.75 - 0.82 * crash)
	hinge.y -= 2.0 * crash
	var extension_start := hinge.move_toward(end, 7.1)
	_place_member(_upper, PIVOT, hinge)
	_place_member(_lower, hinge, extension_start)
	_place_member(_extension, extension_start - 0.15 * (end - hinge).normalized(), end)
	_place_member(_ram, PIVOT + Vector3(-0.50, 0.35, -0.25), hinge.lerp(end, 0.18) + Vector3.LEFT * 0.13)
	_elbow.position = hinge
	_tool.position = end
	_tool.rotation = Vector3(swing, -0.17 * signf(delta.x), -swing * 0.5)
	_blade.visible = waiting_for_release or (boss.arm != Gwen.Arm.STUNNED and not falling_saw.has("origin"))
	_blade.rotation.z = (time * (46.0 if active_saw else 3.2)) if not reduced_motion else 0.0
	saw_point = _front.transform * _tool.position


static func _place_member(member: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var axis := to - from
	var length := axis.length()
	member.visible = length > 0.18
	if member.visible:
		member.transform = Transform3D(Basis.looking_at(axis) * Basis.from_scale(Vector3(1, 1, length)), (from + to) * 0.5)


static func _ink() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.roughness = 0.76
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	PaintedMesh.apply_detail(paint)
	return paint


static func _emissive(color: Color, strength: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = strength
	return paint


static func _lamp(parent: Node3D, at: Vector3, size: Vector3, color: Color, strength: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_attach(parent, mesh, at, _emissive(color, strength))


static func _attach(parent: Node3D, mesh: Mesh, at := Vector3.ZERO, paint: Material = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = _ink() if paint == null else paint
	parent.add_child(part)
	return part


static func trunk_mesh() -> Mesh:
	if _trunk_mesh == null:
		var ground_mesh := PaintedMesh.fit_to_size(RoadModels.model("tree_trunk", {}), Gwen.LOG_SIZE)
		var surface := SurfaceTool.new()
		surface.append_from(ground_mesh, 0, Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.33))
		surface.set_material(_ink())
		_trunk_mesh = surface.commit()
	return _trunk_mesh


static func saw_mesh() -> Mesh:
	if _saw_mesh == null:
		var shape := Shape.new()
		shape.tube(Vector3.FORWARD * 0.08, Vector3.BACK * 0.08, 0.86, 0.86, SILVER, 24)
		shape.tube(Vector3.FORWARD * 0.105, Vector3.BACK * 0.106, 0.29, 0.29, STEEL, 14)
		shape.tube(Vector3.FORWARD * 0.12, Vector3.BACK * 0.12, 0.13, 0.13, GOLD, 8)
		for index in 24:
			var angle := index * TAU / 24.0
			var radial := Vector3(cos(angle), sin(angle), 0.0)
			var tangent := Vector3(-radial.y, radial.x, 0.0)
			var a := radial * 0.82 - tangent * 0.095
			var b := radial * 0.86 + tangent * 0.10
			var c := radial * Gwen.SAW_RADIUS - tangent * 0.045
			for side: float in [-1, 1]:
				var depth := Vector3.BACK * side * 0.071
				shape.face(a + depth, b + depth, c + depth, SILVER.lightened(0.25))
		_saw_mesh = shape.mesh()
		_saw_mesh.surface_set_material(0, _ink())
	return _saw_mesh


static func flying_saw() -> MeshInstance3D:
	var blade := MeshInstance3D.new()
	blade.mesh = saw_mesh()
	var paint := blade.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	paint.emission_enabled = true
	paint.emission = Color("#d0dce1")
	paint.emission_energy_multiplier = 0.14
	blade.material_override = paint
	return blade


static func eagle_mesh() -> Mesh:
	if _eagle_mesh == null:
		var shape := Shape.new()
		_eagle_body(shape)
		_eagle_wing(shape, -1.0)
		_eagle_wing(shape, 1.0)
		_eagle_mesh = shape.mesh()
		_eagle_mesh.surface_set_material(0, _ink())
	return _eagle_mesh


static func pickup_marker() -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 1.15
	ring.outer_radius = 1.30
	ring.rings = 24
	ring.ring_segments = 5
	var marker := MeshInstance3D.new()
	marker.mesh = ring
	marker.position.y = -0.51
	marker.scale.y = 0.45
	marker.material_override = _emissive(Color("#f6c367"), 0.85)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return marker


static func eagle_projectile() -> Node3D:
	var node := Node3D.new()
	var body := Shape.new()
	_eagle_body(body)
	_attach(node, body.mesh())
	for side: float in [-1, 1]:
		var wing := Shape.new()
		_eagle_wing(wing, side)
		var part := _attach(node, wing.mesh())
		part.name = "LeftWing" if side < 0.0 else "RightWing"
	var streak := Shape.new()
	for side: float in [-1, 1]:
		streak.tube(Vector3(side * 0.38, -0.14, 0.31), Vector3(side * 0.51, -0.20, 2.45),
			0.054, 0.008, GOLD, 5)
	var trail := _attach(node, streak.mesh(), Vector3.ZERO, _emissive(Color("#ffdb82"), 0.72))
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _eagle_body(shape: Shape) -> void:
	shape.oval(Vector3.ZERO, Vector3(0.31, 0.27, 0.64), Color("#7d5235"), 8)
	shape.oval(Vector3(0, 0.15, -0.50), Vector3(0.24, 0.22, 0.33), Color("#f7e9c5"), 8)
	shape.tube(Vector3(0, 0.10, -0.69), Vector3(0, 0.02, -0.93), 0.13, 0.035, GOLD, 5)
	shape.quad(Vector3(-0.13, 0.02, 0.35), Vector3(0.13, 0.02, 0.35),
		Vector3(0.34, 0, 0.86), Vector3(-0.34, 0, 0.86), Color("#e2cd9e"))
	for side: float in [-1, 1]:
		shape.oval(Vector3(side * 0.19, 0.22, -0.62), Vector3(0.045, 0.048, 0.058), TRACK, 5)


static func _eagle_wing(shape: Shape, side: float) -> void:
	var shoulder := Vector3(side * 0.13, 0.035, -0.24)
	var wrist := Vector3(side * 1.15, 0.10, -0.15)
	var fold := Vector3(side * 0.64, -0.08, 0.41)
	shape.face(shoulder, wrist, fold, Color("#987049"))
	shape.face(shoulder, fold, Vector3(side * 0.15, -0.13, 0.45), Color("#845737"))
	for feather in 6:
		var s := float(feather) / 5.0
		var root := wrist.lerp(fold, s * 0.77)
		var tip := Vector3(side * (1.78 - 0.69 * s), 0.13 - 0.16 * s, -0.03 + 0.64 * s)
		shape.leaf(root, tip, 0.31 - 0.075 * s, Color("#58412f").lightened(0.2 * s))
