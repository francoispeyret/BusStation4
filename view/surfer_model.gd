extends Node3D
## Le même os porte la planche et le personnage animé.

const RIDER_SCENE := preload("res://assets/surfer-rig.glb")
const RIDE_ANIMATION := &"surfeur"
const STANDING_SECONDS := 4.0
const STANDING_CLIP_SECONDS := 0.20
const BOARD_BONE := &"Planche"
const RIDER_SCALE := 1.68
# Le point bas du clip descend de 4 cm sous l’origine à cette échelle.
const RIDER_DECK_OFFSET := 0.216
const RIGHT_ARM := &"mixamorig_RightArm"
const RIGHT_HAND := &"mixamorig_RightHand"

# Les trois pièces rigides et leurs peintures sont immuables. Réutiliser les
# surfaces dessinées au chargement, en gardant un squelette par surfeur.
static var _board_mesh: ArrayMesh
static var _flag_mesh: ArrayMesh
static var _limb: CylinderMesh

var _mount := BoneAttachment3D.new()
var _rider := RIDER_SCENE.instantiate() as Node3D
var _flag := Node3D.new()
var _animation: AnimationPlayer
var _skeleton: Skeleton3D
var _animation_length := 0.0
var _right_arm := -1
var _right_hand := -1


func _init() -> void:
	name = "BriceDOsgord"
	var board_rig := Skeleton3D.new()
	board_rig.name = "SurfRig"
	board_rig.add_bone(BOARD_BONE)
	add_child(board_rig)

	_mount.name = "DeckAttachment"
	board_rig.add_child(_mount)
	_mount.bone_name = BOARD_BONE
	if not _board_mesh:
		_board_mesh = _longboard()
	var board := _piece(_mount, _board_mesh)
	board.name = "Longboard"

	_rider.name = "Rider"
	_rider.scale = Vector3.ONE * RIDER_SCALE
	# Oriente ses appuis dans la longueur de la planche, le visage vers la route.
	_rider.rotation.y = deg_to_rad(-70.0)
	_rider.position.y = RIDER_DECK_OFFSET
	_mount.add_child(_rider)

	if not _limb:
		_limb = CylinderMesh.new()
		_limb.radial_segments = 8
		_limb.top_radius = 0.41
		_limb.bottom_radius = 0.50
		_limb.height = 1.0
		_limb.material = _paint(Color("#965d3c"))
	_make_flag()
	_flag.hide()


func _ready() -> void:
	_skeleton = _rider.get_node("Armature/Skeleton3D")
	_right_arm = _skeleton.find_bone(RIGHT_ARM)
	_right_hand = _skeleton.find_bone(RIGHT_HAND)
	_animation = _rider.get_node("AnimationPlayer")
	_animation_length = _animation.get_animation(RIDE_ANIMATION).length
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_animation.play(RIDE_ANIMATION)
	pose(0.0, 0.0, 0.0, false)


func pose(time: float, throw: float, farewell: float, reduced_motion: bool) -> void:
	# La phase suit le temps de course, y compris en pause, en replay et en coop.
	var elapsed := 0.0 if reduced_motion else _ride_time(time)
	_animation.seek(elapsed, true, true)

	var raise_flag := smoothstep(0.01, 0.22, farewell)
	var wave := sin(time * 10.0) * (0.10 if reduced_motion else 0.24)
	var raise_arm := maxf(0.82 * throw, raise_flag)
	if raise_arm > 0.0:
		_raise_hand(raise_arm, wave * raise_flag)

	_flag.visible = raise_flag > 0.05
	if _flag.visible:
		_flag.position = _mount.to_local(hand_world_position())
		_flag.rotation.z = -0.24 + wave * 2.2


func _ride_time(time: float) -> float:
	# Les six dernières images du clip montrent Brice debout. On conserve
	# leur balancement pendant quatre secondes, aller et retour compris.
	var standing := _animation_length - STANDING_CLIP_SECONDS
	var phase := pingpong(time, standing + STANDING_SECONDS * 0.5)
	if phase <= standing:
		return phase
	return standing + STANDING_CLIP_SECONDS * sin(PI * (phase - standing) / STANDING_SECONDS)


func hand_world_position() -> Vector3:
	return _skeleton.to_global(_skeleton.get_bone_global_pose(_right_hand).origin)


