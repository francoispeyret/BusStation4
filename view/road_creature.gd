extends MeshInstance3D
## Les animaux s’animent sur place et bondissent à la verticale au contact.

const Hazards := preload("res://arcade/road_hazards.gd")
const Legs := preload("res://view/biomes/wildlife_legs.gd")
const SCENES := {
	"duck": preload("res://assets/road_creatures/duck.glb"),
	"red_fox": preload("res://assets/road_creatures/red_fox.glb"),
	"sand_fox": preload("res://assets/road_creatures/sand_fox.glb"),
	"white_fox": preload("res://assets/road_creatures/white_fox.glb"),
	"tuna": preload("res://assets/road_creatures/tuna.glb"),
}
static var _paint: ShaderMaterial
static var _meshes: Dictionary[String, Mesh] = {}

var rig: Skeleton3D
var _feet: Legs
var _kind: String
var _rest: Vector3


static func model(kind: String) -> Mesh:
	if not _meshes.has(kind):
		var source: Node3D = SCENES[kind].instantiate()
		_meshes[kind] = source.get_node("Rig/Skeleton3D/Body").mesh
		source.free()
	return _meshes[kind]


func _init(kind: String) -> void:
	_kind = kind
	# RoadView positionne directement le MeshInstance3D de chaque obstacle.
	# Conserver son skin et lui rattacher le squelette individuel du GLB.
	var source: Node3D = SCENES[kind].instantiate()
	rig = source.get_node("Rig/Skeleton3D")
	var body: MeshInstance3D = rig.get_node("Body")
	mesh = body.mesh
	# Mettre à l’échelle le maillage et son squelette ensemble, appuis et foulées compris.
	scale = Hazards.visual_size(kind) / mesh.get_aabb().size
	skin = body.skin
	body.free()
	rig.get_parent().remove_child(rig)
	source.free()
	add_child(rig)
	skeleton = get_path_to(rig)
	_rest = rig.get_bone_rest(0).origin
	_feet = Legs.new(rig, kind)
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/passenger.gdshader")
		_paint.set_shader_parameter(&"daylight_fill", 0.28)
	material_override = _paint


func animate(time: float, id: int, distance: float, yaw: float, reduced_motion: bool) -> void:
	if reduced_motion:
		rig.reset_bone_poses()
		return
	var t := time + 0.73 * (id % 31)
	var alert := 1.0 - smoothstep(13.0, 46.0, distance)
	# Le museau pointe vers -Z et les deux sens de traversée sont possibles.
	var side := signf(yaw)
	if _kind == "tuna":
		_tuna(t, alert)
	elif _kind == "duck":
		_duck(t, alert, side)
	else:
		_fox(t, alert, side)
	var blink := smoothstep(0.984, 1.0, cos(2.6 * t))
	var eye := Vector3(1.0, 1.0 - 0.94 * blink, 1.0)
	rig.set_bone_pose_scale(rig.find_bone(&"EyeL"), eye)
	rig.set_bone_pose_scale(rig.find_bone(&"EyeR"), eye)


