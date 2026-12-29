extends Node3D
## La baleine du Pont repose sur le front de sa porteuse jusqu’à la surface.
## À la sortie, seule la baleine du Pont conserve la vitesse de remontée.

const Whale := preload("res://view/giants/whale.gd")
const REVEAL := 1.31
const BREACH := 2.53
const FOREHEAD := Vector3(63, 23.4, 0)
const SCALE := 3.0
const ANGLE := 0.58
const RELEASE := Vector3(-8, 0, 0)
const SPEED := Vector3(58, 142, 0)
const CRUISE := 22.0

var _mother := Whale.new()
var _calf := Whale.new()
var _navy: ShaderMaterial
var _blue: ShaderMaterial
var _abyss := MeshInstance3D.new()
var _bubbles := MultiMeshInstance3D.new()
var _sea := MeshInstance3D.new()
var _shafts := ShaderMaterial.new()
var _water := ShaderMaterial.new()


func setup() -> void:
	_navy = _skin(_mother, true)
	_blue = _skin(_calf, false)
	_mother._water.configure(Vector3(17, 0, 5), Vector3.ZERO)
	_mother._water.scale = Vector3.ONE * 2.2
	_calf._water.scale = Vector3.ONE * 1.6
	_calf._water.configure(Vector3(-8, 0, 6), Vector3.ZERO)
	var spray := StandardMaterial3D.new()
	spray.vertex_color_use_as_albedo = true
	spray.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for whale in [_mother, _calf]:
		for layer in whale._water.get_children():
			layer.material_override = spray
	_shafts.shader = preload("res://view/ultra/abyss.gdshader")
	_shafts.set_shader_parameter(&"waves", preload("res://view/cloud_noise.tres"))
	_abyss.mesh = QuadMesh.new()
	_abyss.material_override = _shafts
	_abyss.extra_cull_margin = 600
	_abyss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_abyss)
	var env := get_world_3d().environment
	env.fog_depth_begin = 86.0
	env.fog_depth_end = 285.0
	_particles()
	var ocean := PlaneMesh.new()
	ocean.size = Vector2.ONE * 850
	_sea.mesh = ocean
	_water.shader = preload("res://view/ultra/lake.gdshader")
	_water.set_shader_parameter(&"ocean", true)
	_sea.material_override = _water
	add_child(_sea)


func _skin(whale: Whale, dark: bool) -> ShaderMaterial:
	add_child(whale)
	var skin := ShaderMaterial.new()
	var body: MeshInstance3D = whale._rig.get_node("Body")
	skin.shader = preload("res://view/ultra/whale_skin.gdshader")
	skin.set_shader_parameter(&"coat", body.mesh.surface_get_material(0).albedo_texture)
	skin.set_shader_parameter(&"dark", dark)
	body.material_override = skin
	return skin


func _particles() -> void:
	var foam := SphereMesh.new()
	foam.radial_segments = 5
	foam.rings = 2
	var bank := MultiMesh.new()
	bank.transform_format = MultiMesh.TRANSFORM_3D
	bank.mesh = foam
	bank.instance_count = 930
	var rng := RandomNumberGenerator.new()
	rng.seed = 217
	for i in bank.instance_count:
		var air := Vector3(rng.randf_range(-110, 97), rng.randf_range(-290, 0), rng.randf_range(-35, 83))
		var radius := rng.randf_range(0.18, 0.72)
		bank.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * radius), air))
	var foam_color := StandardMaterial3D.new()
	foam_color.albedo_color = Color("#84ebff", 0.54)
	foam_color.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bubbles.material_override = foam_color
	_bubbles.multimesh = bank
	_bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bubbles)


func sample(camera: Camera3D, t: float) -> void:
	var above := t >= BREACH
	var age := t - BREACH
	get_world_3d().environment.fog_enabled = above
	_abyss.visible = not above
	_bubbles.visible = not above
	_sea.visible = above
	_bubbles.position.y = t * 11.0
	_shafts.set_shader_parameter(&"clock", t)
	_water.set_shader_parameter(&"elapsed", 4.0 * t)
	for skin in [_blue, _navy]:
		skin.set_shader_parameter(&"submerged", not above)
		skin.set_shader_parameter(&"clock", t)
	_mother._pose(0.09 + 0.45 * t)
	_mother._rig.set_bone_pose_rotation(_mother._rig.find_bone(&"Chest"), Quaternion.IDENTITY)
	_calf._pose(0.1 + 0.39 * age)
	var hitch := RELEASE
	if above:
		hitch += Vector3(23 * age, 81 * age - 103 * age * age, 0)
	else:
		var sprint := BREACH - REVEAL
		var climb := maxf(0, t - REVEAL)
		var acceleration := (SPEED.y - CRUISE) / sprint
		var level := CRUISE * age + 0.5 * acceleration * (climb * climb - sprint * sprint)
		hitch += SPEED * (level / SPEED.y)
	var tilt := Basis(Vector3.BACK, ANGLE)
	_mother._body.transform = Transform3D(tilt.scaled(Vector3.ONE * SCALE), hitch - tilt * FOREHEAD)
	_calf._body.rotation.z = ANGLE + 0.57 * smoothstep(0, 0.72, age)
	_calf._body.position = RELEASE + SPEED * age + Vector3.DOWN * (13 * age * age) if above else hitch
	_mother._water.visible = above
	_calf._water.visible = above
	if above:
		_mother._water.sample(age * 0.21)
		_calf._water.sample(age * 0.41)
	if t < REVEAL:
		var approach := smoothstep(0, REVEAL, t)
		camera.position = hitch + Vector3(39 - 20 * approach, 7, 59 + 38 * approach)
		camera.look_at(hitch + Vector3(16 - 12 * approach, -11 + 10 * approach, 0))
		camera.fov = 37
	elif not above:
		var climb := (t - REVEAL) / (BREACH - REVEAL)
		camera.position = hitch + Vector3(4 - 31 * climb, -6 - 24 * climb, 167 - 26 * climb)
		camera.look_at(hitch + Vector3(-40, -34 + 18 * climb, 0))
		camera.fov = 53
	else:
		var tilt_up := smoothstep(0.0, 0.72, age)
		camera.position = Vector3(-4 - 19 * tilt_up, 13, 90 - 6 * tilt_up)
		var settle := smoothstep(0.82, 1.36, age)
		camera.look_at(Vector3(4 + 19 * tilt_up, 13 + 36 * tilt_up - 22 * settle, 0))
		camera.fov = 47
