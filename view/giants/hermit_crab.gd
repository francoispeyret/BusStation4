extends Node3D
## La racine porte la coquille, le phare et les six pattes d’appui.
## Le regard, les antennes, la grande pince et le faisceau suivent le temps de course.

const Body := preload("res://assets/giants/hermit_crab.glb")
const Ripples := preload("res://view/giants/turtle_water.gd")
const WATERLINE := 2.2
const CYCLE := 12.0
const BEACON_PERIOD := 6.0
# Centres des pattes au passage de la surface, dans le repère du modèle.
const FEET := [Vector2(-8.6, 11.0), Vector2(-1.9, 12.3), Vector2(6.3, 11.4),
	Vector2(-10.7, -7.8), Vector2(-1.9, -12.2), Vector2(6.3, -11.4)]

static var _shell: ShaderMaterial
static var _foam: PlaneMesh
static var _light: QuadMesh

var _rig: Skeleton3D
var _arm: int
var _pincer: int
var _eyes := PackedInt32Array()
var _feelers := PackedInt32Array()
var _water := Ripples.new()
var _beacon := MeshInstance3D.new()


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_arm = _rig.find_bone("Arm")
	_pincer = _rig.find_bone("Pincer")
	for side: String in ["Near", "Far"]:
		_eyes.append(_rig.find_bone("Eye" + side))
		_feelers.append(_rig.find_bone("Feeler" + side))
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _shell:
		var paint := body.get_active_material(0) as StandardMaterial3D
		_shell = ShaderMaterial.new()
		_shell.shader = preload("res://view/giants/cat.gdshader")
		_shell.set_shader_parameter(&"albedo_texture", paint.albedo_texture)
		_shell.set_shader_parameter(&"edge_color", Color("#ffdf82", 0.52))
		_light = QuadMesh.new()
		_light.material = ShaderMaterial.new()
		_light.material.shader = preload("res://view/giants/hermit_beacon.gdshader")
		_foam = PlaneMesh.new()
		_foam.size = Vector2(9, 9)
		_foam.subdivide_depth = 15
		_foam.subdivide_width = 15
		_foam.material = ShaderMaterial.new()
		_foam.material.shader = preload("res://view/giants/hermit_foam.gdshader")
	body.material_override = _shell
	body.extra_cull_margin = 48.0
	_beacon.name = "Phare"
	_beacon.mesh = _light
	_beacon.position = Vector3(4.7, 27.1, -1.92)
	_beacon.extra_cull_margin = 60.0
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)
	_add_surf()
	sample(0.0, false)


func _add_surf() -> void:
	var foam := MultiMeshInstance3D.new()
	foam.name = "Écume"
	foam.multimesh = MultiMesh.new()
	foam.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	foam.multimesh.mesh = _foam
	foam.multimesh.instance_count = FEET.size()
	for i in FEET.size():
		var p: Vector2 = FEET[i]
		foam.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, WATERLINE + 0.06, p.y)))
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.extra_cull_margin = 48.0
	add_child(foam)
	add_child(_water)
	# Repères sur les deux doigts. Figés au lâcher, ils laissent les gouttes
	# tomber à la verticale même quand le poignet se replie.
	var rest := _rig.get_bone_rest(_arm) * _rig.get_bone_rest(_pincer)
	for i in 12:
		var t := 3.2 + i * 0.39
		_pose(t)
		var pose := _rig.get_bone_pose(_arm) * _rig.get_bone_pose(_pincer)
		var tip := Vector3(19.25, 0.40, 8.50) if i % 2 else Vector3(22.02, 1.44, 8.60)
		_water.add_drop(t, pose * (rest.affine_inverse() * tip))
	_water.prepare()


func sample(seconds: float, reduced_motion: bool) -> void:
	var t := 0.0 if reduced_motion else fposmod(seconds, CYCLE)
	_beacon.rotation.y = TAU * t / BEACON_PERIOD
	_pose(t)
	_water.visible = not reduced_motion
	if not reduced_motion:
		_water.sample(t, WATERLINE)


func _pose(t: float) -> void:
	for i in 2:
		var phase := t - 0.25 * i
		var look := smoothstep(0.6, 3.2, phase) * (1.0 - smoothstep(7.5, 10.1, phase))
		_rig.set_bone_pose_rotation(_eyes[i], Quaternion(Vector3.RIGHT, 0.21 * look)
			* Quaternion(Vector3.BACK, -0.18 * look))
		var wave := smoothstep(1.0, 2.6, phase) * (1.0 - smoothstep(6.8, 9.0, phase))
		_rig.set_bone_pose_rotation(_feelers[i], Quaternion(Vector3.BACK, wave * (0.25 + 0.13 * sin(phase * 2.1))))
	var lift := smoothstep(1.4, 4.7, t) * (1.0 - smoothstep(6.1, 9.5, t))
	var tilt := smoothstep(2.4, 5.2, t) * (1.0 - smoothstep(6.6, 9.2, t))
	_rig.set_bone_pose_rotation(_arm, Quaternion(Vector3.BACK, 0.28 * lift))
	_rig.set_bone_pose_rotation(_pincer, Quaternion(Vector3.BACK, 0.13 * tilt)
		* Quaternion(Vector3.UP, -0.14 * tilt))