func _rotate(bone: StringName, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	rig.set_bone_pose_rotation(rig.find_bone(bone), Quaternion.from_euler(Vector3(pitch, yaw, roll)))


func startle(progress: float) -> void:
	# La pose de veille est recalculée par animate() avant chaque sursaut.
	var leap := 4.0 * progress * (1.0 - progress)
	position.y += 4.25 * leap
	var beat := sin(5.0 * PI * progress)
	if _kind == "duck":
		_react(&"Jaw", -0.42 * leap)
		for s: float in [-1, 1]:
			_react(&"WingL" if s < 0 else &"WingR", -(0.64 + 0.41 * beat) * leap, 0.25 * s * leap)
	elif _kind == "tuna":
		_react(&"Tail", -0.24 * leap, 0.46 * beat * leap)
		_react(&"Tip", 0.0, 0.57 * sin(5.0 * PI * progress - 0.8) * leap)
	else:
		_react(&"Tail", 0.67 * leap, 0.28 * beat * leap)
		_react(&"EarL", -0.44 * leap)
		_react(&"EarR", -0.44 * leap)


func _react(bone: StringName, pitch: float, yaw := 0.0) -> void:
	var index := rig.find_bone(bone)
	var delta := Quaternion.from_euler(Vector3(pitch, yaw, 0.0))
	rig.set_bone_pose_rotation(index, rig.get_bone_pose_rotation(index) * delta)


func _fox(t: float, alert: float, side: float) -> void:
	# Le fennec est plus vif, le renard polaire plus posé.
	var rate := 1.22 if _kind == "sand_fox" else (0.78 if _kind == "white_fox" else 1.0)
	var beat := t * rate
	var sniff := smoothstep(0.05, 0.9, sin(beat * 2.7)) * (1.0 - alert)
	var listen := 0.165 * alert + 0.055 * sin(beat * 2.1)
	var lift := smoothstep(-0.15, 0.72, cos(beat * 3.1)) * alert
	rig.set_bone_pose_position(0, _rest + Vector3(-side * lift * 0.035, -0.024 * sniff - 0.012 * lift, 0))
	_feet.plant_on_road(side, lift * 0.105)
	_rotate(&"Neck", 0.025 * alert - 0.19 * sniff, -side * listen * 0.55)
	_rotate(&"Head", -0.11 * sniff + 0.052 * sin(beat * 6.3), -side * listen, side * 0.10 * cos(beat * 2.1))
	var wag := beat * 3.65
	_rotate(&"Tail", 0.068 * sin(wag) - 0.024 * alert, 0.15 * sin(wag * 0.72))
	_rotate(&"Tip", 0.105 * sin(wag - 0.84), 0.18 * sin(wag * 0.72 - 0.88))
	for s: float in [-1, 1]:
		var twitch := smoothstep(0.74, 1.0, sin(beat * 4.3 + s))
		_rotate(&"EarL" if s < 0 else &"EarR", 0.24 * twitch, -s * 0.16 * alert, s * (0.09 - 0.23 * twitch))


func _duck(t: float, alert: float, side: float) -> void:
	var sway := sin(4.3 * t)
	var quack := smoothstep(-0.08, 0.8, sin(9.2 * t)) * (0.3 + 0.7 * alert)
	var flap := (0.5 + 0.5 * cos(11.0 * t)) * (0.12 + 0.88 * alert)
	rig.set_bone_pose_position(0, _rest + Vector3(0.045 * sway, -0.024 * absf(sway), 0))
	_feet.plant_on_road(-signf(sway), 0.074 * sway * sway)
	_rotate(&"Neck", 0.065 * cos(4.3 * t), -side * 0.12 * alert)
	_rotate(&"Head", 0.075 * quack - 0.05 * sway, 0.09 * sway - side * 0.24 * alert, 0.055 * sway)
	_rotate(&"Jaw", -0.24 * quack)
	_rotate(&"Tail", -0.12 * sin(6.7 * t), 0.18 * cos(8.6 * t))
	for s: float in [-1, 1]:
		_rotate(&"WingL" if s < 0 else &"WingR", -0.26 * flap, s * 0.15 * flap)
		_rotate(&"WristL" if s < 0 else &"WristR", -0.16 * flap, s * 0.11 * flap)


func _tuna(t: float, alert: float) -> void:
	var wave := 8.6 * t
	var effort := 0.30 + 0.35 * alert + 0.35 * smoothstep(0.1, 0.86, sin(t * 3.2))
	var gulp := 0.5 + 0.5 * cos(t * 5.3)
	_rotate(&"Head", 0.05 * gulp, -0.13 * sin(wave) * effort)
	_rotate(&"Jaw", -0.14 * gulp)
	_rotate(&"Tail", -0.04 * effort, 0.29 * sin(wave - 1.4) * effort)
	_rotate(&"Tip", 0.0, 0.36 * sin(wave - 2.32) * effort)
	_rotate(&"Dorsal", 0.21 * gulp)
	for s: float in [-1, 1]:
		var fan := 0.5 + 0.5 * sin(wave + s)
		_rotate(&"FinL" if s < 0 else &"FinR", 0.0, s * 0.062 * fan, s * 0.38 * fan * effort)
		_rotate(&"GillL" if s < 0 else &"GillR", 0.0, s * 0.12 * (1.0 - gulp))
