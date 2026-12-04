extends MeshInstance3D
## Diffuse le soleil rasant autour des silhouettes opaques.

var _paint := ShaderMaterial.new()

func _init() -> void:
	name = "SunsetRays"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	extra_cull_margin = 1024.0
	ignore_occlusion_culling = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_paint.shader = preload("res://view/sunset_rays.gdshader")
	_paint.render_priority = -90
	material_override = _paint
	hide()

func sample(sun_direction: Vector3, strength: float, reduced_motion: bool) -> void:
	var amount := 0.0 if reduced_motion else clampf(strength, 0.0, 1.0)
	_paint.set_shader_parameter(&"sun_direction", sun_direction)
	_paint.set_shader_parameter(&"strength", amount)
	visible = amount > 0.001
