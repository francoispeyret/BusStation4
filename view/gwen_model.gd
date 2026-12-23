extends Node3D
## Assemblage de l'abatteuse importée et animation à partir du temps de course.

const Gwen := preload("res://arcade/bosses/gwen.gd")
const Arm := preload("res://view/gwen_arm.gd")
const SCENE := preload("res://assets/gwen.glb")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Beacon := preload("res://view/rotating_beacon.gd")
const GOLD := Color("#ffc848")
const TRACK := Color("#252e32")
const TREADS := 36
const TRACK_RADIUS := 1.12
const TRACK_STRAIGHT := 1.90

static var _saw_mesh: Mesh
static var _eagle_mesh: Mesh

var _front: Node3D
var _trailer: Node3D
var _arm: Arm
var _tracks := MultiMesh.new()
var _rollers: Array[MeshInstance3D] = []
var _logs: Array[MeshInstance3D] = []
var _straps: Array[Node3D] = []
var _beacon_mount: Node3D
var _beacon := SpotLight3D.new()
var _cab_glass: ShaderMaterial
var _tracks_at := INF
var saw_point := Vector3.ZERO


func _ready() -> void:
	name = "Abatteuse"
	var scene := SCENE.instantiate()
	add_child(scene)
	_front = scene.get_node("Gwen/Tracteur")
	_trailer = scene.get_node("Gwen/Remorque")
	_arm = Arm.new(_front)
	var glass: MeshInstance3D = _front.get_node("Verre_teinte_vide")
	_cab_glass = glass.mesh.surface_get_material(0).duplicate()
	glass.material_override = _cab_glass
	_beacon_mount = _front.get_node("Gyrophare")
	_front.add_child(_beacon)
	_beacon.position = _beacon_mount.position + Vector3.UP * 0.75
	_beacon.rotation_degrees.x = -34.0
	_beacon.light_color = Color("#ffcf49")
	_beacon.spot_range = 22.0
	_beacon.spot_angle = 34.0
	for i in Gwen.LOG_SLOTS.size():
		var log: MeshInstance3D = _trailer.get_node("Berceau/LOG_SLOT_%02d/Billon_%02d" % [i, i + 1])
		_logs.append(log)
	for i in [1, 2]:
		_straps.append(_trailer.get_node("Berceau/Sangle_%d" % i))
	_build_tracks(scene)


func _build_tracks(scene: Node) -> void:
	# La trajectoire locale des 36 patins est commune aux quatre trains.
	_tracks.transform_format = MultiMesh.TRANSFORM_3D
	_tracks.use_colors = true
	_tracks.mesh = _front.get_node("Train_AV_G/Patin_AV_G_01").mesh
	_tracks.instance_count = TREADS
	for i in TREADS:
		_tracks.set_instance_color(i, Color.WHITE if i % 5 == 1 else Color(0.73, 0.73, 0.79))
	for train: Node3D in scene.find_children("Train_*", "Node3D"):
		for part in train.get_children():
			if part.name.begins_with("Patin_"):
				part.free()
			elif part.name.begins_with("Galet_"):
				_rollers.append(part)
		var belt := MultiMeshInstance3D.new()
		belt.multimesh = _tracks
		train.add_child(belt)
	_animate_tracks(0.0)


