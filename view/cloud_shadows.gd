extends MeshInstance3D
## Fait passer les nuages par la même carte d'ombres que le décor.

const CAST_HEIGHT := 52.0
const CAST_SPAN := 640.0

func _init() -> void:
	name = "CloudShadows"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * CAST_SPAN
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/cloud_shadows.gdshader")
	paint.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
	material_override = paint
	hide()

func set_strength(strength: float, light_direction: Vector3) -> void:
	var paint := material_override as ShaderMaterial
	paint.set_shader_parameter(&"shadow_strength", strength)
	visible = strength > 0.001
	if visible:
		# Centrer la surface en amont du parcours dans la direction de la lumière.
		var slope := Vector2(light_direction.x, light_direction.z) / maxf(light_direction.y, 0.06)
		position = Vector3(slope.x * CAST_HEIGHT, CAST_HEIGHT, slope.y * CAST_HEIGHT)
		paint.set_shader_parameter(&"light_slope", slope)
