extends Node3D
## Une seule parabole relie le décollage dans la clairière et le passage
## au-dessus de la caméra. Chaque oreille dessine son propre rideau polaire.

const Rabbit := preload("res://view/giants/rabbit.gd")
const Habitat := preload("res://view/ultra/habitat.gd")
const TAKEOFF := 1.18
const CUT := 1.65
const TIPS := [Vector3(-10.4, 36.1, 7.3), Vector3(-2.8, 39.9, -5.7)]
const SPARKLES := 820

var _rabbit := Rabbit.new()
var _fur: ShaderMaterial
var _curtain := ShaderMaterial.new()
var _glitter := ShaderMaterial.new()


func setup() -> void:
	add_child(_rabbit)
	_fur = Habitat.fur(_rabbit._rig, true)
	var clearing := Habitat.new(self, true)
	for i in 31:
		var x := 3.8 * (i - 15) + 1.2 * sin(i)
		var z := -31.0 + 5.3 * cos(i * 2.4)
		clearing.prop("snowSpruce%d" % (i % 3), x, z, 1.49 + 0.55 * sin(i * 2.8), 0.7 * i)
	for i in 15:
		var side := 1 if i % 2 == 0 else -1
		clearing.prop("snowSpruce%d" % (i % 3), side * (28 + 9 * sin(i)), -19 + i * 2.5,
			0.96 + 0.35 * cos(i), 2.4 * i)
		clearing.prop("snow_rocks", side * (16 + 6 * cos(i)), 10 + 5 * sin(i), 2.1, i)
	_curtain.shader = preload("res://view/ultra/aurora.gdshader")
	_glitter.shader = preload("res://view/ultra/sparkles.gdshader")
	_trails()
	_stars()


func sample(camera: Camera3D, t: float) -> void:
	var glance := smoothstep(0.0, 0.37, t) - 1.72 * smoothstep(0.39, 0.84, t) + 0.72 * smoothstep(0.85, 1.18, t)
	var crouch := smoothstep(0.81, 1.07, t) - smoothstep(1.07, TAKEOFF, t)
	var flight := smoothstep(TAKEOFF, CUT, t)
	_rabbit.transform = _pose(t).scaled_local(Vector3(1.0, 1.0 - 0.18 * crouch, 1.0))
	_rabbit.sample(minf(t * 3.8, 5.4), false)
	# Sur ce plateau, les deux contre-jours suivent le lapin sans la courbure de la route.
	_rabbit._glow.position = Rabbit.AURORA
	_rabbit._rim.position = Rabbit.MOON
	_rabbit._rig.set_bone_pose_rotation(_rabbit._head,
		Quaternion(Vector3.UP, -0.57 * glance) * Quaternion(Vector3.BACK, 0.1 * glance - 0.23 * crouch))
	_fur.set_shader_parameter(&"motion", flight)
	_curtain.set_shader_parameter(&"clock", t)
	_glitter.set_shader_parameter(&"clock", t)
	if t < CUT:
		camera.position = Vector3(30.0 - t * 7.0, 10.0, 57.0)
		camera.fov = 46.0 - t * 2.0
		camera.look_at(Vector3(1.0, 17.7, 0.0) + _rabbit.position * 0.67)
	else:
		var pan := smoothstep(CUT, 3.95, t)
		camera.position = Vector3(98 + 17 * pan, 43, 69)
		camera.fov = 47.0
		camera.look_at(Vector3(100 + 22 * pan, 86 + 16 * sin(pan * PI), 0))
		camera.rotate_object_local(Vector3.BACK, 0.12 - 0.22 * pan)


static func _pose(t: float) -> Transform3D:
	var age := maxf(0, t - TAKEOFF)
	var pitch := -0.09 * smoothstep(TAKEOFF, CUT, t) - 0.80 * smoothstep(CUT, 3.55, t)
	var point := Vector3(70.0 * age, age * (116.0 - 40 * age), 0)
	return Transform3D(Basis(Vector3.BACK, pitch), point)


func _trails() -> void:
	var mesh := ImmediateMesh.new()
	for i in 2:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in 145:
			var t := TAKEOFF + j * 0.02
			var tip: Vector3 = _pose(t) * TIPS[i]
			for edge: float in [0.0, 1.0]:
				mesh.surface_set_uv(Vector2(t, edge))
				mesh.surface_set_color(Color(i, 0, 0))
				mesh.surface_add_vertex(tip)
		mesh.surface_end()
	var curtains := MeshInstance3D.new()
	curtains.mesh = mesh
	curtains.material_override = _curtain
	curtains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtains.extra_cull_margin = 45.0
	add_child(curtains)


func _stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 459
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.use_custom_data = true
	stars.mesh = QuadMesh.new()
	stars.instance_count = SPARKLES
	for i in SPARKLES:
		var t := rng.randf_range(CUT, 3.72)
		var tip: Vector3 = _pose(t) * TIPS[i % 2]
		stars.set_instance_transform(i, Transform3D(Basis.IDENTITY, tip))
		stars.set_instance_custom_data(i, Color(t, rng.randf(), rng.randf(), rng.randf()))
	var field := MultiMeshInstance3D.new()
	field.multimesh = stars
	field.material_override = _glitter
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.extra_cull_margin = 140.0
	add_child(field)