func _animate_tracks(distance: float) -> void:
	if distance == _tracks_at:
		return
	_tracks_at = distance
	var straight := 2.0 * TRACK_STRAIGHT
	var arc := PI * TRACK_RADIUS
	var perimeter := 2.0 * (straight + arc)
	for i in TREADS:
		var path := fposmod(distance + i * perimeter / TREADS, perimeter)
		var pose := Transform3D.IDENTITY
		if path < straight:
			pose.origin = Vector3(0, TRACK_RADIUS, TRACK_STRAIGHT - path)
		elif path < straight + arc:
			var angle := (path - straight) / TRACK_RADIUS
			pose = Transform3D(Basis(Vector3.LEFT, angle), Vector3(0, TRACK_RADIUS * cos(angle), -TRACK_STRAIGHT - TRACK_RADIUS * sin(angle)))
		elif path < 2.0 * straight + arc:
			pose = Transform3D(Basis(Vector3.LEFT, PI), Vector3(0, -TRACK_RADIUS, path - straight - arc - TRACK_STRAIGHT))
		else:
			var angle := (path - 2.0 * straight - arc) / TRACK_RADIUS
			pose = Transform3D(Basis(Vector3.LEFT, PI + angle), Vector3(0, -TRACK_RADIUS * cos(angle), TRACK_STRAIGHT + TRACK_RADIUS * sin(angle)))
		_tracks.set_instance_transform(i, pose)
	for wheel in _rollers:
		var radius := wheel.mesh.get_aabb().size.y * 0.5
		var side := Basis(Vector3.UP, PI) if wheel.get_parent().position.x < 0.0 else Basis.IDENTITY
		wheel.basis = Basis(Vector3.LEFT, fposmod(distance / radius, TAU)) * side


func animate(boss: Gwen, tip: Vector3, time: float, distance: float, trailer_yaw: float, reduced_motion: bool) -> void:
	var crash := boss.crash_progress
	# Le train arrière suit le virage puis franchit les troncs après la cabine.
	var elapsed := boss.exit_progress * boss.outro_seconds
	var lift := 0.0
	var bounce := 0.0
	if not boss.active and not reduced_motion:
		for marker: Vector2 in Gwen.EXIT_TREES:
			var age := elapsed - marker.x
			lift += sin(PI * clampf(age / 0.31, 0.0, 1.0))
			bounce += sin(PI * clampf((age - 0.40) / 0.37, 0.0, 1.0))
	_front.rotation = Vector3(0.064 * lift, 0, -0.043 * signf(boss.lane) * lift)
	_front.position.y = 0.30 * lift
	_trailer.rotation = Vector3(-0.072 * bounce, trailer_yaw, 0.055 * signf(boss.lane) * bounce)
	_trailer.position = Vector3(0, 0.21 * bounce, Gwen.TRAILER_PIVOT_Z)
	_animate_tracks(0.0 if reduced_motion else distance)
	_beacon.visible = crash < 1.0
	Beacon.animate(_beacon, time, 1.0 - crash, reduced_motion)
	_beacon_mount.rotation.y = _beacon.rotation.y
	_cab_glass.set_shader_parameter(&"impact", 0.65 * (1.0 - smoothstep(0.0, 0.15, time - boss.last_hit_at)))
	for i in _logs.size():
		_logs[i].visible = i < boss.health
	# Les sangles se libèrent dès que le billon du sommet part.
	var release := 0.0
	if boss.health < _logs.size():
		release = 1.0 if reduced_motion or boss.health + boss.drops.size() < boss.max_health else smoothstep(0.0, 0.24, boss.drops.front().age)
	for strap in _straps:
		strap.visible = release < 1.0
		strap.scale.y = maxf(0.01, 1.0 - release)
	saw_point = _front.transform * _arm.pose(boss, tip, time, reduced_motion)


func stowed_log(index: int) -> MeshInstance3D:
	return _logs[index]


static func saw_mesh() -> Mesh:
	if _saw_mesh == null:
		# La même lame passe de la tête de coupe au projectile. Les sorts tournent sur Z.
		var scene := SCENE.instantiate()
		var blade: MeshInstance3D = scene.get_node("Gwen/Tracteur").get_node(Arm.BLADE_PATH)
		var pose := Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE * Arm.CONTACT_SCALE)
		var surface := SurfaceTool.new()
		surface.append_from(blade.mesh, 0, Transform3D(pose, Vector3.ZERO))
		surface.set_material(blade.mesh.surface_get_material(0))
		_saw_mesh = surface.commit()
		scene.free()
	return _saw_mesh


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


static func _attach(parent: Node3D, mesh: Mesh, at := Vector3.ZERO, paint: Material = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = _ink() if paint == null else paint
	parent.add_child(part)
	return part


static func flying_saw() -> MeshInstance3D:
	var blade := MeshInstance3D.new()
	blade.mesh = saw_mesh()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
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
