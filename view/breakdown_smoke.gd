extends MultiMeshInstance3D
## Fumée du capot, calée sur l'horloge de la course.

const SMOKE := preload("res://view/engine_smoke.gdshader")
const PUFFS := 12
static var _paint: ShaderMaterial


func _ready() -> void:
	name = "BreakdownSmoke"
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = SMOKE
		_paint.set_shader_parameter("tint", Color(0.39, 0.37, 0.34, 0.32))
		_paint.set_shader_parameter("size_scale", 0.64)
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = PUFFS


func render_puffs(time: float, id: int, reduced_motion: bool) -> void:
	var count := 6 if reduced_motion else PUFFS
	multimesh.visible_instance_count = count
	var phase := time / (2.7 if reduced_motion else 1.9) + 0.37 * id
	for i in count:
		var age := fposmod(phase + float(i) / count, 1.0)
		var seed_value := fposmod(0.618034 * i + 0.29 * id, 1.0)
		var center := Vector3(age * (0.24 + 0.27 * sin(age * 5.0 + seed_value * TAU)),
			2.14 * age, 0.27 * age * cos(seed_value * TAU))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, center))
		multimesh.set_instance_custom_data(i, Color(age, seed_value, 0.0, 0.88))
