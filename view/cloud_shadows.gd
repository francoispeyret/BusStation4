extends MeshInstance3D
## Projette les ombres des nuages sur les surfaces opaques visibles.

func _init() -> void:
	name = "CloudShadows"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	extra_cull_margin = 1024.0
	ignore_occlusion_culling = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/cloud_shadows.gdshader")
	paint.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
	# Assombrir le décor avant de dessiner les particules et les effets translucides.
	paint.render_priority = -100
	material_override = paint
	hide()

func set_strength(strength: float) -> void:
	(material_override as ShaderMaterial).set_shader_parameter(&"shadow_strength", strength)
	visible = strength > 0.001
