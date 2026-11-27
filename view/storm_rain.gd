extends MultiMeshInstance3D
## Un seul maillage instancié pour les traînées de pluie autour de la caméra.

const DROP_COUNT := 720
var _paint := ShaderMaterial.new()

func _ready() -> void:
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = preload("res://view/storm_rain.gdshader")
	material_override = _paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = DROP_COUNT
	# Le shader déplace les sommets au-delà des positions initiales des instances.
	custom_aabb = AABB(Vector3(-45, -24, -49), Vector3(90, 40, 48))
	var random := RandomNumberGenerator.new()
	random.seed = 31271
	for i in DROP_COUNT:
		var origin := Vector3(random.randf_range(-36, 36), 0, -random.randf_range(4, 46))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, origin))
		multimesh.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), random.randf()))

func sample(camera: Camera3D, time: float, intensity: float, reduced_motion: bool) -> void:
	var strength := clampf(intensity, 0.0, 1.0)
	visible = strength > 0.0
	if not visible:
		return
	# Le champ suit le cap, mais garde la verticale même quand la caméra plonge.
	global_transform = Transform3D(Basis(Vector3.UP, camera.global_rotation.y), camera.global_position)
	var density := lerpf(0.18, 1.0, strength) * (0.4 if reduced_motion else 1.0)
	multimesh.visible_instance_count = ceili(DROP_COUNT * density)
	_paint.set_shader_parameter("rain_clock", time * (0.60 if reduced_motion else 1.0))
	_paint.set_shader_parameter("opacity", strength * (0.36 if reduced_motion else 0.64))