func _raise_hand(amount: float, wave: float) -> void:
	var arm := _skeleton.get_bone_global_pose(_right_arm)
	var forearm := (_skeleton.get_bone_global_pose(_right_hand).origin - arm.origin).normalized()
	var raised := Vector3(-0.74, 0.63 + wave, 0.24).normalized()
	var lift := Quaternion.IDENTITY.slerp(Quaternion(forearm, raised), amount)
	_skeleton.set_bone_global_pose(_right_arm, Transform3D(Basis(lift) * arm.basis, arm.origin))


func _make_flag() -> void:
	_mount.add_child(_flag)
	_align_limb(_piece(_flag, _limb), Vector3.DOWN * 0.22, Vector3.UP * 1.37, 0.064)
	if not _flag_mesh:
		_flag_mesh = _cloth()
	_piece(_flag, _flag_mesh)


static func _cloth() -> ArrayMesh:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := _paint(Color("#fff6df"))
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.set_material(paint)
	for i in 8:
		var u := float(i) / 8.0
		var v := float(i + 1) / 8.0
		var a := _flag_point(u, true)
		var b := _flag_point(v, true)
		var c := _flag_point(v, false)
		var d := _flag_point(u, false)
		for vertex: Vector3 in [a, b, d, b, c, d]:
			cloth.add_vertex(vertex)
	cloth.generate_normals()
	return cloth.commit()


static func _flag_point(u: float, top: bool) -> Vector3:
	var ripple := sin(TAU * u * 1.3) * 0.18
	var sag := -0.27 * u * u
	return Vector3(u * 1.35, (1.32 if top else 0.44) + sag + ripple * 0.36, ripple)


static func _align_limb(mesh: Node3D, start: Vector3, end: Vector3, width: float) -> void:
	var axis := start - end
	var right := Vector3.FORWARD.cross(axis).normalized()
	var up := axis.normalized()
	mesh.transform = Transform3D(Basis(right * width, axis, right.cross(up) * width), (start + end) * 0.5)


static func _piece(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


static func _paint(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.80
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.30
	return paint


static func _longboard() -> ArrayMesh:
	const LONGITUDE := [-2.95, -2.76, -2.40, -1.85, -1.10, 0.0, 1.15, 1.90, 2.42, 2.73, 2.87]
	const OUTLINE := [0.02, 0.33, 0.56, 0.68, 0.77, 0.79, 0.76, 0.66, 0.53, 0.38, 0.03]
	const WIDTHS := [-1.0, -0.87, -0.49, -0.42, -0.13, -0.04, 0.04, 0.13, 0.42, 0.49, 0.87, 1.0]
	const COLOR := ["#a63c23", "#e7974e", "#f9d697", "#e6a054", "#d88b41", "#8a401f",
		"#d88b41", "#e6a054", "#f9d697", "#e7974e", "#a63c23"]
	var board := SurfaceTool.new()
	board.begin(Mesh.PRIMITIVE_TRIANGLES)
	board.set_material(_paint(Color.WHITE))
	for row in LONGITUDE.size() - 1:
		for rail in WIDTHS.size() - 1:
			var a := _deck_point(WIDTHS[rail], OUTLINE[row], LONGITUDE[row])
			var b := _deck_point(WIDTHS[rail + 1], OUTLINE[row], LONGITUDE[row])
			var c := _deck_point(WIDTHS[rail + 1], OUTLINE[row + 1], LONGITUDE[row + 1])
			var d := _deck_point(WIDTHS[rail], OUTLINE[row + 1], LONGITUDE[row + 1])
			var pigment := Color(COLOR[rail])
			if row < 2 and rail not in [0, 5, 10]:
				pigment = Color("#119797") if row == 0 else Color("#79cdb3")
			board.set_color(pigment.lightened((row % 3) * 0.024))
			for vertex: Vector3 in [a, b, d, b, c, d]:
				board.add_vertex(vertex)
		for side: float in [-1.0, 1.0]:
			var at := _deck_point(side, OUTLINE[row], LONGITUDE[row])
			var next := _deck_point(side, OUTLINE[row + 1], LONGITUDE[row + 1])
			var low := Vector3(at.x * 0.89, at.y - 0.12, at.z)
			var low_next := Vector3(next.x * 0.89, next.y - 0.12, next.z)
			board.set_color(Color("#b9512c"))
			var triangles := [at, next, low, next, low_next, low]
			if side > 0.0:
				triangles.reverse()
			for vertex: Vector3 in triangles:
				board.add_vertex(vertex)
	board.generate_normals()
	return board.commit()


static func _deck_point(width: float, outline: float, z: float) -> Vector3:
	var rocker := 0.20 * pow(absf(z) / 2.95, 4.0)
	return Vector3(width * outline, 0.13 + rocker + 0.045 * (1.0 - width * width), z)
