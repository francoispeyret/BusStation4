extends Node3D
## Le ciel reste dégagé pendant le soupir. Le vent se lève au ras de la
## queue et forme le même tourbillon que celui qui accompagnera le bus.

const Fennec := preload("res://view/giants/fennec.gd")
const Habitat := preload("res://view/ultra/habitat.gd")
const NOISE := preload("res://view/cloud_noise.tres")

var _fox := Fennec.new()
var _fur: ShaderMaterial
var _wind := ShaderMaterial.new()
var _dust := ShaderMaterial.new()
var _vortex := MeshInstance3D.new()


func setup() -> void:
	add_child(_fox)
	var env := get_world_3d().environment
	env.tonemap_exposure = 0.72
	env.ambient_light_energy = 0.41
	env.fog_light_color = Color("#d89062")
	_fur = Habitat.fur(_fox._rig, false)
	var dunes := Habitat.new(self, false)
	dunes.prop("pyramid0", -51, -43, 1.53, 0.63)
	dunes.prop("pyramid0", 44, -39, 0.94, 0.49)
	for site: Vector3 in [Vector3(-26, 13, 1.6), Vector3(-23, 16, 1.12), Vector3(-27, 8, 1.29),
			Vector3(27, 7, 1.55), Vector3(26, 12, 0.94), Vector3(-6, 3, 0.68), Vector3(-3, 9, 0.46)]:
		dunes.prop("oasis_palm", site.x, site.y, site.z, site.x)
		dunes.prop("sandstone_scree", site.x, site.y, 1.27)
	for i in 18:
		dunes.prop("dune_grass", 16 * sin(i), 28 + 4 * cos(2.4 * i), 1.24, i)
		dunes.prop("sandstone_scree", 21 * sin(i * 3.6), 26 + 2 * cos(5.1 * i), 1.12)
	dunes.paint.albedo_color = Color("#cc9f93")
	var pool := CylinderMesh.new()
	pool.height = 0.09
	pool.top_radius = 5.6
	pool.bottom_radius = 5.6
	var spring := dunes.place(pool, Vector3(0, 0, 4.6))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#177f91")
	water.roughness = 0.22
	spring.material_override = water
	for i in 12:
		dunes.prop("oasis_reeds", 6 * cos(i * PI / 6), 4.6 + 6 * sin(i * PI / 6), 0.91, i)
	_storm()


func _storm() -> void:
	_wind.shader = preload("res://view/epic_sandstorm.gdshader")
	_wind.set_shader_parameter(&"dust", NOISE)
	_wind.set_shader_parameter(&"radius", 4.2)
	var wall := CylinderMesh.new()
	wall.radial_segments = 72
	wall.rings = 28
	wall.cap_bottom = false
	wall.cap_top = false
	_vortex.mesh = wall
	_vortex.material_override = _wind
	_vortex.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vortex.custom_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 15, 20))
	add_child(_vortex)
	_dust.shader = preload("res://view/ultra/sirocco.gdshader")
	_dust.set_shader_parameter(&"noise_map", NOISE)
	var bank := MultiMesh.new()
	bank.transform_format = MultiMesh.TRANSFORM_3D
	bank.mesh = QuadMesh.new()
	bank.instance_count = 64
	for i in bank.instance_count:
		bank.set_instance_transform(i, Transform3D.IDENTITY)
	var sand := MultiMeshInstance3D.new()
	sand.multimesh = bank
	sand.material_override = _dust
	sand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sand.extra_cull_margin = 100.0
	add_child(sand)


func sample(camera: Camera3D, t: float) -> void:
	var lift := smoothstep(0.11, 0.77, t) - smoothstep(0.81, 1.58, t)
	var sigh := smoothstep(0.71, 1.14, t) - smoothstep(1.37, 1.87, t)
	var stir := smoothstep(1.82, 2.45, t)
	var phase := (t - 1.82) * 15.0
	var rig := _fox._rig
	rig.set_bone_pose_rotation(_fox._chest, Quaternion(Vector3.BACK, 0.13 * lift))
	rig.set_bone_pose_rotation(_fox._head, Quaternion(Vector3.LEFT, 0.37 * lift) * Quaternion(Vector3.UP, -0.16 * lift))
	rig.set_bone_pose_rotation(_fox._left, Quaternion(Vector3.BACK, 0.77 * sigh - 0.12 * lift))
	rig.set_bone_pose_rotation(_fox._right, Quaternion(Vector3.FORWARD, 0.71 * sigh - 0.11 * lift))
	_fur.set_shader_parameter(&"motion", stir)
	_fur.set_shader_parameter(&"phase", phase)
	var surge := smoothstep(2.40, 4.0, t)
	_vortex.visible = t > 2.43
	_vortex.position = Vector3(11 - 7 * surge, 0, 17 + 9 * surge)
	_vortex.scale = Vector3.ONE * (0.32 + 3.8 * surge)
	_wind.set_shader_parameter(&"strength", 1.75 * smoothstep(2.43, 3.01, t))
	_wind.set_shader_parameter(&"age", t)
	_dust.set_shader_parameter(&"clock", t)
	var move := smoothstep(0.0, 2.65, t)
	camera.position = Vector3(16 - 16 * move, 15 - 3 * move, 62 - 8 * move + 6 * surge)
	camera.look_at(Vector3(2 + move * 6, 8.6 + 1.3 * lift + 6 * surge, 1 + 6 * surge))
	camera.fov = 38.0 - 4.0 * move + 8.0 * surge
